# HyperFlash parameter sectors

The S26KL/S26KS-S profile can map eight 4 KiB parameter sectors into the first or last 32 KiB of the array. Configure the responder with 131,072-word main sectors and the selected capacity. Use xVCR[9:8] from the active configuration to select the map.

| Value | Array geometry | Boot block selection |
| --- | --- | --- |
| `00b` | Eight parameter sectors at the bottom. The exposed portion of the first main sector is 224 KiB. | Bottom 256 KiB |
| `01b` | Eight parameter sectors at the top. The exposed portion of the last main sector is 224 KiB. | Top 256 KiB |
| `10b` | Uniform 256 KiB sectors. | Bottom 256 KiB |
| `11b` | Uniform 256 KiB sectors. | Top 256 KiB |

`flash_boot_sector_base` returns the selected boot block base from the capacity, main sector size and top/bottom selection. The boot-block selection is geometry only. Enforcing Read Password mode and redirecting protected array traffic requires the ASP/password feature.

Call `hyperflash_sector_at(word_address)` on the responder to find the exposed first word, word count, and protection key. Use any address inside the selected sector for word program, buffered program, Sector Erase and DYB/PPB commands. Use the exposed first word for the Blank Check, SSR and ID-CFI controller services that accept a sector base. The ID-CFI overlay displays the caller-supplied image. Supply the image for the selected part or bench configuration.

The parameter bank has separate data, ECC state, DYB and PPB. Changing the mapping moves the same bank between the two ends of the array and preserves the underlying main-array data. A sector operation affects only its selected range. A sector erase on the exposed 224 KiB main region preserves the overlaid 32 KiB of its main backing storage. Chip erase clears both backing banks while honoring the per-sector protection bits. The responder uses `hyperflash_parameter_erase_time` for parameter-sector erase.

Set `monitor_capacity_words` and `monitor_hyperflash_sector_words` to the responder geometry so the passive monitor reports the addressed sector and parameter-sector flag under the observed configuration. Other configured bench sector sizes retain their uniform layout. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, parameter-sector overlay](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=22) · [Boot block address selection](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=65)
