#!/usr/bin/env python3
"""Real terminal sessions with the board for the Lab 8 report screenshots: picocom on the
UART console inside a konsole window; pexpect types the commands, the output is the board's.
  term_demo.py chardev|timer|scroll|hexdisp|rtc"""
import os, sys, time, pexpect

DEV = '/dev/serial/by-id/usb-Digilent_Digilent_Adept_USB_Device_210357A7D00E-if01-port0'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROMPT = '# '


def typed(p, cmd, expect=PROMPT, timeout=30, pause=0.5):
    for ch in cmd:
        p.send(ch)
        time.sleep(0.02)
    p.send('\r')
    p.expect(expect, timeout=timeout)
    time.sleep(pause)


def console():
    p = pexpect.spawn(f'picocom -q -b 115200 {DEV}', encoding='utf-8', dimensions=(34, 110),
                      codec_errors='replace')
    p.logfile_read = sys.stdout
    time.sleep(1)
    p.send('\r')
    i = p.expect([PROMPT, 'login: '], timeout=10)
    if i == 1:
        p.send('root\r'); p.expect('assword: '); p.send('password\r'); p.expect(PROMPT)
    p.send('clear\r'); p.expect(PROMPT)
    typed(p, 'cd /root/lab8')
    return p


def chardev(p):
    typed(p, 'insmod chardev.ko')
    typed(p, 'ls -l /dev/chardev')
    typed(p, 'cat /dev/chardev')
    typed(p, 'echo -n "Smart ZYNQ SP, Lab 8" > /dev/chardev')
    typed(p, 'cat /dev/chardev; echo')
    typed(p, './chardev_user', expect='New message: ')
    typed(p, 'Hello from user space')
    typed(p, 'rmmod chardev')


def timer(p):
    typed(p, 'insmod timer_irq.ko')
    typed(p, 'sleep 5; devmem 0x43C00000', timeout=15)
    typed(p, 'grep -E "CPU|timer" /proc/interrupts')
    typed(p, 'devmem 0x43C02008; devmem 0x43C0200C; devmem 0x43C02004')
    typed(p, 'rmmod timer_irq')
    typed(p, 'dmesg | grep timer_irq')


def scroll(p):
    p.send('./scroll 300 &\r'); p.expect(PROMPT); time.sleep(1)
    typed(p, 'for i in 1 2 3 4 5 6 7 8; do echo "HEX5_HEX4=$(devmem 0x43C00030) HEX3_HEX0=$(devmem 0x43C00020)"; usleep 300000; done', timeout=20)
    typed(p, 'kill %1')


def hexdisp(p):
    typed(p, 'insmod hexdisp.ko')
    typed(p, 'ls -l /dev/hexdisp')
    for s in ('2025', '123456', '12-34'):
        typed(p, f'echo {s} > /dev/hexdisp; cat /dev/hexdisp; devmem 0x43C00030; devmem 0x43C00020')
    typed(p, 'rmmod hexdisp')


def rtc(p):
    typed(p, 'insmod rtc_clock.ko')
    typed(p, 'for i in 1 2 3 4; do cat /dev/rtc_clock; sleep 1; done', timeout=15)
    typed(p, 'echo 12:34:56 > /dev/rtc_clock; cat /dev/rtc_clock')
    typed(p, 'devmem 0x43C00030; devmem 0x43C00020')
    typed(p, 'echo stop > /dev/rtc_clock; cat /dev/rtc_clock; sleep 2; cat /dev/rtc_clock', timeout=10)
    typed(p, 'echo run > /dev/rtc_clock; sleep 1; cat /dev/rtc_clock', timeout=10)
    typed(p, 'grep rtc /proc/interrupts')


if __name__ == '__main__':
    p = console()
    globals()[sys.argv[1]](p)
    open(os.path.join(ROOT, 'shots', sys.argv[1] + '.done'), 'w').close()
    time.sleep(3600)
