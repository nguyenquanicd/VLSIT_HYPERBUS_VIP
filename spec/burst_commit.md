# HyperBus storage limits and deferred writes

Configure hyperbus_responder_if before serve(). The example uses a 16 Miword mapped array, 128-word regions and a 16-word hybrid wrap. Connect the controller through resolved DQ and RWDS nets.

```systemverilog
  logic clk,rst_n,cs_n,ck,rwds_in,dq_oe,rwds_out,rwds_oe;
  logic [7:0] dq_in,dq_out;
  hyperbus_responder_if peer(clk,rst_n,cs_n,ck,dq_in,rwds_in,
                             dq_out,dq_oe,rwds_out,rwds_oe);
  initial begin
    peer.mapped=1;
    peer.capacity_words=64'h1000000;
    peer.boundary_words=128;
    peer.commit_on_cs=1;
    peer.hybrid=1;
    peer.wrap_words=16;
    peer.refresh_interval=3;
    peer.max_ck=32;
    peer.serve();
  end

## Address handling

capacity_words counts 16-bit memory words from address zero. Zero leaves the device limit in force. The generic address space contains at most 2^32 words. The HyperRAM64 profile retains its smaller native limit. Register space is exempt from memory capacity and region settings.

extended_address computes the complete linear, wrapped or hybrid word position. address_at and packet side retain their 32-bit views. An out-of-range data edge stops the transfer under the current CS without redirecting it to address zero. Ending CS after the last legal word does not itself request another word. Set monitor_capacity_words and monitor_boundary_words independently on hyperbus_cfg. The passive monitor diagnoses completed words and preserves the low 32 bits in effective.

## Storage visibility

The default policy applies each completed mapped memory word immediately. Set commit_on_cs with mapped enabled to defer changes until CS rises. Register writes retain their separate policy. A repeated wrapped address merges with its latest staged value. RWDS masks preserve the corresponding byte. Fully masked beats occupy wire positions and leave storage unchanged.

Under deferred writes a nonzero packet code discards the staged updates, including timing violations, unknown RWDS, unknown enabled bytes, incomplete words and boundary failures. Reset cancels the in-flight transaction without a completion packet. A controller splitting a larger request across several CS intervals gets separate commit decisions. This optional stimulus policy is local to the responder and adds no in-band acknowledgement.

## Observations

- Code bit 8 marks a region crossing, bit 9 marks capacity or address overflow and bit 10 marks unknown enabled data in deferred mode. Native profile violations still use bit 5. rejected_address holds the extended offending word address for range failures.
- deferred_write records policy selection. rolled_back indicates discarded staged words. committed_words counts unmasked or partially masked word updates, including repeated addresses.
- rejected_bursts counts completed packets with bit 5, 8 or 9. rolled_back_bursts counts completed rollbacks. Both persist across reset.

See [segment planning](region_plan.md) for controller-side splitting. Runtime qualification remains NOT_RUN.

## Memory windows and burst splitting

See [HyperBus memory windows and burst splitting](memory_windows.md). Runtime qualification remains NOT_RUN.
