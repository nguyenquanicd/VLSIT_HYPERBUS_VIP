# HyperFlash DCARS reads

DDR Center Aligned Read Strobe (DCARS) separates the clocks that drive HyperFlash read data and its strobe. The responder launches each DQ byte from a CK edge. During an enabled read, the corresponding PSC edge controls RWDS. PSC is ignored during writes and during read latency before the data beats. Page-crossing pauses and ECC stalls suppress the corresponding strobe edges.

Configure the active interface with `bus.configure_hyperflash_dcars(1)` while it is idle. The default phase delay is one controller reference-clock period, which is one quarter of the generated CK period. Pass a positive phase in nanoseconds to use a different delay shorter than one CK half-period. The existing transfer and HyperFlash burst services sample DQ from the received RWDS edge. Select lane sampling delays appropriate to the send and receive skew.

Configure the responder before `serve()` using `flash.configure_hyperflash_dcars(enable, differential, psc_to_rwds_ns)`. Its `skew_ns` setting controls CK-to-DQ delay. The separate `psc_to_rwds_ns` argument controls PSC-to-RWDS delay. For a bench using both built-in interfaces with differential PSC enabled, connect the clocks as follows.

```systemverilog
assign flash.hyperflash_psc_in   = bus.hyperflash_psc_out;
assign flash.hyperflash_psc_n_in = bus.hyperflash_psc_n_out;
assign bus.hyperflash_psc_in     = bus.hyperflash_psc_out;
assign bus.hyperflash_psc_n_in   = bus.hyperflash_psc_n_out;
```

In single-ended use, connect PSC alone. For an external controller, connect its phase-clock signals to the responder and monitor. With DCARS disabled, the responder aligns RWDS to the normal CK data timing.

Set `monitor_use_rwds` and `monitor_hyperflash_dcars` for passive DCARS reads. Set `monitor_hyperflash_dcars_differential` to check the complementary pin. The monitor reports missing or wrong-polarity PSC edges and the minimum and maximum observed PSC-to-RWDS interval. The responder also records intended beat count, driven strobe count and a phase error flag. These are digital timing observations. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, DCARS operation](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=7) · [Read timing with PSC](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=18) · [DCARS timing parameters](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=98)
