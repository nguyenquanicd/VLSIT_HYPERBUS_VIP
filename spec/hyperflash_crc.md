# HyperFlash CRC address space overlay

The HyperFlash responder computes a 32-bit check value over an inclusive range of array word addresses. It uses the Castagnoli polynomial `1EDC6F41h`, an initial value of zero, MSB-first input and no final XOR. Each 16-bit word contributes its high byte first. The calculation uses the current parameter-sector map and the modeled array data after ECC correction.

| Operation | Bus transaction |
| --- | --- |
| Enter CRC ASO | Two unlock writes followed by `78h` at word offset `555h`. |
| Set range start | Write `C3h` to the first word address. |
| Set range end and start | Write `3Ch` to the last word address. |
| Suspend or resume | Write `C0h` or `C1h`, respectively. |
| Read lower or upper result | Write `60h`, then read a word address with low nibble 0 or 1, respectively. |
| Exit | Write `F0h`. |

The end address must be at least two words above the start. A raw request with a shorter range or no start sets SR[3] and leaves the result indeterminate. A valid range starts with a zero result and SR[7] clear. Completion returns SR[7] set and makes the two result words available. The model uses configurable startup and per-word times. Hardware reset clears the addresses and result registers. Exiting the overlay stops any in-progress calculation.

The responder models the suspend and resume delays and the resuspend interval. Wait for SR[7] and SR[8] to become set after suspend before reading the main array. Programming and erase remain blocked while a CRC operation is suspended. Resume preserves the outstanding calculation time. CRC accesses are available in standby with other overlays closed. Locked Read Password mode permits its normal boot access and password command set.

Use `hyperflash_crc_access` or the UVM sequence `hyperbus_hyperflash_crc_seq`. `CRC_RUN` starts, polls, reads both result words and exits. `CRC_BEGIN` leaves the operation running so the bench can issue `CRC_PAUSE` and `CRC_CONTINUE`. Then use `CRC_GET_RESULT` and `CRC_LEAVE`. Set the poll budget to cover the selected range and model timing. The passive monitor reports decoded CRC commands and marks selected result reads. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, check-value sequence and data ordering](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=8) · [Infineon CRC calculation parameters](https://community.infineon.com/t5/Knowledge-Base-Articles/CRC-32-Parameters-Used-in-Cypress-S26KL-S-S26KS-S-HyperFlash-Family/ta-p/249843) · [CRC command definitions](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=78)
