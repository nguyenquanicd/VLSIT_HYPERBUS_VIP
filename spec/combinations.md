# HyperBus · Non-destructive training without a known pattern

## Usage

Call train_consensus(base,length,latency,taps,attempts,budget,selected,learned) with at least three taps and two repeats. Zero budget derives a deadline from latency and length. The scan rejects unknowns and static patterns, requires a majority among stable taps, and chooses the center of the longest agreeing window. Failure restores the previous delay. No writes are issued.

## Integration

Use train_lanes with known bursts or train_lane_consensus with unknown bursts for per-DQ delays. Use train_rom for a shared tap. Blind consensus requires stable data and can accept repeated errors.

Use sim/hyperbus_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/hyperbus_block.svh](../hdl/hyperbus_block.svh)

See [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Infineon HyperBus specification. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](byte_burst.md).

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

## Memory windows and burst splitting

See [HyperBus memory windows and burst splitting](memory_windows.md). Runtime qualification remains NOT_RUN.
