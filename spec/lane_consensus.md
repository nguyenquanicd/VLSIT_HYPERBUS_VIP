# Read-only training with unknown reference contents

Use train_lane_consensus or hyperbus_train_lane_consensus_seq when skew differs across DQ and the contents of a stable memory region are unknown. For known contents use [train_lanes](lane_training.md). Both modes share the timing sweep, bounded transfers, contiguous window selection and final readback. The original train_consensus selects a single delay.

## Setup

Reserve the bus and keep the memory image stable. Provide word addresses and corresponding positive linear burst lengths. Use at least two words overall. Include enough variation to show both logic values on both DDR edges of each lane. Set latency and variable_latency for the connected part. Use at least three taps, two attempts and a minimum span of two or more taps. Tap spacing must be at least 1 ps. Each burst has its own positive budget in reference ticks. Allow the driver watchdog to cover all (taps + 1) × attempts × address count bursts, their idle gaps and the initial timing measurement.

## How a setting is accepted

At every tap, the first read records a candidate image. An unknown bit or disagreement on either edge during any pass excludes that lane at that tap. Each eligible lane must have shown both levels on each edge. Comparisons use the complete ordered pair of high and low bits for every word across all regions.

Each DQ votes independently. Candidate cancellation nominates a trace, then a second pass counts exact matches. Require at least two matching taps and a strict majority of eligible taps. For each lane choose the lower center of the first longest contiguous run of agreeing taps. The selected settings can differ across all eight lanes. Read all regions again for the requested attempts with the combined settings. Only a complete match publishes learned words in input order and activates the lane delays. No memory write is issued.

## Results

* eligible[k] counts stable, active taps. votes[k] counts the nominated trace, which can be a minority if no majority exists.
* pass_masks[t][k] marks taps matching the accepted majority. A lane without a majority has an empty mask. spans[k] is the longest run and selected[k] is minus one if the run is too short.
* Status 0 means the combined readback succeeded. Status 1 indicates invalid geometry, timing or input. Status 2 indicates insufficient consensus or window length. Status 3 covers transfer faults, reset and per-burst timeout. Status 4 indicates a combined readback mismatch. Check UVM completion before consuming outputs. Diagnostics may be partial on failure.
* Persistent errors can produce a repeatable wrong majority. A known independent reference remains necessary to establish data correctness. Working storage grows with taps times total words.

~~~systemverilog
  import hyperbus_vip_pkg::*;
  task automatic calibrate(hyperbus_agent agent);
    hyperbus_train_lane_consensus_seq s=new();
    s.command.p_addresses='{32'h100,32'h180};
    s.command.p_lengths='{8,8};
    s.command.p_latency=6;
    s.command.p_variable_latency=1;
    s.command.p_taps=16;
    s.command.p_attempts=3;
    s.command.p_budget=512;
    s.command.p_min_span=3;
    s.start(agent.sequencer);
    if(s.command.completion!=hyperbus_item::OK || s.command.p_status!=0) return;
    foreach(s.command.p_selected[k])
      $display("DQ%0d tap %0d votes %0d/%0d",k,s.command.p_selected[k],
               s.command.p_votes[k],s.command.p_eligible[k]);
  endtask
~~~

Runtime qualification remains pending.

## Passive lane timing

See [Sample HyperBus reads on RWDS with independent passive DQ lane delays](passive_lanes.md). Runtime qualification remains NOT_RUN.
