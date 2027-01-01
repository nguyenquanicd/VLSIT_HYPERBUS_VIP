# HyperBus · hyperbus_vip

**Development preview · NOT_RUN · no approved gates**

Multiword DDR CA, masked writes, register write bypass, RWDS latency selection and read edge sampling. See [current limits](spec/responder.md).

[Draft contract](spec/hyperbus_vip_spec.md) · [Interface and transfer task](hdl/hyperbus_if.sv) · [Active example](examples/quickstart/hyperbus_quickstart.sv) · [Passive example](examples/passive/hyperbus_passive.sv)

Compile UVM first and expose its macro headers. From this root use sim/quickstart.f or sim/passive.f. From an external directory use `python /path/to/sim/run.py quickstart vlog -sv +incdir+/path/to/uvm/src` with UVM mapped. Instantiate hyperbus_if(clk,rst_n) in your top, connect the peer pins, create the example environment in your test and set its virtual interface using the vif key. The active example issues one default request. The passive environment relies on the enclosing test for phase duration.

The sample stream is agent.monitor.samples. The item test checks constructor defaults only. No simulation, interoperability, coverage closure or release claim.

[Checker](hdl/hyperbus_checker.sv) · [Preview configuration](spec/vip_config.json) · [Parent catalog](https://github.com/nguyenquanicd/VLSIT_OPEN_VIP_CORE)

The preview configuration documents the source interface. It has not been approved as a flow input. The self-test covers item construction only. The shared base snapshot comes from VLSIT_ASIC_VIP_DESIGN_AI_FLOW d27f1da35e6d.

## Extended transfers

[Block API, protocol options and limitations](spec/block_api.md) · Development source, verification deferred.


## Responder extension

Target CA decode, programmable refresh latency, DDR read strobes and masked write collection. [Integration and limitations](spec/responder.md). Verification deferred.


Use make_ca on the controller. Supply a measured delay pass map to center_tap. It returns -1 if there is no passing tap.

**Current limits** — Use train_lanes with known bursts or train_lane_consensus with unknown bursts for per-DQ delays. Use train_rom for a shared tap. Blind consensus requires stable data and can accept repeated errors.


## Extended profile

[Automated read training and differential path delay model](spec/extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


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

## Base pin checks

See the [property inventory](spec/pin_checks.md) for strict_pins configuration, signal assumptions and runtime status.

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
