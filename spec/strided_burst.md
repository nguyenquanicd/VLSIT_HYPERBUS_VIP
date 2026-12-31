# Strided HyperRAM64 transfers

Use strided_burst or hyperbus_strided_burst_seq after [configuring the register profile](hyperram64.md). One grant covers the entire rectangular transfer. Use a stable reference period and keep the CR0 shadow synchronized. A device in deep power down must first be awakened.

Supply a nonempty flat byte queue in row order, including placeholders for reads. row_bytes divides its size exactly. Row r starts at start_byte + r × pitch. Signed pitch allows reverse traversal, overlap or repeated access at zero pitch. Positive and negative pitch change only the row start. Within a row use linear addressing or the wrap mode and length selected by CR0. Each row starts a new CA. high_byte_first selects byte mapping. On writes supply one enable per byte or an empty queue. Disabled bytes retain their positions.

The controller checks addresses for all rows and rejects unknown enabled write bytes before asserting CS. The 8 MiB capacity, max_ck and max_cs apply as in configured_burst. Set zero for unused limits. adapt and region_words select [RWDS-based splitting and region boundaries](region_plan.md) per command. recovery_ticks applies between segments and between rows.

* completed counts bytes in successful segments including masked positions. On a read only those bytes replace placeholders. Writes already issued cannot be rolled back.
* row_offsets indexes chunks and initial_cycles. Row r uses the half-open interval from row_offsets[r] to row_offsets[r+1]. A failing row contributes only completed segments. effective lists word addresses in transfer order across all segments.
* Status 1 covers invalid geometry or timing. Other segment errors propagate. Discard outputs on driver reset or watchdog abort. Set the watchdog for the full rectangle.

This example reads three 33-byte rows starting at 0x201, 0x181 and 0x101.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic example(hyperbus_agent agent);
    hyperbus_strided_burst_seq s=new();
    s.command.p_rd=1;
    s.command.p_start_byte='h201;
    s.command.p_pitch=-128;
    s.command.p_row_bytes=33;
    s.command.p_linear=1;
    s.command.p_max_ck=20;
    s.command.p_recovery_ticks=4;
    s.command.p_adapt=1;
    s.command.p_region_words=64;
    repeat(99) s.command.p_bytes.push_back(0);
    s.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Mixed byte spans

See [Execute mixed HyperRAM byte spans under one controller grant](span_list.md). Runtime qualification remains NOT_RUN.
