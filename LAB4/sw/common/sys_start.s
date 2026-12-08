/* sys_start.s - entry point for C programs with semihosting: switch to System
   mode (user registers, privileged) so that the semihosting SVC does not
   overwrite the program's LR, then go to the newlib/rdimon start-up (_start),
   which asks the debugger for the heap and stack (SYS_HEAPINFO) and calls main. */
        .text
        .global _sys_start
_sys_start:
        MSR     CPSR_c, #0xDF           /* System mode, IRQ and FIQ masked */
        B       _start
