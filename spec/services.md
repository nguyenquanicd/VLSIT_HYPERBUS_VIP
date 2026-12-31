# HYPERBUS sequenced operations

Use a stable region with transitions. A selected tap below zero indicates failure. Consensus does not establish data correctness. train_rom accepts externally supplied expected words. Set the outer watchdog for the entire sweep.

## Example inside a UVM task

```systemverilog
hyperbus_train_consensus_seq s = new();
s.command.p_base=0;
s.command.p_length=8;
s.command.p_latency=6;
s.command.p_taps=16;
s.command.p_attempts=3;
s.command.p_budget=2000;
s.start(agent.sequencer);
```

[Service commands](../uvm/hyperbus_services.svh)

| Sequence | Inputs | In/out | Outputs |
|---|---|---|---|
| hyperbus_train_read_seq | p_address, p_known, p_latency, p_taps, p_attempts, p_timeout_cycles, p_step_ns | — | p_selected |
| hyperbus_train_rom_seq | p_addresses, p_expected, p_latency, p_taps, p_budget | — | p_selected |
| hyperbus_train_consensus_seq | p_base, p_length, p_latency, p_taps, p_attempts, p_budget | — | p_selected, p_learned |

## Dependent operations

Queue distinct hyperbus_item instances or the corresponding command classes (replace the final _seq with _cmd) in hyperbus_chain_seq.requests. The sequence locks the sequencer, clones each request and stores the completed copy in results. Override prepare_step to consume earlier results before sending the next request. first_error is zero based and defaults to −1. Set stop_on_error to zero to continue after a device error. Reset or watchdog abort always stops the chain.

Each service uses the existing active driver's hooks and watchdog. Configure all arguments explicitly. Use command.completion and command.status first. Output and in/out arguments may be stale after cancellation. Inspect protocol fields for device outcomes. Sequencer ownership does not imply a continuous chip select or a bus lock.


Runtime qualification remains deferred.


## Read-only lane training

See [per-DQ window selection, timing and readback](lane_training.md).

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](byte_burst.md).

## HyperRAM register profile

See [single-die HyperRAM](hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.

## Memory regions and latency

See [segment planning](region_plan.md) for adaptive RWDS timing, address boundaries and passive observations.

## Independent DQ training with unknown data

Use [train_lane_consensus](lane_consensus.md) for repeated multi-region reads, lane-specific majority selection and combined readback.

## Mapped burst visibility

See [capacity and deferred writes](burst_commit.md) for full-width address checks and optional CS-level commit.

## Strided bursts

See [Transfer strided HyperRAM rows with adaptive segment budgets](strided_burst.md). Runtime qualification remains NOT_RUN.

## Passive lane timing

See [Sample HyperBus reads on RWDS with independent passive DQ lane delays](passive_lanes.md). Runtime qualification remains NOT_RUN.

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
