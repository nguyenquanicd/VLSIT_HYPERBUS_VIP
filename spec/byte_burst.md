# HyperBus byte ranges and bounded CS intervals

Use byte_burst directly or hyperbus_byte_burst_seq for memory space. Set rd for a read and pre-size bytes to the requested length. For a write, supply the bytes and optionally one enable per byte. A clear enable drives the corresponding RWDS mask. Both ends of an unaligned transfer preserve untouched lanes. The 33-bit start_byte selects a 32-bit word address and a byte offset. With high_byte_first clear, even offsets select bits 7 through 0. Set it to select bits 15 through 8 instead. Wire order remains high byte then low byte.

## Address and timing settings

* burst_mode 0 selects linear, 1 wrapped and 2 hybrid. Wrapped and hybrid modes require wrap_words of 8, 16, 32 or 64. Match the part's configured burst behavior. For the mapped responder set hybrid and wrap_words accordingly.
* max_ck bounds full clock cycles under each CS. Zero disables clock-budget splitting. By default reserve twice latency for command and initial latency, including possible refresh. Each additional cycle carries one word. A positive limit must allow at least one word. The limit counts CK cycles. Include setup, final sampling and hold in the device's elapsed CS-low timing budget.
* The first command uses the selected burst type. Subsequent commands use linear runs split at address discontinuities so restarting CS cannot restart a hybrid wrap. recovery_ticks adds reference cycles between commands. The source retains its existing global or per-lane sampling delays.
* effective contains the word addresses of finished segments. chunks gives each segment length in words. completed counts requested bytes including disabled write positions. Status 1 rejects invalid input, 3 reports missing read strobes. An interrupted segment can have external side effects. The UVM watchdog covers the complete sequence.

## Example

Configure the peer for hybrid mode with eight words per wrap. The example starts at word 14 with one leading byte skipped. The first four word addresses are 14, 15, 8 and 9. The next four are 10 through 13. The final three are 16 through 18. The fourth requested byte is masked.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic hybrid_write(hyperbus_agent agent);
    hyperbus_byte_burst_seq s=new();
    s.command.p_start_byte=33'h1d;
    s.command.p_burst_mode=2; s.command.p_wrap_words=8;
    s.command.p_latency=6; s.command.p_variable_latency=1;
    s.command.p_max_ck=16; s.command.p_recovery_ticks=3;
    for(int i=0;i<20;i++) begin
      s.command.p_bytes.push_back(i);
      s.command.p_enables.push_back(i!=3);
    end
    s.start(agent.sequencer);
    $display("status %0d completed %0d chunks %p words %p",s.command.status,
       s.command.p_completed,s.command.p_chunks,s.command.p_effective);
  endtask
~~~

## Observation

Set monitor_wrap_words and monitor_hybrid on hyperbus_cfg. Each decoded CS interval has its own effective queue and ck_edges count. Set monitor_max_ck to flag excess CK edges. Mirror the limit in the responder's max_ck if desired. Zero disables either limit.

Mapped and scripted responder notices include count, ordered word addresses in side, complete words in data and the command plus latency cycles in delay_cycles. Supply one script per CS interval. Code bit 1 flags bad framing, bit 2 a clock overrun, bit 3 an unknown memory write mask and bit 4 additional clocks beyond the supplied read script. These diagnostics do not roll back writes. Use register space through the existing CA interface.

Runtime qualification is pending.

## HyperRAM register profile

See [single-die HyperRAM](hyperram64.md) for register-driven latency, burst settings, CS duration and deep power down.

## Memory regions and latency

See [segment planning](region_plan.md) for adaptive RWDS timing, address boundaries and passive observations.

## Mixed byte spans

See [Execute mixed HyperRAM byte spans under one controller grant](span_list.md). Runtime qualification remains NOT_RUN.

## Per-span transfer limits

See [Apply per-span limits inside mixed HyperBus transfers](span_limits.md). Runtime qualification remains NOT_RUN.
