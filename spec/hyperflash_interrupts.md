# HyperFlash INT# and interrupt registers

The HyperFlash responder exposes the active-low, open-drain signal `hyperflash_int_n`. Connect it to the bench's interrupt net and use a pull-up such as `tri1`. For an instance named `flash`, use `assign flash_irq_n = flash.hyperflash_int_n;`. The responder drives zero while an enabled event is pending and releases the line otherwise. This signal is available on the responder interface without additional required interface ports.

Use `hyperflash_interrupt_access` or `hyperbus_hyperflash_interrupt_seq` in standby array mode. The controller sends the two unlock writes followed by the register selector. Only the first word of the following transaction transfers the register value.

| Operation | Selector | Following transaction |
| --- | --- | --- |
| `IRQ_READ_ICR` | `C4h` | Read the Interrupt Configuration Register. |
| `IRQ_READ_ISR` | `C5h` | Read the Interrupt Status Register without clearing it. |
| `IRQ_LOAD_ICR` | `36h` | Write the new mask. A zero enables each selected source. |
| `IRQ_CLEAR_ISR` | `37h` | Write ones for the pending events to acknowledge. |

ICR[15] is the global mask. Bits 4, 1, and 0 mask Busy-to-Ready, ECC two-bit detection, and ECC one-bit correction, respectively. The corresponding ISR bits go low when enabled events occur. Load one in an ICR source bit to mask that source and clear its pending event. Setting ICR[15] clears the ISR and releases INT#. When several sources are pending, INT# stays low until all enabled pending sources are cleared or masked. An ECC status overlay exit clears ECCSR reporting state independently of interrupt acknowledgement.

ISR[2] reports power-on reset and does not drive INT#. It starts low on profile initialization and returns high after hardware reset or acknowledgement. Hardware reset disables interrupts and releases INT#. Busy-to-Ready events follow the modeled Status Register readiness transitions, including supported suspend transitions. ECC events follow the detected fault in a half-page, including a two-bit event that also stalls RWDS.

The passive monitor records `hyperflash_interrupt_access` for both selector and register transfers. The observed bus data supplies the ICR or ISR value. Use the interrupt net to observe assertion and release. Gate review and runtime verification are deferred.

[Infineon HyperFlash datasheet, INT# operation and register fields](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=67) · [Command definitions](https://www.infineon.com/assets/row/public/documents/10/49/infineon-512mb-64mb256mb-32mb128mb-16mb1-8v-3-datasheet-en.pdf#page=75)
