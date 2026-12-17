class test_rw extends base_test;
  `uvm_component_utils(test_rw)
 
  function new(string name, uvm_component parent);
    super.new(name,parent);
  endfunction
  
  task run_phase(uvm_phase phase);

  i2c_basic_seq seq;

  phase.raise_objection(this);
    `uvm_info(get_name(), "  ** TEST **", UVM_LOW)
    
    seq = i2c_basic_seq::type_id::create("seq");
    seq.start(env.i2c_agt.m_seqr);
    
	#1us;
    
 	phase.drop_objection(this);
  endtask
endclass : test_rw
