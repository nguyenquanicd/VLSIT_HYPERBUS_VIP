# HyperBus · Read-only multi-address delay calibration

## Usage

Call train_rom(addresses,expected,latency,taps,budget,selected) with paired word addresses and known 16-bit values. Every address must pass at the selected tap. A failed scan restores sample_delay_ns and returns -1. No backup or write command is needed.

## Integration

Use train_lanes with known bursts for per-DQ delays or train_rom for a shared tap. Blind consensus requires stable data and can accept repeated errors.

Use sim/hyperbus_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/hyperbus_block.svh](../hdl/hyperbus_block.svh)

See [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Infineon HyperBus specification. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Non-destructive training without a known pattern

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
