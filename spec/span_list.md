# Mixed HyperRAM64 byte spans

Use span_list or hyperbus_span_list_seq under the active HyperRAM64 register profile. Supply matching nonempty starts, lengths, reads and linear queues. Each length is a positive byte count. A set reads entry selects a read. A set linear entry selects linear addressing. A clear linear entry selects the wrap type and size from CR0. Keep the clock and CR0 unchanged during the command.

Concatenate write bytes and read placeholders in command order. Optional enables use the same indexing and apply only to writes. All spans and enabled write byte values are checked before the first memory access. A new CA starts each span. Internally, the usual adaptive latency and region splitting policy applies, with separate worst-case CS budgets for reads and writes. recovery_ticks separates both segments and spans.

Results preserve command order. span_completed reports successful bytes per attempted span and includes masked positions. span_offsets partitions chunks and initial_cycles by attempted span. A read replaces only its successfully transferred bytes. By default execution stops at the first failed segment and leaves earlier writes visible. The optional recovery controls can continue after selected RWDS failures. Discard the command results after driver reset or watchdog abort.

The example performs a masked write, reads the same address back and finishes with a wrapped read at a different address.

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
    seq.command.p_max_ck=24;
    seq.command.p_recovery_ticks=4;
    seq.command.p_adapt=1;
    seq.command.p_region_words=64;
    seq.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Per-span transfer limits

See [Apply per-span limits inside mixed HyperBus transfers](span_limits.md). Runtime qualification remains NOT_RUN.

## Resynchronize CR0 timing

See [Resynchronize HyperRAM CR0 using independently known device latency](cr0_resync.md). Runtime qualification remains NOT_RUN.

## HyperBus span recovery

See [Continue independent HyperBus spans after selected RWDS failures](span_recovery.md). Runtime qualification remains NOT_RUN.
