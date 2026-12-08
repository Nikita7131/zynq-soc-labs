/* audio_port.h - the audio port of the Lab 5 system.
 *
 * On the DE1-SoC the Audio_Subsystem gives the program four registers:
 *   +0 control    bit 2 CR (clear the read FIFOs), bit 3 CW (clear the write FIFOs)
 *   +4 fifospace  WSLC[31:24] WSRC[23:16] RALC[15:8] RARC[7:0]
 *   +8 leftdata   read: next left sample of the input, write: left sample to output
 *   +C rightdata  the same for the right channel
 * Each FIFO holds 128 samples; the codec WM8731 fills/empties them at the sampling rate.
 * Here USB brings the samples in packets once per 1 ms (8 frames at 8 kHz, 48 at
 * 48 kHz), so the FIFOs hold 256 samples: the program of the tutorial reads only
 * when there are more than 96, and a 48-frame packet must still fit.
 *
 * Here the codec is the PC: the board is a USB Audio Class 2 device (USB0 of the PS).
 * What the PC plays to the board fills the read FIFOs, the write FIFOs are sent to
 * the PC as the board's "microphone". The functions below have the meaning of
 * the four registers, so the program of the tutorial changes only in the access.
 */
#ifndef AUDIO_PORT_H
#define AUDIO_PORT_H

#define AUDIO_FIFO_DEPTH 256          /* power of 2; the fifospace fields show at most 255 */

#define AUDIO_CR 0x4                /* control: clear the read (input) FIFOs  */
#define AUDIO_CW 0x8                /* control: clear the write (output) FIFOs */

int          audio_init(void);      /* start the USB audio device ("AV_Config") */
void         audio_control(int value);
unsigned int audio_fifospace(void);
int          audio_read_left(void);
int          audio_read_right(void);
void         audio_write_left(int sample);
void         audio_write_right(int sample);

#endif
