# Stacked HyperRAM 128 Mb profile

This digital profile represents the two-die S70KL1281 and S70KS1281 devices. Set `hyperram128_mode` on the controller interface, call `configure_hyperram128()` on the responder before serving transactions, and set `monitor_hyperram128` in the passive monitor configuration before build. Start traffic after reset so each role begins with the same register defaults.

| Die | Word range | Byte range | ID0 | CR0 | CR1 |
| --- | --- | --- | --- | --- | --- |
| Lower | 0x000000–0x3FFFFF | 0x000000–0x7FFFFF | 0x000000 | 0x000800 | 0x000801 |
| Upper | 0x400000–0x7FFFFF | 0x800000–0xFFFFFF | 0x400000 | 0x400800 | 0x400801 |

Word address bit 22 maps to CA bit 35. Use `hyperram64_pkg::UPPER_DIE` with the base register constants to address the upper die. ID1 follows ID0 at the next word address. The responder reports the die position in ID0. CR0 and CR1 are stored independently for each die. CR0 requires fixed latency and keeps the deep-power-down bit at its reset value of one. The controller and monitor derive latency from the selected die's CR0. The responder drives initial RWDS high and uses twice the programmed latency. Register writes retain the no-initial-latency path.

The controller splits configured byte, strided and span-list bursts at die boundaries. Each new CS interval has its own CA and uses the selected die's latency. Wrapped and hybrid bursts use the starting die's wrap configuration to compute the request's logical addresses. Subsequent segments continue from those addresses. The controller applies its CS and CK budgets conservatively using the larger of the two configured latencies. Raw planned transfers split at die boundaries and use the explicit latency supplied by the caller unless the caller requests CR0-derived timing. The responder rejects and the monitor reports an unsplit memory burst that crosses the die boundary.

CR1 readback is per die. Separate physical refresh schedules for the two dies are outside this digital timing profile. Existing memory windows, optional capacity limits, and read timing options still apply. Runtime qualification is deferred.

[Infineon HyperRAM datasheet, memory map](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=19)

[Infineon HyperRAM datasheet, configuration and latency](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=24)
