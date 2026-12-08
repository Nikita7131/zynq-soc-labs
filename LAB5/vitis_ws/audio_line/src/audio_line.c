#include "address_map_arm.h"
#include "audio_port.h"
#include "pc_control.h"

/* globals */
#define BUF_SIZE 480000 // about 10 seconds of buffer (@ 48K samples/sec, line input)
#define BUF_THRESHOLD 96 // 75% of 128 word buffer

/* function prototypes */
void check_KEYs(int *, int *, int *);
void report_state(int led);

/* the buffers are global: 2 x 1.9 MB do not fit on the stack of the BSP */
int left_buffer[BUF_SIZE];
int right_buffer[BUF_SIZE];

/*******************************************************************************
 * This program performs the following:
 * 	1. records audio for 10 seconds when KEY[0] is pressed. LEDR[0] is lit
 *	   while recording.
 * 	2. plays the recorded audio when KEY[1] is pressed. LEDR[1] is lit while
 *	   playing.
 * Individual task 1: line input - the audio port works at 48 kHz (built with
 * SAMPLE_RATE = 48000), the buffers hold 10 s at this rate.
 * The audio input is what the PC plays to the board (USB sound card
 * "Smart ZYNQ Lab5 Audio"), the output is recorded by the PC from the same card.
 ******************************************************************************/
int main(void) {
    /* Declare volatile pointers to I/O registers (volatile means that IO load
       and store instructions will be used to access these pointer locations,
       instead of regular memory loads and stores) */
    volatile int * red_LED_ptr = (int *)LED_BASE;

    /* used for audio record/playback */
    int fifospace;
    int record = 0, play = 0, buffer_index = 0;

    /* start the audio port (on the DE1-SoC AV_Config sets up the codec at power-up) */
    audio_init();
    pc_control_init();
    *(red_LED_ptr) = 0x0;

    /* read and echo audio data */
    record = 0;
    play   = 0;

    while (1) {
        check_KEYs(&record, &play, &buffer_index);
        report_state(*(red_LED_ptr));
        if (record) {
            *(red_LED_ptr) = 0x1; // turn on LEDR[0]
            fifospace = audio_fifospace(); // read the audio port fifospace register
            if ((fifospace & 0x000000FF) > BUF_THRESHOLD) // check RARC
            {
                // store data until the the audio-in FIFO is empty or the buffer
                // is full
                while ((fifospace & 0x000000FF) && (buffer_index < BUF_SIZE)) {
                    left_buffer[buffer_index]  = audio_read_left();
                    right_buffer[buffer_index] = audio_read_right();
                    ++buffer_index;

                    if (buffer_index == BUF_SIZE) {
                        // done recording
                        record         = 0;
                        *(red_LED_ptr) = 0x0; // turn off LEDR
                    }
                    fifospace = audio_fifospace(); // read the audio port fifospace register
                }
            }
        } else if (play) {
            *(red_LED_ptr) = 0x2; // turn on LEDR_1
            fifospace = audio_fifospace(); // read the audio port fifospace register
            if ((fifospace & 0x00FF0000) > BUF_THRESHOLD) // check WSRC
            {
                // output data until the buffer is empty or the audio-out FIFO
                // is full
                while ((fifospace & 0x00FF0000) && (buffer_index < BUF_SIZE)) {
                    audio_write_left(left_buffer[buffer_index]);
                    audio_write_right(right_buffer[buffer_index]);
                    ++buffer_index;

                    if (buffer_index == BUF_SIZE) {
                        // done playback
                        play           = 0;
                        *(red_LED_ptr) = 0x0; // turn off LEDR
                    }
                    fifospace = audio_fifospace(); // read the audio port fifospace register
                }
            }
        }
    }
}

/****************************************************************************************
 * Subroutine to read KEYs
****************************************************************************************/
void check_KEYs(int * KEY0, int * KEY1, int * counter) {
    volatile int * KEY_ptr   = (int *)KEY_BASE;
    int            KEY_value;

    KEY_value = *(KEY_ptr); // read the pushbutton KEY values
    while (*KEY_ptr)
        ; // wait for pushbutton KEY release

    switch (pc_key()) {     // the same buttons from the PC (UART): '0' = KEY0, '1' = KEY1
    case '0': KEY_value = 0x1; break;
    case '1': KEY_value = 0x2; break;
    }

    if (KEY_value == 0x1) // check KEY0
    {
        // reset counter to start recording
        *counter = 0;
        // clear audio-in FIFO
        audio_control(AUDIO_CR);
        audio_control(0);

        *KEY0 = 1;
    } else if (KEY_value == 0x2) // check KEY1
    {
        // reset counter to start playback
        *counter = 0;
        // clear audio-out FIFO
        audio_control(AUDIO_CW);
        audio_control(0);

        *KEY1 = 1;
    }
}

/****************************************************************************************
 * Subroutine to send the state of the program (LEDR) to the PC when it changes
****************************************************************************************/
void report_state(int led) {
    static int last = -1;

    if (led != last) {
        pc_report(led == 0x1 ? "REC" : led == 0x2 ? "PLAY" : "IDLE");
        last = led;
    }
}
