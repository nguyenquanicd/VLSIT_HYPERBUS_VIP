# Schedule initial RWDS latency

Call queue_rwds on the responder interface or UVM component to append known low or high indications. The function rejects an empty list or any unknown value without changing the queue. Call pending_rwds to inspect the number of unconsumed entries. Queue values before the corresponding chip selections.

Each normal CA consumes one entry before the responder drives RWDS and samples the address. This includes register accesses and interrupted selections once CA handling begins. Deep-sleep and wake recovery intervals consume no entries. A zero requests standard latency and a one requests doubled latency. Fixed latency takes precedence and always advertises doubled latency. Register writes keep their zero-latency data phase regardless of the advertised indication.

While entries are available they select the synthetic refresh indication. After the queue empties, the scripted reply bit, refresh_interval and HyperRAM profile timer resume their usual roles. The queue does not reschedule background refresh. When [distributed refresh windows](refresh_windows.md) are enabled, the request still records whether the selection overlapped one. Set flush_on_reset to discard unconsumed entries at reset or call discard_queued to clear them with the other responder policies.

The observed packet reports rwds_schedule_used, rwds_initial_extra and delay_cycles. Each segmented controller transfer can consume several entries, one per CS, and the controller-side initial_cycles reports the resulting successful segments. The example uses a generic mapped responder with variable latency and a 128-word boundary. When using the HyperRAM64 profile, program CR0 for variable latency before queueing the intended memory selections.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic configure(virtual hyperbus_responder_if target);
    target.mapped=1; target.fixed_latency=0;
    target.latency=6; target.boundary_words=128;
    if(!target.queue_rwds('{0,1,1,0,1})) $fatal(1,"RWDS schedule");
  endtask
  task automatic read_span(hyperbus_agent agent);
    hyperbus_planned_burst_seq seq=new();
    seq.command.p_rd=1;
    seq.command.p_start_byte=33'hf9;
    seq.command.p_latency=6; seq.command.p_variable_latency=1;
    seq.command.p_max_ck=20; seq.command.p_region_words=128;
    seq.command.p_adapt=1; seq.command.p_recovery_ticks=4;
    repeat(64) seq.command.p_bytes.push_back(0);
    seq.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## HyperBus span recovery

See [Continue independent HyperBus spans after selected RWDS failures](span_recovery.md). Runtime qualification remains NOT_RUN.
