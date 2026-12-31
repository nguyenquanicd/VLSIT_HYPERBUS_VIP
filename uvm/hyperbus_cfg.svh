class hyperbus_cfg extends uvm_object;
  `uvm_object_utils(hyperbus_cfg)
  virtual hyperbus_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  int unsigned monitor_latency=6;
  int unsigned drain_time_ns=0,decode_limit=200000;
  bit trace_en=0,en_monitor_ap=1,en_cov=1;
  int unsigned monitor_wrap_words=16,monitor_max_ck=0;
  int unsigned monitor_boundary_words;
  longint unsigned monitor_capacity_words;
  bit monitor_hybrid,monitor_hyperram64;
  time monitor_max_cs=0;
  bit monitor_use_rwds;
  realtime monitor_lane_ns[8];
  virtual function void validate();
    foreach(monitor_lane_ns[k]) if(monitor_use_rwds && monitor_lane_ns[k]<0)
      `uvm_fatal("HYPERBUS_TIMING","Negative monitor DQ sampling delay")
    if(vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE})
       || monitor_latency<3 || !(monitor_wrap_words inside {8,16,32,64}))
      `uvm_fatal("HYPERBUS_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
  endfunction
  function new(string name="hyperbus_cfg"); super.new(name); endfunction
endclass
