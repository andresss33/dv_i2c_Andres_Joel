`ifndef _I2C_DRV
`define _I2C_DRV

class i2c_driver extends uvm_driver #(i2c_basic_tr);
  `uvm_component_utils(i2c_driver)

  virtual dut_if dut_vif;
  cfg_i2c        cfg;

  // Effective timing parameters in ns (loaded from cfg_i2c in build_phase)
  int unsigned   t_low_ns;
  int unsigned   t_high_ns;
  int unsigned   t_hd_sta_ns;
  int unsigned   t_su_sto_ns;
  int unsigned   t_buf_ns;
  int unsigned   t_hd_dat_ns;
  int unsigned   t_su_dat_ns;

  // Actual bus level sampled during master set_ack() 9th clock HIGH period
  local bit      last_set_ack_bus_val;

  function new(string name = "i2c_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cfg_i2c)::get(this, "", "i2c_cfg", cfg)) begin
      cfg = cfg_i2c::type_id::create("cfg");
    end
    load_timings();
  endfunction : build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (!uvm_config_db#(virtual dut_if)::get(this, "", "dut_if", dut_vif)) begin
      `uvm_fatal(get_type_name(), "Failed to get virtual interface 'dut_if' from uvm_config_db")
    end
  endfunction : connect_phase

  virtual task run_phase(uvm_phase phase);
    release_bus();
    fork
      forever begin
        seq_item_port.get_next_item(req);
        // Reload timings in case a test updated cfg dynamically before sending items
        load_timings();
        drive_transaction(req);
        seq_item_port.item_done();
      end
    join_none
  endtask : run_phase

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------
  local function void load_timings();
    // If user modified only half_period_ns from its 5000 ns default, scale symmetric timings from it
    if ((cfg.speed_mode == I2C_STANDARD_MODE) &&
        (cfg.half_period_ns != 5000) &&
        (cfg.t_low_ns == 5000) && (cfg.t_high_ns == 5000)) begin
      t_low_ns    = cfg.half_period_ns;
      t_high_ns   = cfg.half_period_ns;
      t_hd_sta_ns = cfg.half_period_ns;
      t_su_sto_ns = cfg.half_period_ns;
      t_buf_ns    = cfg.half_period_ns;
    end else begin
      t_low_ns    = cfg.t_low_ns;
      t_high_ns   = cfg.t_high_ns;
      t_hd_sta_ns = cfg.t_hd_sta_ns;
      t_su_sto_ns = cfg.t_su_sto_ns;
      t_buf_ns    = cfg.t_buf_ns;
    end
    t_hd_dat_ns = (cfg.t_hd_dat_ns < t_low_ns) ? cfg.t_hd_dat_ns : (t_low_ns / 4);
    t_su_dat_ns = t_low_ns - t_hd_dat_ns;
  endfunction : load_timings

  // Pure open-drain line drivers: pull LOW actively for 0, release to 1'bz (pull-up) for 1
  local function void drive_sda(bit val);
    if (val == 1'b0) begin
      dut_vif.sda_drive = 1'b1;
      dut_vif.sda_val   = 1'b0;
    end else begin
      dut_vif.sda_drive = 1'b0;
      dut_vif.sda_val   = 1'b1;
    end
  endfunction : drive_sda

  local function void drive_scl(bit val);
    if (val == 1'b0) begin
      dut_vif.scl_drive = 1'b1;
      dut_vif.scl_val   = 1'b0;
    end else begin
      dut_vif.scl_drive = 1'b0;
      dut_vif.scl_val   = 1'b1;
    end
  endfunction : drive_scl

  local function void release_bus();
    drive_sda(1'b1);
    drive_scl(1'b1);
  endfunction : release_bus

  // ---------------------------------------------------------------------------
  // Physical I2C primitives (UM10204 Sec. 3.1 & Table 11)
  // ---------------------------------------------------------------------------

  // START condition: SDA transitions HIGH -> LOW while SCL is HIGH, then SCL goes LOW
  local task set_start();
    // Ensure bus is in idle HIGH state before issuing START
    release_bus();
    #(t_su_sto_ns * 1ns);

    drive_sda(1'b0);            // START edge (SDA 1->0 while SCL==1)
    #(t_hd_sta_ns * 1ns);       // tHD;STA hold time
    drive_scl(1'b0);            // Pull SCL LOW to begin Byte 1
    #(t_hd_dat_ns * 1ns);       // Hold time before first data bit
  endtask : set_start

  // Transmit 8 bits MSB-first; SDA only changes while SCL is LOW and is stable during SCL HIGH
  local task set_byte(logic [7:0] b);
    for (int i = 7; i >= 0; i--) begin
      drive_sda(b[i]);
      #(t_su_dat_ns * 1ns);     // tSU;DAT setup time before rising edge of SCL
      drive_scl(1'b1);          // Rising edge: slave samples SDA
      #(t_high_ns * 1ns);       // tHIGH period
      drive_scl(1'b0);          // Falling edge of SCL
      #(t_hd_dat_ns * 1ns);     // tHD;DAT hold time
    end
    drive_sda(1'b1);            // Release SDA so slave can drive ACK on 9th pulse
  endtask : set_byte

  // Receive 8 bits MSB-first from slave; samples SDA at center of SCL HIGH
  local task get_byte(output logic [7:0] b);
    b = 8'h00;
    drive_sda(1'b1);            // Release SDA so slave can drive data
    for (int i = 7; i >= 0; i--) begin
      #(t_su_dat_ns * 1ns);     // Remainder of tLOW before SCL rises
      drive_scl(1'b1);          // Rising edge of SCL
      #((t_high_ns / 2) * 1ns); // Sample in stable middle of SCL HIGH
      b[i] = dut_vif.sdata;
      #((t_high_ns - (t_high_ns / 2)) * 1ns);
      drive_scl(1'b0);          // Falling edge: slave updates next bit
      #(t_hd_dat_ns * 1ns);
    end
  endtask : get_byte

  // 9th clock pulse: master releases SDA and samples slave ACK (0) / NACK (1)
  local task get_ack(output logic ack);
    drive_sda(1'b1);            // Release SDA for slave ACK
    #(t_su_dat_ns * 1ns);
    drive_scl(1'b1);            // 9th rising edge of SCL
    #((t_high_ns / 2) * 1ns);
    ack = (dut_vif.sdata === 1'b0) ? 1'b0 : 1'b1;
    #((t_high_ns - (t_high_ns / 2)) * 1ns);
    drive_scl(1'b0);            // 9th falling edge of SCL
    #(t_hd_dat_ns * 1ns);
  endtask : get_ack

  // 9th clock pulse (READ): master drives ACK (0) or NACK (1, released to pull-up)
  local task set_ack(logic ack = 1'b1);
    drive_sda(ack);
    #(t_su_dat_ns * 1ns);
    drive_scl(1'b1);            // 9th rising edge of SCL
    #((t_high_ns / 2) * 1ns);
    last_set_ack_bus_val = (dut_vif.sdata === 1'b0) ? 1'b0 : 1'b1;
    #((t_high_ns - (t_high_ns / 2)) * 1ns);
    drive_scl(1'b0);            // 9th falling edge of SCL
    #(t_hd_dat_ns * 1ns);
    drive_sda(1'b1);            // Release SDA
  endtask : set_ack

  // STOP condition: SDA transitions LOW -> HIGH while SCL is HIGH, followed by tBUF bus-free time
  local task set_stop();
    drive_sda(1'b0);            // Prepare SDA LOW while SCL is LOW
    #(t_su_dat_ns * 1ns);
    drive_scl(1'b1);            // Release SCL HIGH
    #(t_su_sto_ns * 1ns);       // tSU;STO setup time for STOP
    drive_sda(1'b1);            // STOP edge (SDA 0->1 while SCL==1)
    #(t_buf_ns * 1ns);          // tBUF bus free time before next START
  endtask : set_stop

  // ---------------------------------------------------------------------------
  // Fixed 3-byte DUT frame orchestration (PracticasDUT.pdf + UM10204)
  // ---------------------------------------------------------------------------
  local task drive_transaction(i2c_basic_tr tr);
    bit        rw_wire;
    logic [7:0] byte1;
    logic [7:0] rx_data;
    logic       ack_bit;

    // Wait for chip reset release before driving bus activity
    if (dut_vif.reset_n !== 1'b1) begin
      wait (dut_vif.reset_n === 1'b1);
    end

    // UM10204 default: 0=WRITE, 1=READ. If dut_inverted_rw==1: 1=WRITE, 0=READ (matches rtl/i2c_slave.sv)
    rw_wire = cfg.dut_inverted_rw ? ~tr.read : tr.read;
    byte1   = {tr.slave_addr, rw_wire};

    tr.ack1 = 1'b1;
    tr.ack2 = 1'b1;
    tr.ack3 = 1'b1;

    `uvm_info(get_type_name(),
              $sformatf("Driving I2C frame: OP=%s SLAVE=0x%02h REG=0x%02h DATA=0x%02h (rw_wire=%0b, dut_inverted_rw=%0b)",
                        tr.read ? "READ" : "WRITE", tr.slave_addr, tr.reg_addr, tr.data, rw_wire, cfg.dut_inverted_rw),
              UVM_MEDIUM)

    // 1. START
    set_start();

    // 2. Byte 1: {7-bit slave_addr, R/W} + ACK1
    set_byte(byte1);
    get_ack(ack_bit);
    tr.ack1 = ack_bit;
    if (tr.ack1) begin
      `uvm_warning(get_type_name(),
                   $sformatf("NACK received after Byte 1 (0x%02h) — %s",
                             byte1, cfg.continue_on_nack ? "continuing frame for SimVision inspection" : "aborting frame"))
      if (!cfg.continue_on_nack) begin
        set_stop();
        return;
      end
    end

    // 3. Byte 2: 8-bit register address + ACK2
    set_byte(tr.reg_addr);
    get_ack(ack_bit);
    tr.ack2 = ack_bit;
    if (tr.ack2) begin
      `uvm_warning(get_type_name(),
                   $sformatf("NACK received after Byte 2 (reg_addr=0x%02h) — %s",
                             tr.reg_addr, cfg.continue_on_nack ? "continuing frame for SimVision inspection" : "aborting frame"))
      if (!cfg.continue_on_nack) begin
        set_stop();
        return;
      end
    end

    // 4. Byte 3: data transfer + ACK3/NACK3
    if (!tr.read) begin
      // WRITE: master sends Byte 3 and samples slave ACK
      set_byte(tr.data);
      get_ack(ack_bit);
      tr.ack3 = ack_bit;
      if (tr.ack3) begin
        `uvm_warning(get_type_name(),
                     $sformatf("NACK received after Byte 3 WRITE (data=0x%02h)", tr.data))
      end
    end else begin
      // READ: slave drives Byte 3, master sends NACK (1'b1) on 9th clock per UM10204 Sec. 3.1.6
      get_byte(rx_data);
      tr.data = rx_data;
      set_ack(1'b1);
      tr.ack3 = last_set_ack_bus_val;
      
      if (tr.ack3 === 1'b0) begin
        `uvm_warning(get_type_name(),
                     $sformatf("Expected NACK (SDA=1) on Byte 3 READ 9th pulse, but SDA stayed LOW (read data=0x%02h)",
                               tr.data))
      end
    end

    // 5. STOP
    set_stop();

    `uvm_info(get_type_name(), $sformatf("Completed I2C frame: %s", tr.convert2string()), UVM_LOW)
  endtask : drive_transaction

endclass : i2c_driver

`endif // _I2C_DRV
