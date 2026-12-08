#!/usr/bin/env python3
"""Real terminal sessions with the board for the report screenshots: run inside a terminal
window (konsole); pexpect types the commands, all output on screen is the board's own.
  term_demo.py uart|ssh|sftp|irq|tasks"""
import os, sys, time, subprocess, pexpect

BOARD = 'root@192.168.0.123'
PASS = 'password'                     # root password of the Lab 7 image (rootfs defconfig)
SSH = 'ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROMPT = '# '
# N presses of a KEY through the KEY_VIRT register (+0x60): same path as the button
# (KEY data -> edgecapture -> interrupt), used when nobody presses the real buttons
PRESS = 'for i in $(seq %d); do devmem 0x43C00060 32 %d; usleep 20000; devmem 0x43C00060 32 0; usleep 20000; done'


def typed(p, cmd, expect=PROMPT, timeout=30, pause=0.6):
    for ch in cmd:                    # type like a person, so the screen shows the command
        p.send(ch)
        time.sleep(0.03)
    p.send('\r')
    p.expect(expect, timeout=timeout)
    time.sleep(pause)


def login_ssh(cmd=SSH):
    p = pexpect.spawn(f'{cmd} {BOARD}', encoding='utf-8', dimensions=(34, 110))
    p.logfile_read = sys.stdout
    p.expect('assword:')
    p.sendline(PASS)
    p.expect(PROMPT)
    return p


def uart():
    """picocom on the UART, boot over JTAG, U-Boot -> Linux -> login (PuTTY of the manual)"""
    p = pexpect.spawn('picocom -b 115200 /dev/ttyUSB1', encoding='utf-8', dimensions=(34, 110),
                      codec_errors='replace')
    p.logfile_read = sys.stdout
    p.expect('Terminal ready')
    rd = os.path.join(ROOT, 'build/buildroot/images/rootfs.cpio.gz')
    size = '%x' % os.path.getsize(rd)
    subprocess.Popen(['bash', '-c', f'source /opt/Xilinx/2025.2/Vitis/settings64.sh >/dev/null; '
                      f'xsdb {ROOT}/scripts/jtag_boot.tcl > {ROOT}/shots/xsdb_uart.log 2>&1'])
    p.expect("type 'stop'", timeout=180)
    p.send('stop\r')
    p.expect('Zynq> ')
    p.send('setenv bootargs console=ttyPS0,115200 earlycon '
           'g_ether.dev_addr=02:de:10:00:00:01 g_ether.host_addr=02:de:10:00:00:02\r')
    p.expect('Zynq> ')
    p.send(f'bootz 0x03000000 0x06000000:{size} 0x02A00000\r')
    p.expect('login: ', timeout=120)
    time.sleep(1)
    p.send('root\r'); p.expect('assword: '); p.send(PASS + '\r'); p.expect(PROMPT)
    typed(p, 'uname -a')
    typed(p, 'ifconfig usb0')


def sdboot():
    """reset the board (boot straps = SD): BOOT.BIN -> U-Boot -> boot.scr -> Linux from the card"""
    p = pexpect.spawn('picocom -b 115200 /dev/ttyUSB1', encoding='utf-8', dimensions=(34, 110),
                      codec_errors='replace')
    p.logfile_read = sys.stdout
    p.expect('Terminal ready')
    tcl = os.path.join(ROOT, 'shots', 'reset.tcl')
    open(tcl, 'w').write('connect\ntargets -set -nocase -filter {name =~ "APU*"}\nrst -system\n')
    subprocess.Popen(['bash', '-c', f'source /opt/Xilinx/2025.2/Vitis/settings64.sh >/dev/null; '
                      f'xsdb {tcl} > /dev/null 2>&1'])
    p.expect('login: ', timeout=180)
    time.sleep(1)
    p.send('root\r'); p.expect('assword: '); p.send(PASS + '\r'); p.expect(PROMPT)
    p.send('clear\r'); p.expect(PROMPT)
    typed(p, 'cat /proc/cmdline')
    typed(p, 'mount | grep -E "mmcblk|/dev/root"')
    typed(p, 'df -h /')
    typed(p, 'ls /boot 2>/dev/null; dmesg | grep -i -E "mmcblk0|EXT4-fs" | head -4')
    typed(p, 'uname -a')


def ssh():
    p = login_ssh()
    typed(p, 'cd /root/lab7')
    typed(p, 'ls -l')
    typed(p, './helloworld')
    for _ in range(3):
        typed(p, './increment_leds')


def sftp():
    p = pexpect.spawn(f'sftp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null '
                      f'-o LogLevel=ERROR {BOARD}', encoding='utf-8', dimensions=(34, 110),
                      cwd=os.path.join(ROOT, 'apps/out'))
    p.logfile_read = sys.stdout
    p.expect('assword:'); p.sendline(PASS); p.expect('sftp> ')
    for c in ['mkdir /root/lab7', 'cd /root/lab7', 'lcd .', 'put helloworld', 'put increment_leds',
              'put running_led', 'put pushbutton_irq_handler.ko', 'put key_counter.ko', 'ls -l']:
        typed(p, c, expect='sftp> ', pause=0.3)


def irq():
    p = login_ssh()
    typed(p, 'cd /root/lab7')
    typed(p, 'insmod pushbutton_irq_handler.ko')
    typed(p, 'dmesg | tail -1')
    typed(p, 'devmem 0x43C00000')
    typed(p, PRESS % (5, 1))
    typed(p, 'devmem 0x43C00000')
    typed(p, 'grep pushbutton /proc/interrupts')
    typed(p, 'rmmod pushbutton_irq_handler')
    typed(p, 'dmesg | tail -1')


def tasks():
    p = login_ssh()
    typed(p, 'cd /root/lab7')
    p.send('./running_led 100\r'); time.sleep(6); p.sendcontrol('c'); p.expect(PROMPT)
    typed(p, 'insmod key_counter.ko')
    typed(p, PRESS % (27, 2))
    typed(p, 'cat /sys/module/key_counter/parameters/count')
    typed(p, 'devmem 0x43C00020')


if __name__ == '__main__':
    {'sdboot': sdboot, 'uart': uart, 'ssh': ssh, 'sftp': sftp, 'irq': irq, 'tasks': tasks}[sys.argv[1]]()
    open(os.path.join(ROOT, 'shots', sys.argv[1] + '.done'), 'w').close()
    time.sleep(3600)
