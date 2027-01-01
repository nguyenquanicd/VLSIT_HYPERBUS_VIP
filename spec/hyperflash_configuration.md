# HyperFlash VCR and NVCR

Use `hyperflash_configuration` or `hyperbus_hyperflash_configuration_seq` while the device is in standby array mode. The service sends the two unlock writes followed by the register command. Register reads return one defined word.

| Request | Command | Effect |
| --- | --- | --- |
| `READ_VCR` | `C7h` | Read the volatile register. |
| `LOAD_VCR` | `38h` | Load one configuration word and select it for subsequent transfers. This changes the bus settings immediately. |
| `READ_NVCR` | `C6h` | Read the nonvolatile register. |
| `PROGRAM_NVCR` | `39h` | Program one configuration word, clearing selected bits. Poll readiness and read back the saved value. |
| `ERASE_NVCR` | `C8h` | Restore the NVCR word to `FFFFh`. Poll readiness and read back the erased word. |

The factory word is `8EBBh`. Hardware reset selects NVCR and copies its value to VCR. A previously loaded VCR retains its value during NVCR programming and erase. With no previous VCR load, the VCR readback mirrors the latest NVCR while bus settings remain in effect until hardware reset. Software Reset preserves the active selection. Program a valid boot word before resetting with an erased NVCR. If the selected timing fields contain reserved codes, the responder uses the bench's timing settings for those fields.

Clearing bit 11 of the active configuration blocks another VCR load and blocks NVCR program and erase. If only the volatile configuration is frozen, hardware reset releases the lock by restoring the unlocked NVCR. Programming NVCR[11] low freezes both registers after hardware reset selects the new NVCR value. A protected NVCR operation reports SR[1] and the applicable program or erase error. Programming only clears bits. To set a programmed bit again, erase while the register is unlocked, then program the desired word.

The selected register supplies the initial read latency, wrapped burst length, and ECC RWDS-stall behavior. Use `flash_config_latency` to derive the controller's new read latency after VCR load or hardware reset. By default, legacy bench timing applies until a VCR load or reset with a changed NVCR. Set `hyperflash_use_config_timing` to use register timing from startup. Set `monitor_hyperflash_use_config_timing` and `monitor_hyperflash_boot_nvcr` to match a bench that starts directly with register-driven timing. The monitor applies observed VCR loads and learns the next boot value from NVCR readback. With raw NVCR commands, capture a readback before reset if the monitor needs to follow the new boot timing.

`hyperflash_configured_impedance` reports the selected nominal DQ impedance from the device table. The digital interface uses logic levels. The remaining behavioral work includes the parameter-sector and password-sector address maps. See [Secure Silicon Region](hyperflash_ssr.md) for the SSR Freeze field and [burst page crossing](hyperflash_page_crossing.md) for the response to the selected latency and wrap length. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, configuration register fields and selection rules](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=42) · [Read latency codes](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=16) · [Register commands](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=75)
