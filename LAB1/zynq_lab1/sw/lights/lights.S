/* Step 21 of the tutorial (lights.s) for MicroBlaze: copy the switches
   (8 buttons) to the LEDs forever.
   Nios II            MicroBlaze
   movia r2, X        addik r5, r0, X   (assembler adds the imm prefix for 32 bits)
   ldbio r4, 0(r2)    lwi   r7, r5, 0   (AXI GPIO data register, offset 0)
   stbio r4, 0(r3)    swi   r7, r6, 0
   br LOOP            bri   LOOP
   Base addresses: see address_map.txt. */
	.equ	switches, 0x40010000
	.equ	leds,     0x40000000

	.section .vectors, "ax"
	.global	_start
_start:	addik	r5, r0, switches
	addik	r6, r0, leds
LOOP:	lwi	r7, r5, 0
	swi	r7, r6, 0
	bri	LOOP
