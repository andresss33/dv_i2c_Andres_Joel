`timescale 1ns/1ps



package i2c_pkg;
    `include "uvm_macros.svh"
    
    import uvm_pkg::*;
    `include "cfg_i2c.sv"
    `include "transaction_i2c.sv"
    `include "monitor_i2c.sv"
    `include "driver_i2c.sv"
    `include "agent_i2c.sv"
    `include "seq_i2c.sv"
    `include "environment.sv"
endpackage: i2c_pkg