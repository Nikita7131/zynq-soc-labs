# ЛР7 на Smart ZYNQ SP: завантаження Linux і перший модуль ядра

**Звіт:** [Zvit_LR7.pdf](Zvit_LR7.pdf)

Методичка `Lab7_DE2-SoC.pdf`: готовий образ DE1-SoC-UP-Linux на microSD, PuTTY (UART 115200),
Ethernet 192.168.0.123, VNC, FileZilla; `helloworld`, `increment_leds`, модуль
`pushbutton_irq_handler`; самостійна робота — біжучий вогник (`nanosleep`) і модуль ядра,
що рахує натискання і показує їх на HEX.

| DE1-SoC | тут |
|---|---|
| DE1-SoC-UP-Linux | FSBL + U-Boot 2025.01 + Linux 6.12 (xilinx-v2025.2) + Buildroot 2025.08 |
| Lightweight bridge 0xFF200000 | `de1_io_axi` на AXI GP0 @ 0x43C00000 (ті самі зміщення), IRQ_F2P[0] = GIC 61 |
| LEDR9..0 / HEX / KEY / SW | 8 LED розширення + 2 LED плати / TM1637 (HEX3..0) + HDMI-панель / K21, J20 / butt1..8 |
| Ethernet + FileZilla | розʼєм USB slave = USB Ethernet gadget: плата 192.168.0.123, DHCP для ПК (dnsmasq), SSH/SFTP, root/password |
| gcc на платі | крос-компілятор Buildroot на ПК (`apps/Makefile`) |

## Збірка

```bash
scripts/build_hw.sh          # Vivado: export/system.bit + system.xsa
scripts/build_sw.sh          # FSBL, DT, U-Boot, zImage, BOOT.BIN (images/), rootfs (build/buildroot)
make -C apps                 # програми і модулі -> apps/out
```

`sw/` — посилання на дерева u-boot-xlnx / linux-xlnx / buildroot / device-tree-xlnx
(`../KPILABS/Linux/sw`).

## Запуск

- SD-карта: `sudo scripts/make_sdcard.sh /dev/sdX` (стирає карту), перемикач — SD boot.
- Без карти: `scripts/jtag_boot.sh` — бітстрім, U-Boot, ядро, DTB та initramfs через JTAG
  (налагодження без перезапису карти).

```bash
scp apps/out/* root@192.168.0.123:/root/lab7/
ssh root@192.168.0.123
```

`scripts/term_demo.py` + `scripts/shot.sh` — сесії в терміналі для скриншотів звіту.
Перевірено на платі: helloworld, increment_leds (0x001..0x003), pushbutton_irq_handler
(5 натискань → 5 переривань, LEDR 0x200 → 0x205), running_led, key_counter (27 → HEX «27»).
Натискання на скриншотах — програмні, через регістр KEY_VIRT (+0x60) того ж блоку.
Справжні кнопки, HDMI-панель і TM1637 перевірено на фото (рис. 8-9); завантаження з microSD перевірено (рис. 3а).

## Додатково: Xillinux і Doom

Для пунктів 16–18 (графічний робочий стіл) на microSD записано Xillinux 2.0 (Ubuntu 16.04,
`~/FPGA/xillinux`): LXDE на HDMI, USB-клавіатура і миша. На ньому запущено Doom
(prboom-plus + Freedoom, пакети Ubuntu armhf). Мережі на платі немає, тому файли передано
через UART: `doom/uart_fast.py` (230400 бод, порції 256 Б з паузою 4 мс, частини по 32 КБ з md5).
