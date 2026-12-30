# HyperBus · Automatic scratch-pattern training and restoration

## Usage

Call auto_train(scratch,latency,taps,budget,selected,restored) on four reserved words. The task backs up data, writes a pattern, scans twice per tap over a clock-derived interval and attempts restoration. A negative tap means no window. restored reports write completion only.

## Integration

Select a stable region with transitions. Repeated wrong samples can agree. Use train_rom when authoritative expected data is available.

Use sim/hyperbus_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/hyperbus_block.svh](../hdl/hyperbus_block.svh)

See [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Infineon HyperBus specification. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Read-only multi-address delay calibration

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Non-destructive training without a known pattern

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
