import uvm_pkg::*;



`include "uvm_macros.svh"
`include "lib_test.sv"
import i2c_pkg::*;



module top;
  //dut if instance
  dut_if dut_if();
  //dut instance
  digital_top dut(
    .clk(dut_if.clk),
    .sdata(dut_if.sdata),
    .sclk(dut_if.sclk),
    .reset_n(dut_if.reset_n)
  );
  //other instances?
  
  initial begin
    $dumpfile("dump.vcd"); $dumpvars;
    $shm_open("waves.shm");
    $shm_probe("ASM");
    uvm_config_db#(virtual dut_if)::set(uvm);
	//reset?
  end
  
  initial begin
	//interface to database?
    run_test(); //+UVM_TESTNAME=test_dummy
  end
    
endmodule : top
