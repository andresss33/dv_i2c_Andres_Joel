import uvm_pkg::*;
`include "uvm_macros.svh"

`include "dut_if.sv"
`include "lib_test.sv"


module top;
  //dut if instance
  dut_if dut_if();
  //dut instance
  digital_top dut(
    .sdata(dut_if.sdata),
    .sclk(dut_if.sclk),
    .reset_n(dut_if.reset_n),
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
