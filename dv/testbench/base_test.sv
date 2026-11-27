`include "environment.sv"

class base_test extends uvm_test;
  
  environment env;
  
  
  `uvm_component_utils(base_test)

  function new(string name, uvm_component parent);
    super.new(name,parent);
  endfunction
  
  function void build_phase(uvm_phase phase);
    env = environment::type_id::create ("env",this);

  endfunction

  virtual task wait_unreset();
     if(env.dut_vif == null) begin
      `uvm_fatal(get_type_name(), "No hay pointer") end

      wait(env.dut_vif.reset_n == 1'b1);
      @(posedge env.dut_vif.clk):
      `uvm_info(get_type_name(), "Reset Activado")UVM_MEDIUM;

  endtask : wait_unreset
  
endclass
