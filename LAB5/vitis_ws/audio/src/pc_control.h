/* pc_control.h - the buttons of the board from the PC (UART0, 115200 8N1):
 *   '0' = KEY0, '1' = KEY1, 'f' = SW0 (filter on/off)
 * and the state of the program back to the PC ("REC", "PLAY", "IDLE", ...). */
#ifndef PC_CONTROL_H
#define PC_CONTROL_H

void pc_control_init(void);   /* skip what the UART received before the start */
int  pc_key(void);            /* the received command character, 0 if none */
void pc_report(const char *state);

#endif
