#include "address_map_arm.h"
#include "video_link.h"

#define VIDEO_IN_ENABLE 0x00000004

/* This program demonstrates use of video-in and edge detection in the computer.
 *
 * It performs the following:
 * 	1. enables the video-in
 * 	2. changes between regular video and edge detection based upon SW[0]
 * 	3. when a key is pressed takes a picture: ie. captures a current frame and
 * stops the video in
 * The camera is on the PC (frames over USB); the same buttons can be pressed from the
 * PC: 'k' = KEY0, 'e' = SW0.
 */
int main(void) {
    volatile int * video_in_ptr				= (int *) VIDEO_IN_BASE;
	volatile int * edge_detection_in_ptr	= (int *) EDGE_DETECT_CTRL_BASE;
    volatile int * KEY_ptr					= (int *) KEY_BASE;
    volatile int * SW_ptr					= (int *) SW_BASE;
    int pc_sw = 0;                          // SW0 from the PC

    video_link_init();                      // the "camera" (on the DE1-SoC: AV_Config + ADV7180)

    int video_in        = VIDEO_IN_ENABLE;
    *(video_in_ptr + 3) = video_in; // Enable the video input
    *(KEY_ptr + 3)      = 0xF; // Make sure the edge capture register is cleared

    while (1) {
        int keys = *(KEY_ptr + 3); // Read edge capture register
        int pc   = link_key();     // a button from the PC
        if (pc == 'k') keys |= 0x1;
        if (pc == 'e') pc_sw ^= 0x1;
        if (keys != 0x0) {
            video_in ^= VIDEO_IN_ENABLE; // Toggle between picture and video
            *(video_in_ptr + 3) = video_in;
            *(KEY_ptr + 3)      = keys; // Clear edge capture register
        }

        int switches = *SW_ptr | pc_sw; // Toggle between video and edge detection
        *(edge_detection_in_ptr) = (switches & 0x1);
    }
}
