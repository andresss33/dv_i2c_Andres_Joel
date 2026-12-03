`ifndef _I2C_MON
`define _I2C_MON

class i2c_monitor extends uvm_monitor;
  `uvm_component_utils(i2c_monitor)

  uvm_analysis_port #(i2c_basic_tr) port;
  virtual dut_if                    dut_vif;
  cfg_i2c                           cfg;

  function new(string name = "i2c_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    port = new("port", this);
    if (!uvm_config_db#(cfg_i2c)::get(this, "", "i2c_cfg", cfg)) begin
      cfg = cfg_i2c::type_id::create("cfg");
    end
  endfunction : build_phase

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (!uvm_config_db#(virtual dut_if)::get(this, "", "dut_if", dut_vif)) begin
      `uvm_fatal(get_type_name(), "Failed to get virtual interface 'dut_if' from uvm_config_db")
    end
  endfunction : connect_phase

  virtual task run_phase(uvm_phase phase);
    fork
      begin
        wait (dut_vif.reset_n === 1'b1);
        forever begin
          wait_start();
          capture_frame();
        end
      end
    join_none
  endtask : run_phase

  // ---------------------------------------------------------------------------
  // Passive I2C bus capture tasks
  // ---------------------------------------------------------------------------

  // Detect START condition: falling edge on SDA while SCL is HIGH (UM10204 Sec. 3.1.4)
  local task wait_start();
    forever begin
      @(negedge dut_vif.sdata);
      if ((dut_vif.sclk === 1'b1) && (dut_vif.reset_n === 1'b1)) begin
        break;
      end
    end
  endtask : wait_start

  // Sample 8 bits MSB-first on rising edges of SCL
  local task sample_byte(output bit [7:0] data_byte);
    data_byte = 8'h00;
    for (int i = 7; i >= 0; i--) begin
      @(posedge dut_vif.sclk);
      data_byte[i] = (dut_vif.sdata === 1'b1) ? 1'b1 : 1'b0;
    end
  endtask : sample_byte

  // Sample 9th clock pulse ACK (0) / NACK (1) on rising edge of SCL
  local task sample_ack(output bit ack_bit);
    @(posedge dut_vif.sclk);
    ack_bit = (dut_vif.sdata === 1'b0) ? 1'b0 : 1'b1;
  endtask : sample_ack

  // Wait for STOP condition (rising edge on SDA while SCL is HIGH) with timeout guard
  // so monitor does not hang if the slave holds SDA LOW after an even-byte read.
  local task wait_stop(output bit stop_detected);
    int unsigned timeout_ns;
    stop_detected = 1'b0;
    timeout_ns    = cfg.t_low_ns + cfg.t_high_ns + cfg.t_su_sto_ns + cfg.t_buf_ns;

    fork
      begin : wait_stop_guard
        fork
          begin
            forever begin
              @(posedge dut_vif.sdata);
              if (dut_vif.sclk === 1'b1) begin
                stop_detected = 1'b1;
                break;
              end
            end
          end
          begin
            #(timeout_ns * 1ns);
          end
        join_any
        disable fork;
      end
    join
  endtask : wait_stop

  // Capture a full 3-byte frame and publish it on the analysis port
  local task capture_frame();
    i2c_basic_tr tr;
    bit [7:0]    byte1;
    bit [7:0]    byte2;
    bit [7:0]    byte3;
    bit          stop_ok;

    tr = i2c_basic_tr::type_id::create("mon_tr");

    // Byte 1: {7-bit slave_addr, R/W} + ACK1
    sample_byte(byte1);
    sample_ack(tr.ack1);

    tr.slave_addr = byte1[7:1];
    tr.read       = cfg.dut_inverted_rw ? ~byte1[0] : byte1[0];

    // Byte 2: 8-bit register address + ACK2
    sample_byte(byte2);
    sample_ack(tr.ack2);
    tr.reg_addr = byte2;

    // Byte 3: 8-bit data + ACK3
    sample_byte(byte3);
    sample_ack(tr.ack3);
    tr.data = byte3;

    // Wait for STOP condition
    wait_stop(stop_ok);
    if (!stop_ok) begin
      `uvm_warning(get_type_name(),
                   $sformatf("STOP condition not observed within %0d ns (SDA may be held LOW by slave): %s",
                             cfg.t_low_ns + cfg.t_high_ns + cfg.t_su_sto_ns + cfg.t_buf_ns,
                             tr.convert2string()))
    end

    `uvm_info(get_type_name(), $sformatf("Observed I2C frame: %s", tr.convert2string()), UVM_LOW)
    port.write(tr);
  endtask : capture_frame

endclass : i2c_monitor

`endif // _I2C_MON
