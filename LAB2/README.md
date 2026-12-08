# ЛР2 на Smart ZYNQ SP: власний компонент reg32 (AXI4-Lite) + індикатор TM1637

**Звіт:** [Zvit_LR2.pdf](Zvit_LR2.pdf)

Методичка `Lab2_DE1-SoC.pdf` (Platform Designer,
Component Editor, Avalon-MM, HEX0..HEX5 на DE1-SoC), перенесена на Zynq-7020 + MicroBlaze.

| DE1-SoC | тут |
|---|---|
| Component Editor | IP Packager, `scripts/package_ip.tcl` → `ip_repo/reg32_component` |
| reg32_avalon_interface (Avalon-MM) | `ip_src/reg32_axi_interface.v` (AXI4-Lite, WSTRB = byteenable) |
| Nios II + On-Chip Memory | MicroBlaze + LMB BRAM 8 КБ + MDM (як у ЛР1) |
| reg32 @ 0x0 | reg32 @ **0x44A00000** (0x0 — пам'ять LMB) |
| HEX0..HEX5 | модуль HW-069 (TM1637, 4 розряди): CLK = B16, DIO = B17, **живлення 3,3 В** |
| SW | 8 кнопок, AXI GPIO `switches` @ 0x40000000 |
| Monitor Program / Memory tab | `xsdb scripts/mem.tcl` |

## Збірка

```bash
scripts/build_hw.sh      # пакує IP, будує export/component_tutorial_{3,4}digits.bit + .xsa
make -C sw               # програма завдання 2
cd sim && xvlog -d DIGITS=4 ../src/*.v tb_top.v && xelab -timescale 1ns/1ps tb_top -s tb && xsim tb -R
```

## Програма у Vitis Unified IDE

Робоча папка `vitis_ws`: платформа `component_tutorial_platform` (з `export/component_tutorial.xsa`,
4-розрядний бітстрім, standalone на `microblaze_0`) і застосунок `switches_display` (C, 5,3 КБ з 8 КБ).
Платформа й збірки не зберігаються в репозиторії, їх створює скрипт:

```bash
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py        # платформа + застосунок, збірка
vitis -w vitis_ws                  # відкрити IDE: Build / Run / Debug
```

## Запуск (`source /opt/Xilinx/2025.2/Vitis/settings64.sh`)

```bash
xsdb scripts/fpga.tcl 3                          # як у методичці: HEX0..HEX2
xsdb scripts/mem.tcl 0x44A00000 0x1234579d       # крок 25 -> " 79d"
xsdb scripts/mem.tcl 0x44A00001 0xAB b           # побайтовий запис (WSTRB)
xsdb scripts/fpga.tcl 4                          # завдання 1: 4 розряди -> "579d"
xsdb scripts/run.tcl sw/switches_display/switches_display.elf   # завдання 2
xsdb scripts/watch_buttons.tcl 60
```

Завдання 2: праві 3 розряди — значення кнопок у десятковому (BCD), лівий — кількість натиснутих.

## Файли

- `ip_src/` — reg32.v (з методички), reg32_axi_interface.v
- `src/` — component_tutorial.v (топ, параметр DIGITS), hex7seg.v (з методички), tm1637.v (драйвер)
- `sim/tb_top.v` — топ із заглушкою системи, декодер шини TM1637
- `scripts/` — package_ip.tcl, create_project.tcl, build_hw.sh, fpga/mem/run/step/watch_buttons.tcl,
  gui_shots.tcl (+ xraise.py, xwd2png.py) — знімки Vivado для звіту
