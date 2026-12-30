class hyperbus_cfg extends uvm_object;
  `uvm_object_utils(hyperbus_cfg)
  virtual hyperbus_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  function new(string name="hyperbus_cfg"); super.new(name); endfunction
endclass
