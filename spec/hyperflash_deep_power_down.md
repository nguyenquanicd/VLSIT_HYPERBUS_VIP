# HyperFlash Deep Power-Down

Use `hyperflash_deep_power_down` or `hyperbus_hyperflash_dpd_seq` with `enter` or `p_enter` set to one to enter Deep Power-Down (DPD) from standby array mode. The controller polls for readiness and sends `AAh@555h`, `55h@2AAh`, and `B9h`. The final command's address is immaterial. Exit the active overlay or finish the embedded operation before requesting DPD.

The responder starts the 10 µs entry interval at the end of the accepted command. It releases DQ and RWDS and ignores CS# transactions whose selection begins during entry. A CS# low interval of at least 25 ns starting after entry wakes the device. The wake selection is consumed by the power-state transition. After CS# returns high, allow 300 µs of recovery before the next transaction. The controller service issues this selection and waits for recovery when called with `enter=0`.

RESET# held low for at least 200 ns can also wake the sleeping responder. The model waits for RESET# release and allows up to 300 µs of recovery. A qualifying reset asserted during entry instead cancels entry and uses the standard reset holdoff. A shorter RESET# pulse does not wake the model. Read and write attempts during wake recovery are ignored.

Wake restores POR-style volatile settings, including the ICR/ISR defaults and NVCR-selected bus configuration. Array data, parameter data, OTP state, nonvolatile protection bits, and erase history are retained. Password mode restores the PPB lock after wake. Use the reset bus timing for the first post-wake transaction.

The responder packets and passive monitor record the accepted entry, CS# wake, RESET# wake, and ignored selections as `hyperflash_dpd_event`. The passive monitor needs reference clock sampling fast enough to observe the CS# and RESET# pulses. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, B9h command sequence](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=75) · [Deep Power-Down and wake timing](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=92) · [CS# low-pulse timing](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512-mbit-256-mbit-128-mbit-hyperflash-family-datasheet-cn.pdf#page=63)
