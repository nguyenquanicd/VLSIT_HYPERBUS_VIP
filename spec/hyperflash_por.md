# HyperFlash PORTime and RSTO#

Use `hyperflash_portime_access` or `hyperbus_hyperflash_portime_seq` while the HyperFlash device is in standby array mode. The controller uses the two unlock writes and command `34h` to program the OTP PORTime register. Command `3Ch` selects a one-word readback. The program service waits for ready and returns the readback. A completed first program uses the supplied 16-bit word. Subsequent program requests fail with the program and protection status bits set. An interrupted program retains the previous committed value.

The factory value is `FFFFh`, which adds no delay to the 300 µs cold-start interval. For other values, the responder holds RSTO# low for the cold-start interval plus `(PORTime + 1) × tPOR_CK`. The default model clock is 33 µs. Set `hyperflash_por_clock` within the specified 25–42 µs range to model a different oscillator period.

Model a supply cycle by calling `set_hyperflash_power_good(0)`, holding the model below the reset threshold for at least 10 µs, then calling `set_hyperflash_power_good(1)`. Use `hyperflash_por_on_serve=1` to model cold startup when the responder first starts with power good. The default startup preserves existing benches that begin in standby. A supply cycle retains completed OTP, array and nonvolatile configuration changes and reinitializes the device's volatile state from its nonvolatile settings. Warm RESET# and wake from Deep Power-Down retain PORTime without applying its cold-start extension.

RSTO# is open drain. With instances named `flash` and `bus`, the bench can connect it as follows.

```systemverilog
tri1 rsto_n;
assign rsto_n = flash.hyperflash_rsto_n;
assign bus.hyperflash_rsto_in = rsto_n;
```

Commands are ignored while RSTO# is asserted, and DQ and RWDS are released. During cold POR the model also observes applicable RESET# recovery timing. Release CS# and RESET# before starting an access after RSTO# releases. Set `monitor_hyperflash_rsto=1` with the HyperFlash monitor profile enabled to report the sampled RSTO# low duration and suppress ordinary decoding during the cold-start blackout. The monitor also tags PORTime register transfers through the peripheral access state. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, cold POR and PORTime](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=89) · [PORTime command sequence](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=75)
