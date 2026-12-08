/* lights.S - step 21 of the tutorial (lights.s) for MicroBlaze:
   copy the switches (8 buttons) to the LEDs forever.
   Nios II            MicroBlaze
   movia r2, X        addik r5, r0, X   (the assembler adds the imm prefix for 32 bits)
   ldbio r4, 0(r2)    lwi   r7, r5, 0   (AXI GPIO data register, offset 0)
   stbio r4, 0(r3)    swi   r7, r6, 0
   br LOOP            bri   LOOP
   In Vitis the start-up code of the BSP sets the stack and calls main. */
	.equ	switches, 0x40010000
	.equ	leds,     0x40000000

	.text
	.global	main
main:	addik	r5, r0, switches
	addik	r6, r0, leds
LOOP:	lwi	r7, r5, 0
	swi	r7, r6, 0
	bri	LOOP

/* main never returns; this exit() replaces the C library one that the BSP
   start-up code refers to, so stdio/malloc are not linked (8 KB of memory) */
	.text
	.global	exit
exit:	bri	exit
