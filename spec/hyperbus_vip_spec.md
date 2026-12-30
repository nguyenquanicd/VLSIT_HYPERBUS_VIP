# HyperBus legacy single-request contract

DDR 48-bit raw CA transfer and two byte write with caller-selected full latency cycles. Single-request API excludes Read capture, RWDS adaptive latency, register writes and timing calibration.

Drive pins (name and optional width) — cs_n ck dq_out:8 dq_oe rwds_out rwds_oe. Sense pins — dq_in:8 rwds_in.
Request fields — ca:48 data:16 mask:2 latency:6. Default example — `latency=6; data=123;`.

Supply clk and active-low rst_n. The active driver begins on falling edges. One tick is one clk period. Configure serial timing through clk and the fields above. Use one clock period per CAN or USB bit and two per SPI or I2S bit. Connect split output enables to external pad logic. A low-drive request on an open-drain bus pulls the line low, otherwise release it. Bind passive observations to the corresponding interface pins externally.

The sequence retains the request object. Inspect its aborted flag and 32-bit result after completion. The result holds read samples for implemented read paths. Unsupported responses are outside this draft. The monitor publishes one sample per rising edge outside reset. Coverage samples the low bit of cs_n and dq_in. The assertion in requirements.csv is a proposed check only.

No approved baseline. Specification intake, protocol and independent DUT research, trace planning, architecture review and qualification remain pending.

See [block transfers](block_api.md) for extended behavior.
