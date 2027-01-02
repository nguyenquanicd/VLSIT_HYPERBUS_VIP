# HyperFlash erase and suspend/resume

With the HyperFlash profile enabled, call `hyperflash_erase` or use `hyperbus_hyperflash_erase_seq` for Sector Erase and Chip Erase. Use a word address within the target sector, or select chip erase. The controller sends the two unlock pairs and erase setup `80h`, then `30h` at the target sector or `10h` at `555h`. The responder uses `hyperflash_sector_erase_time` or `hyperflash_chip_erase_time` to schedule completion. An erased word reads as `FFFFh`. Reset cancels an unfinished erase in this digital model and keeps the last committed array contents.

## Suspend and resume

Use `wait_for_completion=0` or `p_wait_for_completion=0` to launch erase or program and release the controller before polling. Call `hyperflash_suspend_resume` or use `hyperbus_hyperflash_suspend_resume_seq` to suspend or resume that operation.

| Operation | Suspend | Resume | Suspended status bit |
| --- | --- | --- | --- |
| Sector erase | `B0h` | `30h` | SR[6] |
| Word or buffer program | `51h` | `50h` | SR[2] |

The responder becomes ready after the configured `hyperflash_erase_suspend_time` or `hyperflash_program_suspend_time` and preserves the remaining operation time until resume. If the operation completes before suspend takes effect, the suspended bit stays clear. Chip erase ignores suspend requests. The controller checks the suspended bit after polling for readiness. Status 5 indicates the readiness budget expired. Status 6 indicates an unexpected suspended state or an erase failure from SR[5].

During sector erase suspend, array reads and programming may use other sectors. Reads in the suspended sector return unknown data. A program aimed at that sector reports failure in SR[4]. After the other program completes, the erase remains suspended until an explicit resume. Program suspend allows reads outside the suspended 256-word line. If the program was launched during an erase suspend, both read exclusions apply. The passive monitor decodes the command sequences and marks their status reads.

The profile uses sparse, atomic completion for main and optional [parameter sectors](hyperflash_parameter_sectors.md). Use [Blank Check](hyperflash_blank_check.md) to inspect a sector's current contents or [Evaluate Erase Status](hyperflash_evaluate_erase_status.md) to query its previous erase outcome. Erase also resets the [half-page ECC](hyperflash_ecc.md) state of the affected sectors. See [sector protection](hyperflash_protection.md) for protection status and the effect of DYB and PPB on erase. Analog behavior requires an additional model. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, Program Suspend and Resume](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=33) · [Erase and Erase Suspend/Resume](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=37)
