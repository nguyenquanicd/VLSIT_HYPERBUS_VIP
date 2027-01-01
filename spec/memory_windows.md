# HyperBus memory windows and burst splitting

Configure disjoint inclusive word-address windows with add_memory_window. The requester preflights permissions for every effective word in a planned burst before asserting CS. It splits at the configured window boundaries and retains linear, wrapped or hybrid effective word order, byte masks and existing latency budgets. Register-space commands keep their existing path.

```systemverilog
import hyperbus_vip_pkg::*;

function automatic void configure_windows(virtual hyperbus_if host,
    virtual hyperbus_responder_if peer, hyperbus_cfg cfg);
  peer.mapped=1;
  if(!host.add_memory_window('h0000,'h0122,1,1) ||
     !peer.add_memory_window('h0000,'h0122,1,1,1) ||
     !cfg.add_monitor_window('h0000,'h0122,1,1) ||
     !host.add_memory_window('h0123,'h02ff,1,0) ||
     !peer.add_memory_window('h0123,'h02ff,1,0) ||
     !cfg.add_monitor_window('h0123,'h02ff,1,0))
    $fatal(1,"Invalid HyperBus window map");
endfunction
```

Configure the three endpoints independently before traffic. With windows configured, unmapped starts and direction permission failures set responder code bit 11. A raw burst that leaves its starting window sets code bit 8. Keep capacity_words and boundary_words consistent with the windows if those limits are also enabled. The passive monitor reports denied starts from the observed command and crossing errors from the effective words it decodes.

Set the responder's optional defer_writes for a window to stage its writes until CS rises. A rejected or incomplete transaction rolls back staged updates. Immediate windows retain their earlier completed writes. Global commit_on_cs applies to all mapped memory windows. HyperBus has no in-band acknowledgment for these policy decisions. Check the responder observation for raw writes.

See the [Infineon HyperBus Specification](https://www.infineon.com/assets/row/public/documents/10/57/infineon-hyperbus-specification-low-signal-count-high-performance-ddr-bus-additionaltechnicalinformation-en.pdf) for CA fields, wrapping and memory/register address spaces.

Runtime qualification remains NOT_RUN.
