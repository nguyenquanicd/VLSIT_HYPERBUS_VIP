# HyperRAM Hybrid Sleep

The single-die S27KL0642/S27KS0642 profile enters Hybrid Sleep when a valid register write sets CR1 bit 5. Begin with a known configuration and preserve the CR1 refresh fields when setting this bit. Configuration and memory in regions selected for refresh are retained during Hybrid Sleep. When CR1 selects [partial-array refresh](partial_array_refresh.md), excluded regions follow the same retention policy in Hybrid Sleep. Configured controller memory and register operations require wake before another access.

Use `hyperram_wake` or `hyperbus_hyperram_wake_seq` after setting CR1 bit 5. The controller allows 3 µs for entry, drives a 200 ns CS# pulse with CK idle and waits until 100 µs from the start of the pulse before returning success. Allow this duration in the driver watchdog. The responder accepts a CS# wake pulse from 60 ns through 3 µs after the entry interval and clears CR1 bit 5 at wake. It discards accesses during recovery. Responder packet code bit 6 marks an accepted wake pulse and bit 7 marks an ignored access near sleep or recovery.

The passive single-die profile tracks the CR1 write and CS# wake and flags an access that starts before recovery ends. The same wake API also supports existing CR0 deep power down, which continues to use its own timing and register reset behavior. Hardware reset restores the modeled register defaults. The stacked device profile retains its existing configuration restrictions.

[Infineon S27KL0642/S27KS0642 datasheet rev. 08, CR1 and Hybrid Sleep timing](https://www.infineon.com/dgdl/Infineon-S27KL0642_S27KS0642_3.0_V_1.8_V_64_Mb_%288_MB%29_HyperRAM_Self-Refresh_DRAM-DataSheet-v08_00-EN.pdf?fileId=8ac78c8c7d0d8da4017d0ee8a1c47164#page=30)

Runtime qualification remains NOT_RUN.
