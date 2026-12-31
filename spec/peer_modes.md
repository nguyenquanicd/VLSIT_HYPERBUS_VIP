# HyperBus · Mapped linear, wrapped and hybrid HyperBus responses

## Usage

Set mapped before serve to use mem_words and reg_words keyed by word address. fill_value supplies uninitialized words. RWDS masks preserve the corresponding memory bytes. Register writes have no mask. Set wrap_words to 8, 16, 32 or 64 and hybrid for an initial wrapped block followed by linear continuation. q.side records each effective address. Disable mapped for scripted responses.

## Integration

This sparse storage is stimulus only. Configure latency and strobe skew for the connected part.

Use sim/hyperbus_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/hyperbus_responder_if.sv](../hdl/hyperbus_responder_if.sv)

See [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — Infineon HyperBus specification. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](byte_burst.md).

## HyperRAM register profile

See [single-die HyperRAM](hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.

## Memory regions and latency

See [segment planning](region_plan.md) for adaptive RWDS timing, address boundaries and passive observations.

## Initial RWDS schedule

See [Schedule HyperBus initial RWDS latency indications by chip selection](rwds_schedule.md). Runtime qualification remains NOT_RUN.
