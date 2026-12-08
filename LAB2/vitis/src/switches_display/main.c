/* Self-study task 2: the program controls what the seven-segment display
   shows; the value is set with the switches (8 buttons on this board).
   The display decodes every nibble of the register as a hex digit (hex7seg),
   so the program writes BCD to show a decimal number:
     digits 2..0 (right)  - value of the buttons 0..255 in decimal
     digit 3 (left)       - how many buttons are pressed, 0..8
   e.g. butt1 + butt3 = 0b00000101 -> "2005". */
#define switches (*(volatile unsigned int *) 0x40000000)   /* AXI GPIO */
#define to_hex   (*(volatile unsigned int *) 0x44A00000)   /* reg32_component */

/* 0..255 -> three BCD digits; no hardware divider, so subtract */
static unsigned int bcd3(unsigned int v)
{
	unsigned int hundreds = 0, tens = 0;

	while (v >= 100) { v -= 100; hundreds++; }
	while (v >= 10)  { v -= 10;  tens++; }
	return (hundreds << 8) | (tens << 4) | v;
}

static unsigned int ones(unsigned int v)
{
	unsigned int n = 0;

	for (; v; v >>= 1)
		n += v & 1;
	return n;
}

int main(void)
{
	for (;;) {
		unsigned int sw = switches & 0xff;

		to_hex = (ones(sw) << 12) | bcd3(sw);
	}
}
