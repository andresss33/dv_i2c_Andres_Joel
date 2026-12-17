`ifndef _I2C_CFG
`define _I2C_CFG

typedef enum bit {
  I2C_STANDARD_MODE = 1'b0, // Up to 100 kHz (UM10204 Table 11)
  I2C_FAST_MODE     = 1'b1  // Up to 400 kHz (UM10204 Table 11)
} i2c_speed_mode_e;

class cfg_i2c extends uvm_object;

  // Agent operating mode (UVM_ACTIVE instantiates driver+sequencer+monitor; UVM_PASSIVE only monitor)
  uvm_active_passive_enum is_active = UVM_ACTIVE;

  // Target 7-bit I2C slave address (default 7'h01 per digital_top.sv / PracticasDUT.pdf)
  bit [6:0] device_addr = 7'h01;

  // Speed mode preset (default Standard-mode 100 kHz)
  i2c_speed_mode_e speed_mode = I2C_STANDARD_MODE;

  // I2C timing parameters in ns (defaults: Standard-mode 100 kHz, half-period = 5 us,
  // satisfying UM10204 Table 11: tLOW >= 4.7 us, tHIGH >= 4.0 us, tHD;STA >= 4.0 us,
  // tSU;STO >= 4.0 us, tBUF >= 4.7 us, tSU;DAT >= 250 ns, tHD;DAT >= 0 ns)
  int unsigned half_period_ns = 5000;
  int unsigned t_low_ns       = 5000;
  int unsigned t_high_ns      = 5000;
  int unsigned t_hd_sta_ns    = 5000;
  int unsigned t_su_sto_ns    = 5000;
  int unsigned t_buf_ns       = 5000;
  int unsigned t_hd_dat_ns    = 1000; // Leaves t_low - t_hd_dat = 4000 ns >= tSU;DAT (250 ns)

  // R/W bit polarity compatibility knob:
  //   0 (default): strict UM10204 standard (0 = WRITE, 1 = READ)
  //   1:           inverted polarity matching rtl/i2c_slave.sv (1 = WRITE, 0 = READ)
  bit dut_inverted_rw = 1'b0;

  // If 1, driver logs and records NACKs without aborting the 3-byte frame automatically
  // so full 3-byte frames can always be inspected in SimVision.
  bit continue_on_nack = 1'b1;

  `uvm_object_utils_begin(cfg_i2c)
    `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
    `uvm_field_int(device_addr, UVM_ALL_ON)
    `uvm_field_enum(i2c_speed_mode_e, speed_mode, UVM_ALL_ON)
    `uvm_field_int(half_period_ns, UVM_ALL_ON)
    `uvm_field_int(t_low_ns, UVM_ALL_ON)
    `uvm_field_int(t_high_ns, UVM_ALL_ON)
    `uvm_field_int(t_hd_sta_ns, UVM_ALL_ON)
    `uvm_field_int(t_su_sto_ns, UVM_ALL_ON)
    `uvm_field_int(t_buf_ns, UVM_ALL_ON)
    `uvm_field_int(t_hd_dat_ns, UVM_ALL_ON)
    `uvm_field_int(dut_inverted_rw, UVM_ALL_ON)
    `uvm_field_int(continue_on_nack, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "cfg_i2c");
    super.new(name);
  endfunction : new

  // Configure Standard-mode 100 kHz (10 us period, 5 us half-period) per UM10204 Table 11
  function void set_standard_mode();
    speed_mode     = I2C_STANDARD_MODE;
    half_period_ns = 5000;
    t_low_ns       = 5000;
    t_high_ns      = 5000;
    t_hd_sta_ns    = 5000;
    t_su_sto_ns    = 5000;
    t_buf_ns       = 5000;
    t_hd_dat_ns    = 1000;
  endfunction : set_standard_mode

  // Configure Fast-mode 400 kHz (2.5 us period: tLOW=1.4 us >= 1.3 us, tHIGH=1.1 us >= 0.6 us)
  // per UM10204 Table 11
  function void set_fast_mode();
    speed_mode     = I2C_FAST_MODE;
    half_period_ns = 1250;
    t_low_ns       = 1400;
    t_high_ns      = 1100;
    t_hd_sta_ns    = 1000;
    t_su_sto_ns    = 1000;
    t_buf_ns       = 1400;
    t_hd_dat_ns    = 400;  // Leaves 1000 ns >= tSU;DAT (100 ns)
  endfunction : set_fast_mode

endclass : cfg_i2c

`endif // _I2C_CFG
