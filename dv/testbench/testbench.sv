import uvm_pkg::*;
`include "uvm_macros.svh"

`include "dut_if.sv"
`include "lib_test.sv"


module top;
  //dut if instance
  dut_if dut_if();
  //dut instance
  i2c_slave dut(
    .SDA(dut_if.sda_drive),
    .SCL(scl_drive),
    .rst_n(reset_n),
  );
  //other instances?
  
  initial begin
    $dumpfile("dump.vcd"); $dumpvars;
    $shm_open("waves.shm");
    $shm_probe("ASM");
	//reset?
  end
  
  initial begin
	//interface to database?
    run_test(); //+UVM_TESTNAME=test_dummy
  end
    
endmodule : top
