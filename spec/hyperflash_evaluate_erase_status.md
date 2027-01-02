# HyperFlash Evaluate Erase Status

Use `hyperflash_evaluate_erase_status` or `hyperbus_hyperflash_evaluate_erase_seq` in standby array mode. Supply the first word of the selected main or parameter sector. The controller writes `D0h` to offset `555h` in that sector, then polls the Status Register with `70h`.

The responder uses `hyperflash_ees_time`, which defaults to 70 µs. During the operation, SR[7] is clear. At completion, SR[7] is set and SR[0] reports the most recent modeled erase outcome for the addressed sector. The service returns the status word and a separate `completed` result. A queried erase that failed or was interrupted gives `completed=0` with a successful command status. A timeout returns command status 5.

The model records a successful erase when the operation completes, and marks the affected sectors unsuccessful from the time a new erase starts. A protected sector targeted by Sector Erase records failure. Chip erase preserves the outcome of protected sectors it skips. Hardware reset clears the visible Status Register and preserves erase history, including an interrupted erase. A sector without any recorded successful erase reports zero. When the parameter geometry changes, a previously erased exposed portion only reports success for a queried range that fits within that portion.

Use [Sector Blank Check](hyperflash_blank_check.md) to inspect the current contents. Evaluate Erase Status reports erase history, so programming data after a successful erase leaves the previous erase outcome intact. The passive monitor marks the command with `hyperflash_evaluate_erase_status` and tags subsequent status polls with `hyperflash_ees_status_read` through the first ready response. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, Evaluate Erase Status](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=35) · [Status Register fields](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=41)
