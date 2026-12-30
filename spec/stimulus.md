# HYPERBUS stimulus and coverage

Address is the word address packed into CA. Use one word for register accesses. Latency counts must match the device.

The active agent supplies cfg to its sequencer. Use the block sequence for combinations or a named variant for a fixed constraint. The sequence randomizes at start if the caller has not randomized it. Each start consumes one configuration. Read last_item after completion. A window holds the sequencer until all slots complete or the watchdog aborts it. Set max_cycles for the entire request. Span counts decoded words.

The opt-in hyperbus_error_seq drives UNKNOWN_DATA for one sample and restores idle. Its exp_chk_id names hyperbus_chk_pkg::CHECK_ID. Use a four-state simulator for X injection. A peer can accept an invalid transfer or remain stalled. Isolate negative traffic and reset the peer before resuming normal operation. An expected ID does not suppress or confirm the assertion.

## Sequence classes

- hyperbus_block_seq
- hyperbus_read_seq
- hyperbus_write_seq
- hyperbus_register_seq
- hyperbus_wrapped_seq
- hyperbus_linear_seq
- hyperbus_error_seq

## Example inside a UVM task

```systemverilog
hyperbus_block_seq s = new();
if (!s.randomize() with { count == 1; }) $fatal;
s.start(agent.sequencer);
```

## Coverage

With en_cov enabled the monitor supplies the subscriber independently of external listeners. COV-HYPERBUS-OUTCOME samples malformed and reset-aborted records. COV-HYPERBUS-MODES excludes those records and crosses write_en with span and each remaining field individually.

Observed fields include write_en, register_space, linear, extra_latency. These are coverage definitions. No coverage percentage or compliance result is available.

## Source files

- [hdl/hyperbus_checker.sv](../hdl/hyperbus_checker.sv)
- [uvm/hyperbus_agent.svh](../uvm/hyperbus_agent.svh)
- [uvm/hyperbus_coverage.svh](../uvm/hyperbus_coverage.svh)
- [uvm/hyperbus_driver.svh](../uvm/hyperbus_driver.svh)
- [uvm/hyperbus_item.svh](../uvm/hyperbus_item.svh)
- [uvm/hyperbus_monitor.svh](../uvm/hyperbus_monitor.svh)
- [uvm/hyperbus_vip_pkg.sv](../uvm/hyperbus_vip_pkg.sv)
- [uvm/seq/hyperbus_library.svh](../uvm/seq/hyperbus_library.svh)


## Sequenced operations

See [multi-step UVM operations](services.md) for command fields and an example.
