# RWDS read pauses at HyperRAM page and row boundaries

Configure the HyperRAM64 responder and set `page_read_pause_ck` for 16-word page transitions and `row_read_pause_ck` for 512-word row transitions. Both default to zero. The responder compares successive effective addresses during a read within one CS interval. This covers linear progression, legacy wrap back to an earlier page, and the hybrid transition to linear addressing. At a row transition, a configured row delay takes precedence over the page delay. If the row delay is zero, the page delay applies to that crossing.

A pause holds RWDS low between complete words. The responder resumes on the following CK edge. `packet.read_pause_ck` counts all completed pause clocks, and `packet.read_page_pause_ck` counts the subset using the page delay. The initial RWDS sample and the selected CR0 fixed or variable latency behave as before. Register access and memory writes keep their existing timing.

Set `host.read_stall_budget_ck` to the maximum number of extra whole clock cycles expected in any one memory-read CS interval. This applies to pin-level reads, byte-burst and configured transfers, strided transfers and mixed span lists, including calls from the existing UVM sequences. The controller keeps clocking until it sees the last data strobe or exhausts the budget. The existing strobe-loss result (status 3) applies when a complete response never arrives. The setting defaults to zero.

The burst planner reserves this allowance within max_ck or a CK limit derived from max_cs. Budget for every page and row transition in a CS interval. A new CS interval starts with the initial latency for its first address and incurs no page or row pause before the first word. For passive observation in RWDS mode, set `monitor_read_stall_budget_ck` to the permitted number of full CK cycles without data strobes. The read word queue follows RWDS transitions, while payload_edges includes the CK edges during a pause. A controller [Active Clock Stop](active_clock_stop.md) holds CK low and therefore consumes elapsed CS-low time without adding CK edges.

For example, a linear read of 19 words starting at word address 495 reaches page boundaries at 496 and 512. The crossing at 512 is also a row transition. With `page_read_pause_ck=1` and `row_read_pause_ck=2`, allow three additional CK cycles for the interval.

See [Infineon 64 Mb HyperRAM page and row definitions](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=12) and [read timing](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=15).

Runtime qualification remains NOT_RUN.
