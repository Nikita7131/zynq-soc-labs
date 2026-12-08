/* Minimal start-up for C programs: stack, small-data anchors, zero .bss,
   call main(), stay in a loop if it returns. */
	.section .vectors, "ax"
	.global _start
_start:
	addik	r1, r0, _stack_top
	addik	r13, r0, _SDA_BASE_
	addik	r2, r0, _SDA2_BASE_
	addik	r5, r0, __bss_start
	addik	r6, r0, __bss_end
1:	cmpu	r7, r6, r5		/* r7 = r5 - r6, negative while r5 < r6 */
	bgei	r7, 2f
	swi	r0, r5, 0
	addik	r5, r5, 4
	bri	1b
2:	brlid	r15, main
	nop
3:	bri	3b
