# Resynchronize CR0 timing

Use `p_known_latency` and `p_known_variable_latency` on a CR0 read from a HyperRAM64 device that is known to be awake. Supply the actual current initial latency, from three through six clocks, and whether the target uses variable latency. Use this path when the physical device and the VIP timing shadow have diverged. The direct `hyperram_register` task accepts these arguments after status.

The request probes CR0 using the supplied timing and the existing RWDS behavior. A successful response must be a valid awake CR0 whose latency code and fixed or variable selection match the supplied settings. The VIP updates its shadow only after those checks. Invalid settings are rejected before pin activity. Status 2 indicates an unknown, invalid or inconsistent register result. Use the returned status before using CR0 for configured bursts and span lists.

A zero latency hint retains the ordinary register path. The explicit hint applies only to a CR0 read. Once it succeeds, read CR1 in the usual way if its shadow needs updating. This operation reads register space and leaves device memory untouched.


~~~systemverilog

  import hyperbus_vip_pkg::*;
  import hyperram64_pkg::*;
  task automatic reconnect(hyperbus_agent agent);
    hyperbus_hyperram_register_seq refresh=new();
    refresh.command.p_rd=1;
    refresh.command.p_word_addr=CR0;
    refresh.command.p_recovery_ticks=4;
    refresh.command.p_known_latency=4;
    refresh.command.p_known_variable_latency=1;
    refresh.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
