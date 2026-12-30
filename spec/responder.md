# HyperBus responder

Target CA decode, programmable refresh latency, DDR read strobes and masked write collection.

## Connection

Compile sim/hyperbus_vip.f with UVM. Use hyperbus_responder_if on the peer side and connect external pins by name. clk is the reference clock and rst_n is asynchronous active low. The hyperbus_responder component in hyperbus_vip_pkg is a separate active component. Do not attach another active driver to its outputs. For non-default interface parameters, call serve directly from the testbench instead of using the default-width component.

~~~systemverilog
// In the build phase of an environment that owns a virtual interface named bus
uvm_config_db #(virtual hyperbus_responder_if)::set(this,"peer","vif",bus);
peer = hyperbus_vip_pkg::hyperbus_responder::type_id::create("peer",this);
~~~

Declare peer as hyperbus_vip_pkg::hyperbus_responder. The enclosing test owns phase objections. In UVM, subscribe to peer.observed. In direct mode, fork bus.serve() once and consume bus.requests directly. Do not use both consumers concurrently.

## Response policy

Use hyperbus_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Missing data reads as zero. A reset cancels the in-flight task. Queue contents persist across reset so the testbench must remove stale policy entries before deassertion.

Program latency >=3 and skew_ns below one half clock period. Preload response data before selection. Code bit 0 requests double latency. Addresses are word indices.

## Limits

Select a stable region with transitions. Repeated wrong samples can agree. Use train_rom when authoritative expected data is available. See [extension API](extensions.md) for details. No qualification results.

## Companion API

Use make_ca on the controller. Supply a measured delay pass map to center_tap. It returns -1 if there is no passing tap.

Use standalone interface tasks only with the corresponding driver quiescent, reset released and an external timeout. Do not run a second service loop on the same pins.


## Extended profile

[Automated read training and differential path delay model](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Automatic scratch-pattern training and restoration

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Read-only multi-address delay calibration

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Non-destructive training without a known pattern

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## Mapped linear, wrapped and hybrid HyperBus responses

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
