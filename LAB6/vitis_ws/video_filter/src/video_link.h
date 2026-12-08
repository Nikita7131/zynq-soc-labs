/* video_link.h - the "camera" of the Lab 6 system.
 *
 * On the DE1-SoC the camera signal goes through the video decoder ADV7180 (set up by
 * AV_Config) into Video_In_Subsystem, which writes the frames into the pixel buffer.
 * Here the camera is on the PC: the board is a USB CDC-ACM device (/dev/ttyACM0) and
 * the PC sends the frames over it. The USB interrupt passes the pixels to the video
 * input of video_sys in the PL, the rest (Video-In enable, edge detection, pixel buffer,
 * HDMI output) is hardware with the DE1-SoC registers.
 *
 * Protocol (PC -> board):
 *   "FRM0" + 320*240*2 bytes   a frame, RGB565 little endian, raster order
 *   "GET0"                     send the pixel buffer back (what the HDMI shows):
 *                              "OUT0" + status word + 320*240*2 bytes
 *                              status: bit0 video in on, bit1 edge detection on,
 *                              [15:8] threshold, [19:16] gain, [31:20] frames received
 *   "KEY" + c                  a button pressed on the PC (read with link_key())
 */
#ifndef VIDEO_LINK_H
#define VIDEO_LINK_H

int  video_link_init(void);   /* start the USB device ("AV_Config") */
int  link_key(void);          /* last button character from the PC, 0 if none */

#endif
