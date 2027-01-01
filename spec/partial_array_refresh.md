# HyperRAM partial-array refresh

The single-die HyperRAM64 profile accepts all CR1 bits 4:2 encodings. Write CR1 through the existing register service. Preserve bit 5 when selecting Hybrid Sleep at the same time, and set bits 1:0 for the intended refresh interval.

| CR1[4:2] | Refreshed portion of the 64 Mb array |
| --- | --- |
| 000 | Full array |
| 001 | Bottom half |
| 010 | Bottom quarter |
| 011 | Bottom eighth |
| 100 | None |
| 101 | Top half |
| 110 | Top quarter |
| 111 | Top eighth |

The distributed model visits rows in the selected range and restarts the cursor at the first row when the selection changes. A refresh already in progress may continue to contribute latency. Selecting none schedules no new automatic refresh windows. Fixed-latency and manually queued RWDS behavior remain available.

The third argument to `configure_hyperram64`, `retention_ns`, sets the simulation's deterministic retention budget for excluded partitions. It defaults to 64,000,000 ns. Zero expires excluded data at the next applicable selection. The budget models a fixture's system-level retention behavior. It does not predict a physical device's bit decay.

At the next chip selection or register-profile transition after the budget expires, unrefreshed data becomes unknown. An accepted memory write starts a new word-level retention interval for that word. Previously lost bytes remain unknown until written. Re-enabling refresh preserves surviving bytes and does not recover expired data. The policy also applies across Hybrid Sleep. The stacked profile keeps its existing CR1 restrictions.

[Infineon S27KL0642/S27KS0642 datasheet rev. 08, CR1 partial-array refresh](https://www.infineon.com/dgdl/Infineon-S27KL0642_S27KS0642_3.0_V_1.8_V_64_Mb_%288_MB%29_HyperRAM_Self-Refresh-DRAM-DataSheet-v08_00-EN.pdf?fileId=8ac78c8c7d0d8da4017d0ee8a1c47164#page=27)

Runtime qualification remains NOT_RUN.
