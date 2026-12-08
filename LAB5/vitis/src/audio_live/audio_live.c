#include "address_map_arm.h"
#include "audio_port.h"
#include "pc_control.h"

/*******************************************************************************
 * Individual task (Lab 5), built with SAMPLE_RATE = 48000 (line input):
 *  2. the input audio goes to the output at once, without recording;
 *  3. with SW0 (butt1) pressed the stream goes through a low-pass filter;
 *     from the PC the filter is switched by 'f' over the UART.
 * LEDR[1] is lit while audio passes, LEDR[0] while the filter is on.
 *
 * Filter: FIR, 63 taps, Hamming window, cut-off 1 kHz at 48 kHz
 * (-1.3 dB at 500 Hz, -5.5 dB at 1 kHz, -31 dB at 2 kHz, < -50 dB from 3 kHz).
 * Coefficients in Q15, their sum is 32768 (gain 1 at 0 Hz).
 ******************************************************************************/
#define TAPS 63
static const short h[TAPS] = {
    -23, -21, -21, -20, -18, -15, -9, 0, 14, 34, 60, 93, 135, 184, 243, 309, 383, 465, 552, 644, 740, 836, 932, 1025, 1113, 1195, 1268, 1330, 1380, 1416, 1439, 1446, 1439, 1416, 1380, 1330, 1268, 1195, 1113, 1025, 932, 836, 740, 644, 552, 465, 383, 309, 243, 184, 135, 93, 60, 34, 14, 0, -9, -15, -18, -20, -21, -21, -23
};

/* delay lines of the two channels (circular) */
static int x_left[TAPS], x_right[TAPS];
static int pos;

static int fir(const int *x, int newest)
{
    long long acc = 0;
    int k, i = newest;

    for (k = 0; k < TAPS; k++) {
        acc += (long long)h[k] * x[i];
        i = (i == 0) ? TAPS - 1 : i - 1;
    }
    return (int)(acc >> 15);
}

int main(void) {
    volatile int * red_LED_ptr = (int *)LED_BASE;
    volatile int * SW_ptr      = (int *)SW_BASE;
    int fifospace, left, right, filter, pc_filter = 0, last = -1;

    audio_init();
    pc_control_init();

    while (1) {
        if (pc_key() == 'f')                       // the filter switch from the PC
            pc_filter ^= 1;
        filter = (*(SW_ptr) & 0x1) | pc_filter;    // SW0: filter on/off
        *(red_LED_ptr) = 0x2 | filter;
        if (filter != last) {
            pc_report(filter ? "LIVE FILTER" : "LIVE");
            last = filter;
        }

        fifospace = audio_fifospace();
        // while there are samples in the input FIFO and space in the output FIFO
        while ((fifospace & 0x000000FF) && (fifospace & 0x00FF0000)) {
            left  = audio_read_left();
            right = audio_read_right();

            x_left[pos]  = left;
            x_right[pos] = right;
            if (filter) {
                left  = fir(x_left, pos);
                right = fir(x_right, pos);
            }
            pos = (pos + 1) % TAPS;

            audio_write_left(left);
            audio_write_right(right);
            fifospace = audio_fifospace();
        }
    }
}
