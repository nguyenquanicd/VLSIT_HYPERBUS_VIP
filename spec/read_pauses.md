# RWDS read pauses at HyperRAM row boundaries

Configure the HyperRAM64 responder and set `row_read_pause_ck` to the number of full clock cycles to wait when a read progresses to another 512-word row within one CS interval. A row transition holds RWDS low between complete words. The responder resumes on the following CK edge and includes the number of clock cycles spent paused in `packet.read_pause_ck`. The initial RWDS sample and the selected CR0 fixed or variable latency behave as before. Register access and memory writes keep their existing timing.

Set `host.read_stall_budget_ck` to the maximum number of extra whole clock cycles expected in any one memory-read CS interval. This applies to pin-level reads, byte-burst and configured transfers, strided transfers and mixed span lists, including calls from the existing UVM sequences. The controller keeps clocking until it sees the last data strobe or exhausts the budget. The existing strobe-loss result (status 3) applies when a complete response never arrives. The setting defaults to zero.

The burst planner reserves this allowance within max_ck or a CK limit derived from max_cs. Account for every row transition in a CS interval, including a hybrid burst continuing into the next row. A new CS interval starts with the target word's initial latency and does not incur a row-crossing pause before the first word. For passive observation, the read word queue follows RWDS transitions, while payload_edges also includes CK edges that occurred during the pause.

For example, reading three words from word address 511 crosses one row boundary. With `row_read_pause_ck=2`, use `read_stall_budget_ck=2` and allow the initial latency, three word clocks and two extra clocks.

See [Infineon 64 Mb HyperRAM read transactions and row organization](https://www.infineon.com/assets/row/public/documents/10/49/infineon-s27kl0641-s27ks0641-s70kl1281-s70ks1281-3.0-v-1.8-v-64-mb-8-mb-128-mb-16-mb-hyperram-self-refresh-dram-datasheet-en.pdf#page=15).

Runtime qualification remains NOT_RUN.
