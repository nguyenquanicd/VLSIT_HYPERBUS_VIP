# Single-die HyperRAM register profile

This optional digital profile follows the 64 Mb register layout, latency selection and deep power down behavior in sections 5 and 6 of the [Infineon S27KL0641 and S27KS0641 datasheet](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=20). The generic mapped and scripted modes remain available.

For the two-die devices see the [stacked 128 Mb profile](hyperram128.md).

## Setup

* On the responder call configure_hyperram64() before serve and require a true return. This enables mapped storage. The argument is the nominal interval in ns for requesting refresh latency, default 4000. Select the interval for the part and temperature. CR1 scales this interval. The first eligible transaction after the interval requests extra latency. refresh_interval can still inject additional stalls by access count. This is the legacy timing stimulus. Pass a nonzero duration as the second argument for [distributed refresh windows](refresh_windows.md).
* Set hyperbus_cfg.monitor_hyperram64 before build. The monitor follows CR0 and CR1 writes from bus samples independently of the requester. Begin at reset so all three endpoints agree. Set max_cs on the responder and monitor_max_cs in the monitor configuration for optional elapsed CS-low limits. Set max_ck and monitor_max_ck for independent CK limits.
* Use hyperbus_hyperram_register_seq for both register directions. p_word_addr takes hyperram64_pkg constants ID0, ID1, CR0 and CR1. Use p_rd for reads and p_value for writes. p_result returns the sampled word on reads and the requested value on writes. A write has no acknowledgement. Read back configuration to confirm it when needed. The controller tracks only calls through this register API. Use the corresponding initial latency if another requester changes CR0.

## Registers and addressing

The ID registers at word addresses 0 and 1 default to 0C81h and 0000h and are read-only. Set id_word0 and id_word1 before configuring the responder to customize identification. CR0 and CR1 use word addresses 0800h and 0801h. Multiple read beats repeat one register. A register write is linear with one unmasked word and no initial latency. The responder commits it on CS release after checking framing, length and reserved bits. Invalid accesses set packet code bit 5. Memory addresses cover 4,194,304 words.

CR0 resets to 8F1Fh. Initial latency codes E, F, 0 and 1 select 3, 4, 5 and 6 clocks respectively. Bit 3 selects fixed double latency or variable latency through RWDS. Bit 2 selects legacy wrapping when set or hybrid wrapping when clear. Length codes 0 through 3 select 64, 32, 8 and 16 words. Bits 11 through 8 must remain set. Drive strength is retained as register data. CR1 resets to 0002h. Bits 1:0 scale the nominal refresh interval by 2, 4, 1 or 1.5. Bits 4:2 select [partial-array refresh](partial_array_refresh.md), and bit 5 selects Hybrid Sleep.

## Configured memory transfer

The example selects four-clock variable latency and hybrid wrapping in groups of eight words. Use a stable reference clock. Choose the CS timing budget and recovery interval for the connected part.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic access_ram(hyperbus_agent agent);
    hyperbus_hyperram_register_seq config_seq=new();
    hyperbus_configured_burst_seq burst=new();
    config_seq.command.p_word_addr=hyperram64_pkg::CR0;
    config_seq.command.p_value=16'h8ff2;
    config_seq.command.p_recovery_ticks=8;
    config_seq.start(agent.sequencer);
    if(config_seq.command.p_status) return;
    burst.command.p_start_byte='h0e;
    burst.command.p_rd=1; burst.command.p_linear=0;
    burst.command.p_max_cs=4us; burst.command.p_max_ck=64; burst.command.p_recovery_ticks=8;
    repeat(40) burst.command.p_bytes.push_back(0);
    burst.start(agent.sequencer);
  endtask
~~~

hyperbus_configured_burst_seq uses byte offsets. Set p_linear for a linear CA or leave it clear to use CR0 wrapping. The existing [byte burst](byte_burst.md) lane order, enable and effective-address rules apply. p_max_cs is an elapsed time, in ns with the supplied package. A positive value measures the reference clock period before issue and reserves setup and final sampling time. p_max_ck is a CK count. The tighter enabled limit controls splitting. Zero disables that limit. The responder sets code bit 2 on overrun. Memory writes already sampled before an overrun are not rolled back.

## Hybrid Sleep

See [retained-state Hybrid Sleep](hybrid_sleep.md) for CR1 bit 5, the wake pulse and standby recovery.

## Deep power down

Clear CR0 bit 15 to enter deep power down. The responder discards sparse memory and returns unknown data on unwritten lanes after wakeup. The first qualifying CS pulse is a dummy access. hyperbus_hyperram_wake_seq waits 10 us for entry, asserts CS for at least 200 ns without clocking data and waits 150 us for recovery. Set the UVM watchdog above the entire wait. The responder marks the wake pulse with code bit 6 and ignored early accesses with bit 7. Wake restores reset register values. Hardware reset during sleep also restores the defaults. Allow the recovery interval before the next access.

Register and configured burst status 1 indicates invalid input or an unavailable profile state. Register status 2 reports an unknown or invalid returned word. Missing read strobes return 3. Inspect the UVM completion field for driver reset or watchdog interruption. Runtime qualification remains pending.

## Memory regions and latency

See [segment planning](region_plan.md) for adaptive RWDS timing, address boundaries and passive observations. Use [RWDS read pauses](read_pauses.md) to model and receive intra-burst page and row transitions.

## Strided bursts

See [Transfer strided HyperRAM rows with adaptive segment budgets](strided_burst.md). Runtime qualification remains NOT_RUN.

## Initial RWDS schedule

See [Schedule HyperBus initial RWDS latency indications by chip selection](rwds_schedule.md). Runtime qualification remains NOT_RUN.

## Resynchronize CR0 timing

See [Resynchronize HyperRAM CR0 using independently known device latency](cr0_resync.md). Runtime qualification remains NOT_RUN.
