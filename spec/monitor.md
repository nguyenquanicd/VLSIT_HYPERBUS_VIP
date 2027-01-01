# HyperBus · HyperBus CA, latency and DDR reconstruction

## Usage

Capture six CA bytes from CK, decode the word address, direction, register space and burst type. Record extra_latency, masked writes and read data on RWDS transitions. Byte pairs are collected high byte first until CS release.

Connect agent.monitor.transfers to a subscriber of hyperbus_transfer. The existing samples port continues to publish hyperbus_sample on the reference clock. Set cfg.en_monitor_ap to zero to suppress decoded publication. cfg.en_cov controls pin coverage construction and cfg.trace_en enables transaction logging.

The monitor holds an objection while a transfer is open. Its outstanding_ap publishes the current count, and in_reset records sampled reset state. cfg.drain_time_ns adds phase drain time. cfg.decode_limit defaults to 200000 sample clocks and zero disables expiration. Expiration flushes partial records with malformed set. Sampled reset publishes unfinished records with aborted_by_reset set before clearing the decoder.

For serial links choose a reference rate that resolves every protocol transition. Only the fields visible at sampled edges can be reconstructed.

The base driver calls item_done at completion, including cancellation. The completion enum distinguishes OK, ERROR, ABORTED_BY_RESET and TIMEOUT. The existing status is the BFM return code. Subclasses can override pre_drive, post_drive and post_observe. Payload comparison excludes timing, completion and diagnostic metadata. All scalar and queue payload fields retain physical positions. For a list of fields consult do_compare in the item and monitor sources.

Each published object is a new observation. Call clone() before retaining or modifying a received transaction.

## Integration

Set monitor_latency to the memory latency in CK cycles. Resolve CK, RWDS and data at the sampling clock.

Use sim/hyperbus_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [uvm/hyperbus_agent.svh](../uvm/hyperbus_agent.svh)
- [uvm/hyperbus_cfg.svh](../uvm/hyperbus_cfg.svh)
- [uvm/hyperbus_driver.svh](../uvm/hyperbus_driver.svh)
- [uvm/hyperbus_item.svh](../uvm/hyperbus_item.svh)
- [uvm/hyperbus_monitor.svh](../uvm/hyperbus_monitor.svh)

See [target behavior](peer_modes.md), [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Infineon HyperBus specification. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Command and byte-pair framing

The monitor flags missing command drive, unknown CA bytes, empty payloads, incomplete byte pairs, register writes of unexpected length and unknown memory write masks. Masked payload data remains available for analysis.


## Read-only lane training

See [per-DQ window selection, timing and readback](lane_training.md).

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](byte_burst.md).

## HyperRAM register profile

See [single-die HyperRAM](hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.

## Passive lane timing

See [Sample HyperBus reads on RWDS with independent passive DQ lane delays](passive_lanes.md). Runtime qualification remains NOT_RUN.

## Memory windows and burst splitting

See [HyperBus memory windows and burst splitting](memory_windows.md). Runtime qualification remains NOT_RUN.
