#include "address_map_arm.h"
#include "video_link.h"

#define VIDEO_IN_ENABLE 0x00000004

/* Individual task (part 1): the program of the tutorial with settings of the
 * edge detection filter.
 *   KEY0           picture / video
 *   SW0            edge detection on/off
 *   SW1..SW3       threshold: 0 = gray edges, 1..7 -> 32 * n (black/white edges)
 *   SW4..SW5       gain: 1, 2, 4, 8 (x 1/4 .. x 2 of |Gx| + |Gy|)
 *   LEDR           the threshold (LEDR7..0) while the filter is on
 * From the PC: 'k' = KEY0, 'e' = SW0, 't' = next threshold, 'g' = next gain.
 */
int main(void) {
    volatile int * video_in_ptr          = (int *) VIDEO_IN_BASE;
    volatile int * edge_detection_in_ptr = (int *) EDGE_DETECT_CTRL_BASE;
    volatile int * KEY_ptr               = (int *) KEY_BASE;
    volatile int * SW_ptr                = (int *) SW_BASE;
    volatile int * LEDR_ptr              = (int *) LEDR_BASE;
    static const int gains[4] = {1, 2, 4, 8};
    int pc_sw = 0, pc_thr = 0, pc_gain = 2;

    video_link_init();

    int video_in        = VIDEO_IN_ENABLE;
    *(video_in_ptr + 3) = video_in; // Enable the video input
    *(KEY_ptr + 3)      = 0xF; // Make sure the edge capture register is cleared

    while (1) {
        int keys = *(KEY_ptr + 3); // Read edge capture register
        int pc   = link_key();
        if (pc == 'k') keys |= 0x1;
        if (pc == 'e') pc_sw ^= 0x1;
        if (pc == 't') pc_thr  = (pc_thr + 1) & 7;
        if (pc == 'g') pc_gain = (pc_gain + 1) & 3;
        if (keys != 0x0) {
            video_in ^= VIDEO_IN_ENABLE; // Toggle between picture and video
            *(video_in_ptr + 3) = video_in;
            *(KEY_ptr + 3)      = keys; // Clear edge capture register
        }

        int switches = *SW_ptr;
        int edge = (switches | pc_sw) & 0x1;
        int thr  = ((switches >> 1) & 7) ? ((switches >> 1) & 7) : pc_thr;
        int gsel = ((switches >> 4) & 3) ? ((switches >> 4) & 3) : pc_gain;

        *(edge_detection_in_ptr + 1) = (gains[gsel] << 8) | (thr * 32);   // settings
        *(edge_detection_in_ptr)     = edge;                              // on/off
        *(LEDR_ptr) = edge ? (thr * 32) : 0;
    }
}
