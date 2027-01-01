# HyperBus segment planning

Use planned_burst or hyperbus_planned_burst_seq for explicit per-command settings. The existing byte_burst and configured_burst entry points take defaults from adaptive_latency and boundary_words on hyperbus_if. Both default to zero. The defaults retain the previous worst-case timing allocation and allow crossing region boundaries.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic read_span(hyperbus_agent agent,virtual hyperbus_responder_if peer);
    hyperbus_planned_burst_seq seq=new();
    peer.boundary_words=128; peer.latency=6; peer.fixed_latency=0;
    peer.refresh_interval=3; peer.max_ck=20;
    seq.command.p_rd=1; seq.command.p_start_byte=33'hf9;
    seq.command.p_burst_mode=0; seq.command.p_latency=6;
    seq.command.p_variable_latency=1; seq.command.p_adapt=1;
    seq.command.p_max_ck=20; seq.command.p_region_words=128;
    seq.command.p_recovery_ticks=4;
    repeat(75) seq.command.p_bytes.push_back(0);
    seq.start(agent.sequencer);
    $display("status %0d segments %p initial CK %p",seq.command.status,
             seq.command.p_chunks,seq.command.p_initial_cycles);
  endtask
~~~

Configure the responder before starting serve. Supply mapped data or enough scripted responses for every CS interval. The example starts at byte 249, so only seven bytes fit in the first 128-word region. The first segment occupies four words. With max_ck 20 and latency 6, subsequent segments can carry up to 14 words at normal latency and eight at doubled latency. The actual lengths also depend on remaining bytes and address continuity.

## Timing and addresses

* max_ck limits full clock periods while CS is asserted. A nonzero budget must allow at least one word even at doubled latency. With adapt and variable_latency enabled the controller uses RWDS sampled during CA to select the actual data length before clocking the payload. An unknown latency indication releases CS and reports status 4. Fixed latency retains the doubled count.
* region_words counts 16-bit words in equal regions starting at word zero. Zero disables the boundary. The planner compares effective addresses for wrapped and hybrid bursts, including the first native wrap. Following CS intervals use linear runs to preserve the original sequence. Disabled bytes still occupy bus positions.
* initial_cycles reports command and initial latency cycles for each successful segment. Add the matching chunks entry to get the full CK count. The older entry points expose the latency history as last_initial_ck on the interface. Account separately for CS setup, sampling, hold and recovery. See [byte bursts](byte_burst.md) for byte mapping and partial results.
* Match boundary_words on hyperbus_responder_if and monitor_boundary_words on hyperbus_cfg to the device policy. A crossing under one CS sets responder code bit 8 and stops further data handling in that interval. Earlier words remain committed in the default immediate mode. The passive monitor marks a reconstructed frame malformed when a completed memory word crosses the boundary. Register space is exempt. These observations do not provide an in-band error response to a controller.

The example was compiled statically. Functional qualification remains pending.

## Mapped burst visibility

See [capacity and deferred writes](burst_commit.md) for full-width address checks and optional CS-level commit.

## Strided bursts

See [Transfer strided HyperRAM rows with adaptive segment budgets](strided_burst.md). Runtime qualification remains NOT_RUN.

## Mixed byte spans

See [Execute mixed HyperRAM byte spans under one controller grant](span_list.md). Runtime qualification remains NOT_RUN.

## Initial RWDS schedule

See [Schedule HyperBus initial RWDS latency indications by chip selection](rwds_schedule.md). Runtime qualification remains NOT_RUN.

## Per-span transfer limits

See [Apply per-span limits inside mixed HyperBus transfers](span_limits.md). Runtime qualification remains NOT_RUN.

## Resynchronize CR0 timing

See [Resynchronize HyperRAM CR0 using independently known device latency](cr0_resync.md). Runtime qualification remains NOT_RUN.

## HyperBus span recovery

See [Continue independent HyperBus spans after selected RWDS failures](span_recovery.md). Runtime qualification remains NOT_RUN.

## Memory windows and burst splitting

See [HyperBus memory windows and burst splitting](memory_windows.md). Runtime qualification remains NOT_RUN.
