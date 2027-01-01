# HyperRAM64 distributed refresh windows

Call `configure_hyperram64(period_ns, busy_ns)` before starting the responder. A positive `busy_ns` enables the distributed refresh model. It must be less than the nominal period. Choose the busy duration for the fixture and the period for the device and temperature. The legacy one-argument setup preserves the first-access-after-deadline stimulus.

The model schedules one row at a time and applies the factor selected by CR1. It accounts for elapsed idle windows when CS falls, including idle intervals without CK. A refresh due during an active CS interval waits until the next idle interval. When a selection overlaps an unfinished window, the target advertises doubled initial latency. With variable latency, a selection after the window ends can use standard latency again. Fixed latency still advertises doubled latency regardless of refresh. Register writes retain their zero-latency data phase.

The packet exposes `refresh_busy_at_select` and, when it is set, `refresh_row` as a modeled index from 0 to 8191. `rwds_initial_extra` reports the actual pin indication. An entry from `queue_rwds` overrides the normal latency indication without moving the modeled refresh windows. A valid CR1 write applies the new factor after any refresh already in progress. Reset restarts the schedule, and deep power down and wake recovery defer refresh. This profile models refresh timing at the interface. With [partial-array refresh](partial_array_refresh.md) enabled through CR1, the sparse model also tracks deterministic retention for excluded partitions.

The device specification gives interval encodings and describes contention between an access and an unfinished refresh. The fixture-supplied busy duration drives the modeled overlap with CS; it is independent of the CK count selected by CR0.

See [Infineon HyperRAM Configuration Register 1 and refresh timing](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=25).

Runtime qualification remains NOT_RUN.
