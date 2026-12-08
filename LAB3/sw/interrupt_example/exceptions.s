/* exceptions.s - exception vector table and the IRQ handler.
   The IRQ handler asks the GIC which interrupt came (ICCIAR), calls its
   service routine and signals the end of the interrupt (ICCEOIR). */
        .include    "address_map_arm.s"

        .section    .vectors, "ax"
        .global     _vectors
_vectors:
        B       _start                  /* reset */
        B       SERVICE_UND             /* undefined instruction */
        B       SERVICE_SVC             /* software interrupt */
        B       SERVICE_ABT_INST        /* prefetch abort */
        B       SERVICE_ABT_DATA        /* data abort */
        .word   0                       /* unused */
        B       SERVICE_IRQ             /* IRQ interrupt */
        B       SERVICE_FIQ             /* FIQ interrupt */

        .text
SERVICE_IRQ:
        PUSH    {R0-R7, LR}
        LDR     R4, =MPCORE_GIC_CPUIF
        LDR     R5, [R4, #ICCIAR]       /* read the interrupt ID */

        CMP     R5, #MPCORE_PRIV_TIMER_IRQ
        BNE     NOT_TIMER
        BL      PRIV_TIMER_ISR
        B       EXIT_IRQ
NOT_TIMER:
        CMP     R5, #KEYS_IRQ
        BNE     EXIT_IRQ                /* spurious (1023) or unexpected */
        BL      KEY_ISR

EXIT_IRQ:
        STR     R5, [R4, #ICCEOIR]      /* end of interrupt */
        POP     {R0-R7, LR}
        SUBS    PC, LR, #4              /* return and restore CPSR */

/* the other exceptions are not used: stop here */
SERVICE_UND:        B   SERVICE_UND
SERVICE_SVC:        B   SERVICE_SVC
SERVICE_ABT_INST:   B   SERVICE_ABT_INST
SERVICE_ABT_DATA:   B   SERVICE_ABT_DATA
SERVICE_FIQ:        B   SERVICE_FIQ
        .end
