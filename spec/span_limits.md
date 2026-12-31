# Per-span transfer limits

Set `p_span_max_ck` and `p_span_region_words` on `hyperbus_span_list_seq`. Each optional queue must be empty or contain a value for every span. Direct `span_list` calls accept these queues after status. The span list checks the queues and the minimum usable cycle budget before beginning any memory transfer.

A nonzero per-span clock limit can tighten the shared `p_max_ck` and the direction-specific cap derived from `p_max_cs`. Zero adds no limit. Per-span region sizes replace `p_region_words` for those spans, with zero disabling region splitting for a span. Empty queues use the shared settings. Keep each selected boundary compatible with the connected part.

These constraints apply independently of read or write direction and linear or CR0-selected addressing. The planner preserves address order and reuses adaptive initial latency, recovery timing and mask handling. The existing span offsets, segment lengths and initial latency history describe the resulting CS intervals.


~~~systemverilog

  import hyperbus_vip_pkg::*;
  task automatic example(hyperbus_agent agent);
    hyperbus_span_list_seq seq=new();
    seq.command.p_starts='{33'h101,33'h101,33'h407};
    seq.command.p_lengths='{3,3,2};
    seq.command.p_reads='{0,1,1};
    seq.command.p_linear='{1,1,0};
    seq.command.p_bytes='{8'h12,8'h34,8'h56,0,0,0,0,0};
    seq.command.p_enables='{1,0,1,1,1,1,1,1};
    seq.command.p_max_ck=32;
    seq.command.p_span_max_ck='{20,24,20};
    seq.command.p_span_region_words='{64,128,64};
    seq.command.p_recovery_ticks=4;
    seq.command.p_adapt=1;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.

## HyperBus span recovery

See [Continue independent HyperBus spans after selected RWDS failures](span_recovery.md). Runtime qualification remains NOT_RUN.
