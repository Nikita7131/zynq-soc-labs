/* Self-study task 2: dot product  sum A(i) * B(i)  (MicroBlaze version of
   the Nios II program from the tutorial). Expected result: 500 (0x1F4).
   Nios II                 MicroBlaze
   movia r2, AVECTOR       addik r5, r0, AVECTOR
   ldw   r4, 0(r4)         lwi   r7, r7, 0
   mul   r8, r6, r7        mul   r11, r9, r10   (needs C_USE_HW_MUL = 1)
   subi  r4, r4, 1         addik r7, r7, -1
   bgt   r4, r0, LOOP      bgti  r7, LOOP
   stw   r5, X(r0)         swi   r8, r0, X                                */
	.section .vectors, "ax"
	.global	_start
_start:	addik	r5, r0, AVECTOR		/* r5 = pointer to vector A */
	addik	r6, r0, BVECTOR		/* r6 = pointer to vector B */
	addik	r7, r0, N
	lwi	r7, r7, 0		/* r7 = loop counter */
	add	r8, r0, r0		/* r8 = accumulated sum */
LOOP:	lwi	r9, r5, 0		/* next element of A */
	lwi	r10, r6, 0		/* next element of B */
	mul	r11, r9, r10		/* their product */
	add	r8, r8, r11		/* add to the sum */
	addik	r5, r5, 4		/* advance pointer A */
	addik	r6, r6, 4		/* advance pointer B */
	addik	r7, r7, -1		/* decrement the counter */
	bgti	r7, LOOP		/* loop again if not finished */
	addik	r12, r0, DOT_PRODUCT
	swi	r8, r12, 0		/* store the result in memory */
STOP:	bri	STOP

	.align	2
N:		.word	6
AVECTOR:	.word	5, 3, -6, 19, 8, 12
BVECTOR:	.word	2, 14, -3, 2, -5, 36
DOT_PRODUCT:	.space	4
