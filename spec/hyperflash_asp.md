# HyperFlash Advanced Sector Protection

The HyperFlash responder models the nonvolatile ASP Configuration Register (ASPR) and password together with the volatile PPB write lock. It starts from ASPR `FEFFh` and an erased password. Use `hyperflash_asp_access` or `hyperbus_hyperflash_asp_seq` to read or program ASPR, provision or read the password before locking, or submit a supplied password to unlock the configured device.

ASPR entry uses the two unlock writes followed by `40h`. Password overlay entry uses the two unlock writes followed by `60h`. To provision a password, the controller programs four 16-bit words at addresses 0 through 3 in order, with the least significant word first. Each programming operation can only clear bits. After provisioning, program the ASP mode lock. Programming both mode lock bits to zero fails. Selecting either permanent mode freezes ASPR. Selecting password mode also disables subsequent password reads and writes. The response to a protected password read is undefined.

| ASPR field | Model behavior |
| --- | --- |
| Bits 2:1 = `11b` or `10b` | Temporary or permanent Persistent Protection. Hardware reset permits PPB updates. The PPB Lock operation disables further updates until reset. |
| Bits 2:1 = `01b` | Permanent Password Protection. Hardware reset locks PPB updates. A correctly completed Password Unlock operation permits updates again. |
| Bit 5 = 0 | Selects Read Password mode when Password Protection is active. Set the responder's `hyperflash_read_password_supported` option to zero for a profile without this option. |
| Bits 13, 11, 9 = 0 | Enable the single-bit address trap where supported, hybrid 16- and 32-byte wrapped bursts, and two-bit ECC detection respectively. |

The responder assembles all four words of an unlock request, then checks the complete supplied value when it receives confirm. It reports readiness after the configured unlock interval and leaves the lock in place on failure. Software exit from the overlay preserves the PPB lock. Reset and the normal PPB Lock operation can restore the locked state. A successful unlock changes the PPB write lock. Sector PPB and DYB protection remain in force.

In locked Read Password mode, array reads resolve within the bottom or top boot block selected by xVCR[8]. The responder continues to support ID-CFI, status polling and Password Unlock. Array programming, erase, and changes to device registers are blocked. After a successful unlock, array addressing and commands resume normally. Configure the UVM monitor with the target capacity and main-sector size to decode the effective boot-block addresses.

Use simulation-only password values. The UVM transaction omits password fields from print and recording, and the decoded monitor frame redacts password words. Pin-level traces and the raw sample stream still reflect the bus signals. The passive monitor updates its view of ASPR and unlock status from observed successful status reads or readable ASPR data. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, ASPR and password modes](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=63) · [Read Password mode and boot address selection](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=65) · [Password command definitions](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=77)
