# HyperBus · Automated read training and differential path delay model

## API

Call train_read with a known external training location, expected 16-bit words, latency, tap count, attempts, timeout and step in ns. Each candidate delay is applied to reads. The center of the longest contiguous passing window becomes sample_delay_ns. A failed search returns -1 and restores the earlier delay. hyperbus_channel adds per-path skew and an RC-derived half-voltage delay.

## Integration limits

Use train_lanes with known bursts for per-DQ delays or train_rom for a shared tap. Blind consensus requires stable data and can accept repeated errors.

Use the updated sim/hyperbus_vip.f from the repository root with UVM compiled first. Additional standalone interfaces and modules require explicit instantiation. The default UVM agent does not automatically enable them. Run standalone tasks only while their pins have no other active driver. Provide external reset and timeout handling.

## Source map

- [hdl/hyperbus_advanced.sv](../hdl/hyperbus_advanced.sv)
- [hdl/hyperbus_responder_if.sv](../hdl/hyperbus_responder_if.sv)
- [hdl/hyperbus_if.sv](../hdl/hyperbus_if.sv)
- [hdl/hyperbus_block.svh](../hdl/hyperbus_block.svh)

## Reference and evidence

Design reference — Infineon HyperBus specification. Development source only. Simulation, conformance, coverage, mutation and independent RTL qualification are NOT_RUN. Never substitute these stimulus utilities for a separately sourced RTL DUT.


## Automatic scratch-pattern training and restoration

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Read-only multi-address delay calibration

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Non-destructive training without a known pattern

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.


## Read-only lane training

See [per-DQ window selection, timing and readback](lane_training.md).
