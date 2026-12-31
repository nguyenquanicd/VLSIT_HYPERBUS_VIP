# Read-only HyperBus lane training

Use train_lanes or hyperbus_train_lanes_seq for a stable reference region with independently known data. The operation never writes to the memory. Supply a queue of 32-bit word addresses, a matching queue of positive linear burst lengths, and one concatenated queue of expected 16-bit values in transfer order. Choose data that exercises both logic states on both byte edges of every DQ. Include transitions between successive words to expose skew. A constant or incomplete pattern is rejected. The operator is responsible for the correctness of the expected image.

## Timing

CK advances on a fixed schedule through the data phase. Sampling is relative to observed RWDS transitions, with a rising edge for the high byte and a falling edge for the low byte. Missing strobes cause transfer status 3 after a bounded tail of four reference ticks. Delays use nanoseconds. Channel parameter DQ_OFFSET_NS[8] adds individual delays to DQ_NS and the shared RC term. Set each total path delay to a nonnegative value. The channel defaults preserve equal path lengths.

Choose latency and variable_latency to match the peer. The scan divides the two-reference-tick data interval into taps evenly spaced from zero and excludes the next interval. Each tap runs all bursts for attempts passes. A lane passes only when both bits of every expected word match across all reads. For each lane, choose the lower middle of the first longest contiguous passing window. min_span sets the minimum accepted width in taps. Budget enough time for every read including the final combined setting.

## Returned values

* pass_masks[t][k] records whether DQ k passed at tap t. selected[k] and spans[k] give the chosen index and window width. A rejected lane gets index −1.
* Status 1 means invalid input or a tap spacing below simulator resolution. Status 2 means one or more insufficient windows. Status 3 indicates a transfer error, reset or per-burst timeout. Status 4 reports disagreement during the final combined readback. A failed operation leaves the previous timing selection in place.
* Status 0 activates lane_delay_ns and use_lane_delays together. Clear use_lane_delays to return to sample_delay_ns. A successful scalar training operation selects scalar mode. UVM cancellation restores the saved settings. Inspect command.completion before consuming results.
* Set budget per burst in reference ticks. The outer watchdog must cover (taps + 1) × attempts × number of bursts, including idle gaps. Keep exclusive ownership of the bus and its delay settings during training.

## UVM example

The sample assumes two known two-word regions at word addresses 100h and 180h. Replace both addresses and expected data with the actual memory image.

~~~systemverilog
task automatic configure_lanes(hyperbus_vip_pkg::hyperbus_agent agent);
  hyperbus_vip_pkg::hyperbus_train_lanes_seq seq=new();
  seq.command.p_addresses='{32'h100,32'h180};
  seq.command.p_lengths='{2,2};
  seq.command.p_expected='{16'haa55,16'h55aa,16'hf00f,16'h0ff0};
  seq.command.p_latency=6;
  seq.command.p_variable_latency=1;
  seq.command.p_taps=16;
  seq.command.p_attempts=3;
  seq.command.p_budget=512;
  seq.command.p_min_span=3;
  seq.start(agent.sequencer);
endtask
~~~

The passive pin monitor samples at its own clock. Its raw records can differ from calibrated reads when lanes have skew. Blind consensus remains available when no reference exists. It cannot distinguish consistent wrong samples from correct data. Runtime qualification is pending.

## Independent DQ training with unknown data

Use [train_lane_consensus](lane_consensus.md) for repeated multi-region reads, lane-specific majority selection and combined readback.

## Passive lane timing

See [Sample HyperBus reads on RWDS with independent passive DQ lane delays](passive_lanes.md). Runtime qualification remains NOT_RUN.
