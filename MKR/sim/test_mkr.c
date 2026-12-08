/* Host test of the MKR program logic: command parsing and the display text */
#include <stdio.h>
#include "mkr_host.c"
static void hexdig(unsigned v, char *o) {           /* segments -> text */
    for (int i = 0; i < 4; i++) {
        unsigned char s = (v >> (24 - 8*i)) & 0x7F; char c = '?';
        if (s == SEG_BLANK) c = ' '; else if (s == SEG_MINUS) c = '-';
        for (int k = 0; k < 10; k++) if (seg7[k] == s) c = '0' + k;
        o[i] = c;
    }
    o[4] = 0;
}
int main(void) {
    const char *cmds[] = {"1,12,34", "1,255,255", "1,0,7", "1, 9 ,9", "2,3,4", "1,256,1", "1,3", "1,3,4,5", "1,a,2", "1,1000,1", ""};
    for (int i = 0; i < 11; i++) {
        unsigned x, y; int r = parse_command(cmds[i], &x, &y);
        if (r == 0) printf("\"%s\" -> x=%u y=%u p=%u\n", cmds[i], x, y, x*y);
        else        printf("\"%s\" -> ERR\n", cmds[i]);
    }
    unsigned vals[] = {0, 7, 408, 9999, 10000, 65025};
    char o[5];
    for (int i = 0; i < 6; i++) {
        display_number(vals[i]); hexdig(fake_reg[5], o);
        printf("%5u -> [%s]", vals[i], o);
        if (line_len > 4) { printf(" scroll:"); for (int k = 0; k < line_len - 4 + 1; k++) { scroll_step(); hexdig(fake_reg[5], o); printf(" [%s]", o); } }
        printf("\n");
    }
    return 0;
}
