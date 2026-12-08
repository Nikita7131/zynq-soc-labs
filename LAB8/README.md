# ЛР8 на Smart ZYNQ SP: таймер і простий символьний пристрій

**Звіт:** [Zvit_LR8.pdf](Zvit_LR8.pdf)

Методичка `Lab8_DE1-SoC.pdf`: FPGA Timer0 (0xFF202000, 100 МГц, IRQ 72), драйвер символьного
пристрою `/dev/chardev`; завдання — рухомий напис «Intel SoC FPGA» на HEX, годинник ММ:SS:DD
від апаратного таймера, символьний пристрій для HEX.

Основа — ЛР7 (Linux 6.12 + Buildroot, той самий rootfs: `build/buildroot -> ../LAB7/build/buildroot`).

| DE1-SoC | тут |
|---|---|
| FPGA Timer0 0xFF202000 | інтервальний таймер у `src/de1_io_axi.v` @ 0x43C02000 (LW + 0x2000), регістри status/control/period/snap |
| IRQ 72 | IRQ_F2P[1] = GIC 62 (`irq_concat`), друге переривання вузла `kpi,de1-io` у DT (`dts/system-user.dtsi`) |
| HEX5..0 | HDMI-панель DE1 (6 знаків) + TM1637 (HEX3..0) |

## Програми (`apps/`, `make -C apps`)

- `chardev/` — приклад з методички (`/dev/chardev`), `chardev_user/` — програма користувача
- `timer_irq/` — переривання таймера раз на секунду, секунди на LEDR
- `task1_scroll/scroll` — завдання 1: рухомий напис
- `task2_rtc/rtc_clock.ko` — завдання 2: годинник ММ:SS:DD (тік 10 мс), `/dev/rtc_clock` (cat / `echo 12:34:56` / stop / run)
- `task3_hexdev/hexdisp.ko` — завдання 3: `echo 2025 > /dev/hexdisp`

`sim/tb_timer.v` — симуляція таймера (TIMER TEST PASSED).

## Запуск

```bash
scripts/build_hw.sh && scripts/build_sw.sh && make -C apps
scripts/jtag_boot.sh        # Linux через JTAG (SD не чіпається); UART чекає до 400 с
scripts/uart_push.py /root/lab8 apps/out/*   # або scp через USB slave (192.168.0.123)
```

Перевірено на платі: усі модулі й програми (скриншоти `shots/`, фото `report_img/`).
