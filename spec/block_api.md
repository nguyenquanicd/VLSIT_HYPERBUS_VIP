# HyperBus block API

Multiword DDR CA, masked writes, register write bypass, RWDS latency selection and read edge sampling. Reference profile — Infineon HyperBus Specification.

Create a hyperbus_seq and assign transaction = hyperbus_item::type_id::create("request") on that sequence. Set transaction.extended_mode to 1. Fill transaction.words and optional masks using push_back before starting on the active sequencer. Each entry is a 32-bit four-state value. Set the scalar options explicitly as needed. These options are independent of the original single-request fields.

CA is {ca_hi[15:0], ca_lo}. One 16-bit entry per two DDR edges, optional two-bit write masks. Latency is the base count. Fixed latency doubles this value. Reads replace words. Provide complementary CK externally.

| Transaction field | Initial value |
|---|---|
| opt_ca_hi | 0 |
| opt_ca_lo | 0 |
| opt_latency | 6 |
| opt_variable_latency | 0 |

Status 0 indicates task completion, 1 rejects an invalid option or length, 2 reports a bus or frame error, 3 reports busy or arbitration loss, and 4 reports reset or watchdog expiry. Inspect responses and words after the sequence finishes. A partial result following reset is invalid. Increase cfg.max_cycles for long transfers.

The initial single-role scope is extended below. This is an unqualified source extension. Pin samples are available through monitor.samples. They do not constitute a protocol decoder or compliance evidence.


## Updated scope

DDR target with CA encoding, latency, refresh and calibration helpers. Use make_ca on the controller. Supply a measured delay pass map to center_tap. It returns -1 if there is no passing tap.

Use train_lanes with known bursts for per-DQ delays or train_rom for a shared tap. Blind consensus requires stable data and can accept repeated errors. See [responder usage](responder.md).


## Extended profile

[Automated read training and differential path delay model](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Automatic scratch-pattern training and restoration

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Read-only multi-address delay calibration

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Non-destructive training without a known pattern

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Byte-addressed transfers

See [bounded bursts, effective addresses and RWDS masks](byte_burst.md).

## HyperRAM register profile

See [single-die HyperRAM](hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.
