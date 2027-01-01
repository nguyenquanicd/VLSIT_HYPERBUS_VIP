# HyperFlash array programming and status

Enable the [HyperFlash responder profile](hyperflash_id_cfi.md) and set `hyperflash_program_time` to the program duration for the bench. The model stages data until the operation completes, then clears the selected bits in the sparse array. Erased bits start at one. Programming preserves zero bits. Reset during an unfinished program discards the staged words in this digital model. See [half-page ECC](hyperflash_ecc.md) for incremental programming rules. Physical partial-program states require a device-specific model.

## Program a word or a line segment

Use `hyperflash_program(address, payload, buffered, sector_words, read_latency, polls, flash_status, status)` or `hyperbus_hyperflash_program_seq`. Supply data in the low 16 bits of each payload entry, with word addresses throughout. One call programs up to 256 words within a single aligned 256-word line. Set `sector_words` for the uniform geometry when using Write Buffer Program.

- **Word Program.** The controller sends the two unlock writes and `A0h`, followed by one zero-latency data frame. That frame can hold one word or a linear burst within the selected line. Raising CS starts the program operation.
- **Write Buffer Program.** The controller sends the two unlock writes and `25h`, sends the sector's word count minus one, and loads each sequential address/data pair in a separate write frame. A `29h` confirm in the same sector starts the operation. Invalid counts, addresses or a missing confirm set the Write Buffer Abort result and leave the array intact. Clear the abort with `71h` or with the unlock sequence followed by `F0h` at the first unlock address.

## Read completion status

`hyperflash_read_status` sends `70h` and reads the status word. The overlay applies to the following read selection. `hyperflash_wait_ready` repeats it within the poll budget. Bit 7 reports readiness. When ready, bit 4 reports program failure and bit 3 reports write-buffer abort. The program service returns status 5 if the poll budget expires and status 6 if a program error is reported. Status 4 covers unknown status bits. The returned `flash_status` preserves the final sample. `71h` clears sticky result bits before the controller starts a new operation.

The passive HyperFlash profile decodes the program frames with their actual load and confirm boundaries. The transfer following `70h` is marked `hyperflash_status_read`. See [erase and suspend/resume](hyperflash_erase.md) for overlapping a program operation with a suspended sector erase, and [sector protection](hyperflash_protection.md) for program failure status on a locked sector. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, word and buffer programming](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=29) · [Status Register](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=40)
