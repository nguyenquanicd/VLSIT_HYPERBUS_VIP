# Unreleased

Added CR1 partial-array refresh selection and configurable retention for excluded single-die HyperRAM partitions.

Added retained-state Hybrid Sleep for the single-die HyperRAM profile, including CR1 entry, CS wake qualification and passive recovery tracking.

Initial unverified initiator and pin monitor preview.

## Unreleased block API

Multiword DDR CA, masked writes, register write bypass, RWDS latency selection and read edge sampling. Verification deferred.


## Responder extension

Target CA decode, programmable refresh latency, DDR read strobes and masked write collection. [Integration and limitations](spec/responder.md). Verification deferred.


## Unreleased extended profile

Automated read training and differential path delay model. See [integration notes](spec/extensions.md).


## Automatic scratch-pattern training and restoration

See the [profile API and configuration](spec/profiles.md). Runtime qualification is deferred.


## Read-only multi-address delay calibration

See the [advanced mode API and configuration](spec/modes.md). Runtime qualification is deferred.


## Non-destructive training without a known pattern

See the [combined mode API](spec/combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](spec/peer_modes.md). Runtime qualification is deferred.


## HyperBus CA, latency and DDR reconstruction

See the [decoded transfer API](spec/monitor.md). Clone any published transaction before retaining or modifying it. Runtime qualification is deferred.


## Constrained stimulus and functional coverage

See [sequence classes and monitor coverage](spec/stimulus.md). Runtime qualification remains deferred.


## Sequenced operations

See [multi-step UVM operations](spec/services.md) for command fields and an example.


## Command and byte-pair framing

The monitor flags missing command drive, unknown CA bytes, empty payloads, incomplete byte pairs, register writes of unexpected length and unknown memory write masks. Masked payload data remains available for analysis.

Runtime qualification remains deferred.


## Address-specific read data

In unmapped mode key by register-space bit above the 32-bit word address. The ordinary response still supplies initial latency at CS assertion. After CA a keyed packet can replace its read payload. With blocking_reply enabled preload the initial response too. Mapped reads continue to use storage.

See [response policy and reset behavior](spec/responder.md).


## Read-only lane training

See [per-DQ window selection, timing and readback](spec/lane_training.md).

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](spec/byte_burst.md).

## HyperRAM register profile

See [single-die HyperRAM](spec/hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.

## Memory regions and latency

See [segment planning](spec/region_plan.md) for adaptive RWDS timing, address boundaries and passive observations.

## Independent DQ training with unknown data

Use [train_lane_consensus](spec/lane_consensus.md) for repeated multi-region reads, lane-specific majority selection and combined readback.

## Mapped burst visibility

See [capacity and deferred writes](spec/burst_commit.md) for full-width address checks and optional CS-level commit.

## Strided bursts

See [Transfer strided HyperRAM rows with adaptive segment budgets](spec/strided_burst.md). Runtime qualification remains NOT_RUN.

## Passive lane timing

See [Sample HyperBus reads on RWDS with independent passive DQ lane delays](spec/passive_lanes.md). Runtime qualification remains NOT_RUN.

## Mixed byte spans

See [Execute mixed HyperRAM byte spans under one controller grant](spec/span_list.md). Runtime qualification remains NOT_RUN.

## Initial RWDS schedule

See [Schedule HyperBus initial RWDS latency indications by chip selection](spec/rwds_schedule.md). Runtime qualification remains NOT_RUN.

## Per-span transfer limits

See [Apply per-span limits inside mixed HyperBus transfers](spec/span_limits.md). Runtime qualification remains NOT_RUN.

## Resynchronize CR0 timing

See [Resynchronize HyperRAM CR0 using independently known device latency](spec/cr0_resync.md). Runtime qualification remains NOT_RUN.

## HyperBus span recovery

See [Continue independent HyperBus spans after selected RWDS failures](spec/span_recovery.md). Runtime qualification remains NOT_RUN.

## Memory windows and burst splitting

See [HyperBus memory windows and burst splitting](spec/memory_windows.md). Runtime qualification remains NOT_RUN.

## HyperRAM row-boundary read pauses

See [RWDS read pauses at HyperRAM row boundaries](spec/read_pauses.md). Runtime qualification remains NOT_RUN.

## HyperRAM64 distributed refresh windows

See [HyperRAM64 distributed refresh windows](spec/refresh_windows.md). Runtime qualification remains NOT_RUN.

## HyperRAM page-boundary read pauses

See [RWDS read pauses at HyperRAM page and row boundaries](spec/read_pauses.md). Runtime qualification remains NOT_RUN.

## HyperBus Active Clock Stop

See [HyperBus Active Clock Stop during memory transfers](spec/active_clock_stop.md). Runtime qualification remains NOT_RUN.

## Stacked HyperRAM 128 Mb profile

Added per-die register state, fixed-latency handling, die-boundary burst segmentation and passive checks. [Integration](spec/hyperram128.md). Runtime qualification deferred.
