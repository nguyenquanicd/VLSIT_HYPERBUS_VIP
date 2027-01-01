# HyperBus Active Clock Stop during memory transfers

Call `host.configure_active_clock_stop(after_words, hold_ticks)` while CS is high. Each eligible memory transaction holds CK low for the specified number of extra reference-clock ticks after a complete data word and resumes with the next word on the same CS. The stop point is relative to each CS interval. Use two zeros to disable the feature. A segment that ends at or before the selected word finishes normally. Register transactions retain normal clocking.

Writes hold the prior word's final data byte and mask until the pause ends. Reads count complete RWDS word strobes to choose the pause point. This allows an active stop to follow read words that arrived after page or row pauses. The target keeps its read outputs latched while CK is stopped. The clock stop consumes elapsed CS-low time and adds no CK edges. Configured, strided and span-list transactions reserve the programmed hold in their max_cs preflight. For raw transfers, set the hold and transaction length to fit the part's tCSM limit.

To observe resumed stops, set `active_clock_stop_threshold_ns` on the responder or `monitor_active_clock_stop_ns` in the UVM configuration. Choose the threshold as the part's tACC plus 30 ns. The output `active_clock_stops` counts data-phase CK-low intervals at or above that threshold followed by a rising CK edge under the same CS. The model represents the bus timing and state retention. ICC6 current consumption is outside the digital interface.

For example, with a 2 ns reference period, configure `configure_active_clock_stop(2, 40)` to extend the next CK-low interval by 80 ns after the second word of each burst that has a third word. Set the UVM watchdog and decoder timeouts long enough for the added elapsed time.

See [Infineon HyperRAM §6.1.2, Active Clock Stop](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=28).

Runtime qualification remains NOT_RUN.
