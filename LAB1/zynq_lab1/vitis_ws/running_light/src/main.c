/* Self-study task 1: a more complex dependence between the switches and the
   LEDs. Template from the tutorial:
       #define switches (volatile char *) 0x0002010
       #define leds     (char *) 0x0002000
       void main() { while (1) *leds = *switches; }
   Buttons (1 = pressed) select the mode:
     none        - running light, one LED goes 1 -> 8 and wraps
     butt1       - running light in the other direction
     butt2       - "ping-pong": the LED bounces between the ends
     butt3       - bar graph fills up and empties
     butt4       - all LEDs blink together
     butt5..8    - speed: each pressed button makes it 2x faster
*/
#define switches (*(volatile unsigned int *) 0x40010000)
#define leds     (*(volatile unsigned int *) 0x40000000)

#define CPU_HZ 50000000u

static void delay(unsigned int loops)
{
	while (loops--)
		__asm__ volatile ("nop");
}

int main(void)
{
	unsigned int step = 0;
	unsigned int pos = 0, dir = 1, bar = 0;

	for (;;) {
		unsigned int sw = switches & 0xff;
		unsigned int pattern;

		if (sw & 0x01) {			/* reverse running light */
			pos = (pos + 7) & 7;
			pattern = 1u << pos;
		} else if (sw & 0x02) {			/* ping-pong */
			if (pos == 7) dir = 0;
			if (pos == 0) dir = 1;
			pos = dir ? pos + 1 : pos - 1;
			pattern = 1u << pos;
		} else if (sw & 0x04) {			/* bar graph 0..8..0 */
			bar = (bar + 1) % 16;
			pattern = 0xffu >> (8 - (bar <= 8 ? bar : 16 - bar));
		} else if (sw & 0x08) {			/* blink */
			pattern = (step & 1) ? 0xff : 0x00;
		} else {				/* running light */
			pos = (pos + 1) & 7;
			pattern = 1u << pos;
		}
		leds = pattern;
		step++;

		/* ~0.2 s per step (a loop iteration is a few cycles), faster with butt5..8 */
		unsigned int loops = CPU_HZ / 4 / 5;
		for (unsigned int b = 0x10; b <= 0x80; b <<= 1)
			if (sw & b)
				loops >>= 1;
		delay(loops);
	}
}
