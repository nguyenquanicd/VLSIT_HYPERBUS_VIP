# HyperFlash Secure Silicon Region

The Secure Silicon Region (SSR) is a 1 KiB OTP store shared across the device and separate from the main array. The responder maps it into the selected sector on an SSR entry sequence of the two unlock writes followed by `88h` at word offset `555h` of that sector. Other sectors continue to read from the main array. The model defines the 512 documented SSR words and returns unknown data for the rest of the selected sector. Software Reset with `F0h`, or the two unlock writes followed by `90h` and `00h`, exits the overlay.

| Word offsets | Contents |
| --- | --- |
| `000h` to `007h` | Read-only 128-bit factory value. The bench may set a synthetic value before `serve()` using `configure_hyperflash_ssr_id`. |
| `008h` to `009h` | One active-low lock bit per 32-byte region. Bits 0 through 15 are in the first word. |
| `00Ah` to `00Fh` | Reserved words in region zero, initially erased and programmable. |
| `010h` to `1FFh` | User OTP data in regions 1 through 31. |

The responder supports no-latency word program and write-buffer program, including buffer abort recovery. Programming clears bits, and repeated writes cannot restore zeros to ones. Raw programming addresses are decoded using A[8:0]. The lock check uses the resulting OTP word index. Erase operations on the main array leave the OTP store intact, and hardware reset preserves completed writes. When an operation targets the factory value with zero bits, it reports a program error. Programming a locked region reports a protection error. Region zero contains both lock words, so lock it after programming any other region locks needed by the bench.

The active configuration's SSR Freeze bit at xVCR[10] applies to the entire OTP region. A frozen program leaves the OTP unchanged without reporting a program error. The volatile freeze is held until hardware reset. NVCR with bit 10 clear reinstates that freeze on reset. The modeled program completion is atomic, and hardware reset cancels an unfinished write.

Use `hyperflash_read_ssr`, `hyperflash_program_ssr`, or `hyperflash_lock_ssr_region` with the selected sector base. The APIs use word offsets relative to that base and restrict reads and writes to the defined OTP range. The program service reads the target data before and after programming, comparing with the requested one-to-zero update. Status 6 indicates a reported programming failure or a readback that did not reflect the requested update. If polling times out, wait for ready and exit the SSR overlay before reusing the bus. The UVM sequence `hyperbus_hyperflash_ssr_seq` exposes all three operations. The passive monitor reports the selected SSR sector and overlay state. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, SSR layout and protection](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=58) · [SSR command definitions](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=76)
