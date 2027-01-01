# Stacked HyperRAM 128 Mb profile

This digital profile represents the two-die S70KL1281 and S70KS1281 devices. Set `hyperram128_mode` on the controller interface, call `configure_hyperram128()` on the responder before serving transactions, and set `monitor_hyperram128` in the passive monitor configuration before build. Start traffic after reset so each role begins with the same register defaults.

| Die | Word range | Byte range | ID0 | CR0 | CR1 |
| --- | --- | --- | --- | --- | --- |
| Lower | 0x000000–0x3FFFFF | 0x000000–0x7FFFFF | 0x000000 | 0x000800 | 0x000801 |
| Upper | 0x400000–0x7FFFFF | 0x800000–0xFFFFFF | 0x400000 | 0x400800 | 0x400801 |

Word address bit 22 maps to CA bit 35. Use `hyperram64_pkg::UPPER_DIE` with the base register constants to address the upper die. ID1 follows ID0 at the next word address. The responder reports the die position in ID0. CR0 and CR1 are stored independently for each die. CR0 requires fixed latency and keeps the deep-power-down bit at its reset value of one. The controller and monitor derive latency from the selected die's CR0. The responder drives initial RWDS high and uses twice the programmed latency. Register writes retain the no-initial-latency path.

The controller splits configured byte, strided and span-list bursts at die boundaries. Each new CS interval has its own CA and uses the selected die's latency. Wrapped and hybrid bursts use the starting die's wrap configuration to compute the request's logical addresses. Subsequent segments continue from those addresses. The controller applies its CS and CK budgets conservatively using the larger of the two configured latencies. Raw planned transfers split at die boundaries and use the explicit latency supplied by the caller unless the caller requests CR0-derived timing. The responder rejects and the monitor reports an unsplit memory burst that crosses the die boundary.

## Per-die refresh windows

`configure_hyperram128(lower_period_ns, lower_busy_ns, upper_period_ns, upper_busy_ns, upper_offset_ns)` optionally enables a separate digital refresh schedule per die. A positive busy time enables that die's windows and must be shorter than its nominal period. Each die scales its period with its own CR1 interval bits and advances its own row cursor. The upper offset shifts the first upper-die window after reset. Both schedules account for idle time without requiring CK edges. A window that becomes due under active CS waits for the next idle interval. A CR1 update applies to its own die after any window already in progress.

~~~systemverilog
if(!peer.configure_hyperram128(4000.0,150.0,4000.0,150.0,2000.0))
  $fatal(1,"Invalid stacked HyperRAM refresh configuration");
~~~

In responder packet observations, bit 0 of `refresh_busy_by_die` represents the lower die and bit 1 the upper die. The corresponding `refresh_row_by_die` entry is meaningful when that die is busy. After valid CA decoding, `refresh_busy_at_select` and `refresh_row` refer to the selected die. The responder's `refresh_rows_started` and `upper_refresh_rows_started` counters track modeled windows on the two dies.

The busy snapshots describe fixture-configured refresh timing. Initial RWDS remains high and memory and register reads still use the selected die's fixed 2× initial latency. Register writes keep their existing zero-latency data phase. Calling `configure_hyperram128()` without arguments uses the fixed-latency profile with both detailed refresh schedules disabled. Existing memory windows, capacity limits and read timing apply. Runtime qualification is deferred.

[Infineon HyperRAM datasheet, memory map](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=19)

[Infineon HyperRAM datasheet, configuration and latency](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=24)
