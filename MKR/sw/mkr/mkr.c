/* MKR: product of two 8-bit numbers on a MicroBlaze system.
 *
 *   UART in : "$1,x,y;"      x, y = 0..255 (decimal)
 *   UART out: "$1=x*y;"      (or "$1=ERR;" for a bad command)
 *   LEDs    : x and y in binary, in turn, 1 s each
 *   HEX3..0 : the product in decimal; up to 9999 it stands still,
 *             five digits (up to 65025) scroll from right to left
 *
 * No interrupts: the main loop polls the UART and the free-running timer.
 */
#define UART_RX    (*(volatile unsigned int *) 0x40600000)
#define UART_TX    (*(volatile unsigned int *) 0x40600004)
#define UART_STAT  (*(volatile unsigned int *) 0x40600008)
#define UART_CTRL  (*(volatile unsigned int *) 0x4060000C)
#define LEDS       (*(volatile unsigned int *) 0x40000000)
#define HEX        (*(volatile unsigned int *) 0x40010000)
#define TMR_TCSR0  (*(volatile unsigned int *) 0x41C00000)
#define TMR_TLR0   (*(volatile unsigned int *) 0x41C00004)
#define TMR_TCR0   (*(volatile unsigned int *) 0x41C00008)

#define STAT_RX_VALID 0x01
#define STAT_TX_FULL  0x08

#define CLK_HZ       50000000u
#define LED_PERIOD   (CLK_HZ)            /* x / y on the LEDs: 1 s each */
#define SCROLL_STEP  (CLK_HZ / 10 * 3)   /* scrolling: 0.3 s per position */

/* segments: bit k = segment k (a..g), 1 = on */
static const unsigned char seg7[10] = {0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F};
#define SEG_BLANK 0x00
#define SEG_MINUS 0x40

/* ------------------------------------------------------------------ UART */
static void uart_putc(char c)
{
	while (UART_STAT & STAT_TX_FULL)
		;
	UART_TX = (unsigned char)c;
}

static void uart_puts(const char *s)
{
	while (*s)
		uart_putc(*s++);
}

/* unsigned -> decimal text, returns the number of digits */
static int utoa10(unsigned int v, char *buf)
{
	char tmp[10];
	int n = 0, i;

	do {
		tmp[n++] = '0' + v % 10;
		v /= 10;
	} while (v);
	for (i = 0; i < n; i++)
		buf[i] = tmp[n - 1 - i];
	buf[n] = 0;
	return n;
}

/* ------------------------------------------------------------------ display */
static unsigned char line[16];   /* segments of the text to show */
static int line_len;             /* 0..4: static; > 4: scrolling */
static int scroll_pos;

static void show_segments(const unsigned char d[4])   /* d[0] = HEX3 (left) */
{
	HEX = (d[0] << 24) | (d[1] << 16) | (d[2] << 8) | d[3];
}

static void display_number(unsigned int v)
{
	char txt[8];
	int n = utoa10(v, txt), i;

	if (n <= 4) {                         /* right-aligned, blanks on the left */
		unsigned char d[4];
		for (i = 0; i < 4; i++)
			d[i] = (i < 4 - n) ? SEG_BLANK : seg7[txt[i - (4 - n)] - '0'];
		show_segments(d);
		line_len = 0;
	} else {                              /* "    65025    ": enters on the right */
		line_len = 0;
		for (i = 0; i < 4; i++) line[line_len++] = SEG_BLANK;
		for (i = 0; i < n; i++) line[line_len++] = seg7[txt[i] - '0'];
		for (i = 0; i < 4; i++) line[line_len++] = SEG_BLANK;
		scroll_pos = 0;
		show_segments(&line[0]);
	}
}

static void scroll_step(void)
{
	if (line_len <= 4)
		return;
	scroll_pos++;
	if (scroll_pos > line_len - 4)
		scroll_pos = 0;
	show_segments(&line[scroll_pos]);
}

/* ------------------------------------------------------------------ command */
/* "1,x,y" -> 0 and x, y in 0..255; -1 if the text is wrong */
static int parse_number(const char **p, unsigned int *v)
{
	int digits = 0;

	*v = 0;
	while (**p == ' ') (*p)++;
	while (**p >= '0' && **p <= '9') {
		*v = *v * 10 + (**p - '0');
		(*p)++;
		if (++digits > 3)
			return -1;
	}
	while (**p == ' ') (*p)++;
	return digits ? 0 : -1;
}

static int parse_command(const char *s, unsigned int *x, unsigned int *y)
{
	unsigned int id;

	if (parse_number(&s, &id) || id != 1 || *s++ != ',')
		return -1;
	if (parse_number(&s, x) || *s++ != ',')
		return -1;
	if (parse_number(&s, y) || *s != 0)
		return -1;
	return (*x <= 255 && *y <= 255) ? 0 : -1;
}

int main(void)
{
	char cmd[32], txt[12];
	int cmd_len = -1;                 /* -1: waiting for '$' */
	unsigned int x = 0, y = 0, have_values = 0, show_y = 0;
	unsigned int t_led, t_scroll, now;
	static const unsigned char dashes[4] = {SEG_MINUS, SEG_MINUS, SEG_MINUS, SEG_MINUS};

	/* free-running up counter at 50 MHz */
	TMR_TLR0 = 0;
	TMR_TCSR0 = 0x20;                 /* LOAD0 */
	TMR_TCSR0 = 0x90;                 /* ENT0 | ARHT0, count up */
	t_led = t_scroll = TMR_TCR0;

	UART_CTRL = 0x3;                  /* reset the FIFOs */
	LEDS = 0;
	show_segments(dashes);
	uart_puts("\r\nMKR: MicroBlaze multiplier. Send $1,x,y;  (x, y = 0..255)\r\n");

	for (;;) {
		/* ---- UART: collect "$...;" */
		if (UART_STAT & STAT_RX_VALID) {
			char c = (char)UART_RX;
			if (c == '$') {
				cmd_len = 0;
			} else if (cmd_len >= 0) {
				if (c == ';') {
					unsigned int a, b;
					cmd[cmd_len] = 0;
					cmd_len = -1;
					if (parse_command(cmd, &a, &b) == 0) {
						unsigned int p = a * b;          /* hardware multiplier */
						x = a; y = b; have_values = 1; show_y = 0;
						LEDS = x;
						t_led = TMR_TCR0;
						display_number(p);
						t_scroll = TMR_TCR0;
						uart_puts("$1=");
						utoa10(p, txt);
						uart_puts(txt);
						uart_puts(";\r\n");
					} else {
						uart_puts("$1=ERR;\r\n");
					}
				} else if (c != '\r' && c != '\n') {
					if (cmd_len < (int)sizeof(cmd) - 1)
						cmd[cmd_len++] = c;
					else
						cmd_len = -1;               /* too long: drop it */
				}
			}
		}

		/* ---- timers: LEDs x <-> y, scrolling */
		now = TMR_TCR0;
		if (have_values && now - t_led >= LED_PERIOD) {
			t_led += LED_PERIOD;
			show_y ^= 1;
			LEDS = show_y ? y : x;
		}
		if (now - t_scroll >= SCROLL_STEP) {
			t_scroll += SCROLL_STEP;
			scroll_step();
		}
	}
}
