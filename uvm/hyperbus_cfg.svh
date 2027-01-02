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
  hyperbus_memory_pkg::memory_windows_t monitor_windows;
  function bit add_monitor_window(input logic [31:0] low,high,input bit readable=1,writable=1);
    if(!hyperbus_memory_pkg::valid_window(monitor_windows,low,high)) return 0;
    monitor_windows.push_back('{low,high,readable,writable,1'b0});
    return 1;
  endfunction
  bit monitor_hybrid,monitor_hyperram64,monitor_hyperram128;
  int unsigned monitor_hyperflash_sector_words;
  bit monitor_hyperflash_use_config_timing;
  bit monitor_hyperflash_rsto;
  bit monitor_hyperflash_dcars,monitor_hyperflash_dcars_differential;
  logic [15:0] monitor_hyperflash_boot_nvcr=hyperflash_pkg::ECC_VCR_RESET;
  time monitor_max_cs=0;
  bit monitor_use_rwds;
  int unsigned monitor_read_stall_budget_ck=0;
  realtime monitor_active_clock_stop_ns=0.0;
  realtime monitor_lane_ns[8];
  virtual function void validate();
    foreach(monitor_lane_ns[k]) if(monitor_use_rwds && monitor_lane_ns[k]<0)
      `uvm_fatal("HYPERBUS_TIMING","Negative monitor DQ sampling delay")
    if(vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE})
       || monitor_active_clock_stop_ns<0.0 || monitor_latency<3 || !(monitor_wrap_words inside {8,16,32,64})
       || (monitor_hyperflash_dcars && (!monitor_hyperflash_sector_words || !monitor_use_rwds))
       || (monitor_hyperflash_sector_words && (monitor_hyperram64 || monitor_hyperram128 ||
           monitor_hyperflash_sector_words<2048 ||
           (monitor_hyperflash_sector_words & (monitor_hyperflash_sector_words-1)) ||
           $isunknown(monitor_hyperflash_boot_nvcr))))
      `uvm_fatal("HYPERBUS_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
  endfunction
  function new(string name="hyperbus_cfg"); super.new(name); endfunction
endclass
