# Passive read sampling

Enable monitor_use_rwds before run phase to sample memory and register reads on RWDS. The default keeps the clocked decoder. CA, latency countdown, write masks and CS boundaries still use the monitor clock. Ensure the clock resolves every CK transition and CS boundary. Select nonnegative lane delays in nanoseconds strictly inside the DQ valid interval, away from both strobe edges and CS release.

The first rising strobe after latency starts a byte. Subsequent strobes alternate polarity. Each lane has its own delayed capture. A new strobe closes the preceding byte. At deselection the monitor assembles words in arrival order and applies the existing burst address and boundary rules. The raw samples port retains its original cadence.

Inspect timed_read, payload_edges, strobe_count, late_lanes and unknown_lanes on the transfer. Lane masks accumulate across bytes. Late lanes, sampled X/Z, invalid edge order or unequal payload CK and strobe counts mark a completed read malformed. The count check assumes continuous DDR payload without extra CK edges.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  function automatic void configure_monitor(hyperbus_cfg cfg);
    cfg.monitor_hyperram64=1;
    cfg.monitor_use_rwds=1;
    cfg.monitor_lane_ns='{0.20,0.25,0.20,0.25,0.30,0.30,0.35,0.35};
    cfg.monitor_boundary_words=64;
  endfunction
~~~


Runtime qualification remains NOT_RUN.
