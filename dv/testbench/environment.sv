class environment extends uvm_env;  
  `uvm_component_utils(environment)
  
  i2c_agent  i2c_agt;
  cfg_i2c    cfg_i2c;
 
  virtual dut_if dut_vif;
  
  function new(string name, uvm_component parent);
    super.new(name,parent);
  endfunction
	
  function void build_phase(uvm_phase phase);
  super.build_phase(phase);
  
  
	i2c_agt = i2c_agent::type_id::create("i2c_agt", this);
  if (!uvm_config_db#(cfg_i2c)::get(this, "", "i2c_cfg", cfg)) begin
      cfg = cfg_i2c::type_id::create("cfg");
    end
  uvm_config_db#(cfg_i2c)::set(this, "i2c_agt", "i2c_cfg", cfg_i2c);

  endfunction

  function void connect_phase(uvm_phase phase);
  //i2c_agt.monitor.port.connect()
  endfunction
endclass : environment
