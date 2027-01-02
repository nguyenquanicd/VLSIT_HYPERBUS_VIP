# HyperFlash sector protection

The HyperFlash responder models the S26KL-S/S26KS-S persistent protection method for main and optional [parameter sectors](hyperflash_parameter_sectors.md). Each sector has a volatile Dynamic Protection Bit (DYB) and a nonvolatile Persistent Protection Bit (PPB). A sector is protected when either bit reads zero. Hardware reset clears DYB protection, releases the global PPB write lock, and retains completed PPB changes. The command-space exit returns to array access and preserves both kinds of protection.

Call `hyperflash_sector_protection` or use `hyperbus_hyperflash_protection_seq` from array mode. Set `p_request` and, for a sector operation, `p_address` to any word address in that sector. The service enters the selected Alternate Sector Overlay (ASO) after the two unlock writes and issues the common exit command before returning. Raw traffic can also use the two-write legacy exit, `90h` followed by `00h`.

| Request | Effect |
| --- | --- |
| `READ_DYB`, `SET_DYB`, `CLEAR_DYB` | Read the volatile bit, apply volatile protection, or remove volatile protection. |
| `READ_PPB`, `PROGRAM_PPB` | Read the persistent bit or apply persistent protection to one sector. |
| `ERASE_ALL_PPB` | Remove persistent protection from every sector while PPB writes are enabled. |
| `READ_PPB_LOCK`, `LOCK_PPB` | Read the global PPB lock bit or disable further PPB changes until hardware reset. |
| `READ_SECTOR_PROTECTION` | Return overall protection, DYB and PPB in bits 0, 1 and 2. Each bit is active low. |

Read results appear in `value` or `p_value`. Only the first word of an ASO read is defined. PPB program and erase use the configurable `hyperflash_ppb_program_time` and `hyperflash_ppb_erase_time` and return the polled Status Register in `flash_status` or `p_flash_status`. Allow enough polls for the chosen timing. If polling times out, wait for ready and send the ASO exit command before resuming array traffic.

A protected array program, protected sector erase, or PPB update blocked by the global lock leaves the addressed storage intact. After `hyperflash_protection_error_time`, status reports SR[1] and SR[4] for program or SR[1] and SR[5] for erase. Chip erase skips protected sectors and preserves their contents without adding a protection error. Hardware reset cancels an unfinished PPB update. The passive monitor reports the command space and flags the combined protection read. These fields describe decoded traffic. The returned word carries the device's observed protection status.

This protection profile covers the persistent protection method and the command spaces above. ASP configuration, password protection and physical nonvolatile timing remain outside this profile. See [Secure Silicon Region](hyperflash_ssr.md) for the independent OTP region locks and [half-page ECC](hyperflash_ecc.md) for the array error model. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, sector protection and command sequences](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=60)
