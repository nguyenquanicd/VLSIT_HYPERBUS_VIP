# HyperBus span recovery

In a mixed span list, set `p_continue_on_latency_fault` to skip the remainder of a span when the adaptive variable-latency sample is unknown. This failure reports status 4 and the failed segment releases CS before its data phase. Set `p_continue_on_read_strobe_loss` to skip the remainder of a read span when the data strobe falls short of the requested segment, which reports status 3 after releasing CS.

The controller starts the next independent span after the configured recovery interval. It advances by the original span length so later payload and enable slices stay aligned. Earlier completed segments retain their data and effects. Failed and untouched read positions keep their placeholders. A partially processed range is never replayed.

Inspect `p_span_status` for the outcome of each attempted span. Its indices align with `p_span_completed` and the existing chunk-offset report. A recovered list returns its first recovered failure status. An unsuppressed error stops the list and returns that error's status. Reset, watchdog abort and a stopped clock still use the normal abort path. Only enable continuation when later spans are independent of the failed data.

Direct `span_list` accepts the two controls after the optional per-span limits and publishes the result codes in `span_status`. The flags default to disabled.


~~~systemverilog

  import hyperbus_vip_pkg::*;
  task automatic example(hyperbus_agent agent);
    hyperbus_span_list_seq seq=new();
    seq.command.p_starts='{33'h101,33'h300,33'h427};
    seq.command.p_lengths='{3,3,2};
    seq.command.p_reads='{0,1,1};
    seq.command.p_linear='{1,1,0};
    seq.command.p_bytes='{8'h12,8'h34,8'h56,0,0,0,0,0};
    seq.command.p_enables='{1,0,1,1,1,1,1,1};
    seq.command.p_max_ck=32;
    seq.command.p_recovery_ticks=4;
    seq.command.p_adapt=1;
    seq.command.p_continue_on_latency_fault=1;
    seq.command.p_continue_on_read_strobe_loss=1;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
