# HyperFlash array reads and ID-CFI overlay

The HyperFlash profile follows the S26KL/S26KS-S memory-space transaction format. Reads reuse the HyperBus CA and RWDS data path. A command write uses one 16-bit word on the first two CK edges after CA. The controller leaves RWDS undriven. The target drives it low during command writes. Set the controller and responder to the same read latency for the selected part. [Infineon S26KL/S26KS-S HyperFlash datasheet, read and write operations](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=15)

## Responder configuration

Before `serve()`, call `configure_hyperflash(capacity_words, sector_words, id_cfi_image)` and check its return value. Supply the selected part's ID and CFI words indexed from the sector base. The image must contain `Q`, `R` and `Y` in the low bytes of words `10h` through `12h`. Set `sector_words` to a power of two of at least 2,048 words that divides capacity. The 131,072-word main-sector profile also supports optional [parameter sectors](hyperflash_parameter_sectors.md). Preload the main array through `mem_words` as needed.

`98h` at word offset `555h` enters the ID-CFI overlay for the addressed sector. The Autoselect sequence `AAh@555h`, `55h@2AAh`, `90h@555h` enters the same overlay. The last address determines the selected sector. `F0h`, `FFh` and hardware reset return the target to array reads. Unspecified overlay locations are unknown in simulation. Command transactions preserve the array contents. [Infineon command sequences and ID-CFI overlay rules](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=76)

## Controller and monitor

Call `hyperflash_read_id_cfi(sector_base, word_count, read_latency, autoselect, words, status)` or run `hyperbus_hyperflash_id_cfi_seq`. Pass a sector-aligned word address and request at least 19 words. The service enters the requested mode, reads the image prefix, checks `QRY` and attempts to exit even if the read fails. Status 4 indicates a mismatching signature. `hyperflash_command` exposes a single no-latency command frame to callers that own the controller port.

Set `monitor_hyperflash_sector_words` to the same sector size to capture no-latency writes without a byte mask. The passive transfer carries `hyperflash_id_cfi` and `hyperflash_sector_base` after a decoded overlay command. Set `monitor_latency` and `monitor_capacity_words` to the target's values.

See [HyperFlash program and status](hyperflash_program.md) for array programming, completion polling and write-buffer recovery. See [VCR and NVCR](hyperflash_configuration.md) for register-driven read latency and wrapped burst length, [burst page crossing](hyperflash_page_crossing.md) for the controller read service, [DCARS](hyperflash_dcars.md) for phase-clocked RWDS, [CRC ASO](hyperflash_crc.md) for calculating an array-range checksum, [Deep Power-Down](hyperflash_deep_power_down.md) for standby entry and wake timing, and [PORTime and RSTO#](hyperflash_por.md) for cold-start timing. Gate review and runtime qualification are deferred.
