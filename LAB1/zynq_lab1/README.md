# ЛР1 на Smart ZYNQ SP: MicroBlaze замість Nios II

**Звіт:** [Zvit_LR1.pdf](Zvit_LR1.pdf)

Лабораторна `Lab1_DE1-SoC.pdf` (Platform Designer + Nios II на DE1-SoC), перенесена на
Zynq-7020: Vivado IP Integrator + MicroBlaze, 8 кнопок замість перемикачів, 8 LED.

| DE1-SoC | тут |
|---|---|
| Nios II/e, on-chip 4 КБ | MicroBlaze v11 (HW mul), LMB BRAM 8 КБ @ 0x0 |
| PIO switches / LEDs | AXI GPIO `switches` @ 0x40010000, `leds` @ 0x40000000 |
| JTAG UART + debug | MDM @ 0x41400000 |
| KEY0 reset | кнопка K21 |
| Monitor Program | `xsdb` + `scripts/*.tcl` |

## Збірка

```bash
scripts/build_hw.sh          # Vivado: проект vivado/, export/lights.bit + .xsa, звіти
make -C sw                   # mb-gcc: sw/*/*.elf + лістинги .lst
```

## Програми у Vitis Unified IDE

Робоча папка `vitis_ws`: платформа `lights_platform` (з `export/lights.xsa`, standalone на
`microblaze_0`) і застосунки `lights` (asm), `running_light` (C, оптимізація `-O1`), `dotprod` (asm).
Платформа й збірки не зберігаються в репозиторії, їх створює скрипт:

```bash
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py        # платформа + 3 застосунки, збірка
vitis -w vitis_ws                  # відкрити IDE: Build / Run / Debug
```

Асемблерні програми у Vitis починаються з `main` (стек готує BSP) і мають власну
порожню `exit`, інакше бібліотечна тягне stdio і програма не вміщається в 8 КБ.

## Запуск (плата по USB-JTAG)

```bash
xsdb scripts/run.tcl sw/lights/lights.elf                    # прошити FPGA + запустити
xsdb scripts/run.tcl sw/running_light/running_light.elf -nofpga
xsdb scripts/run.tcl sw/dotprod/dotprod.elf -check -nofpga   # друкує DOT_PRODUCT = 500
xsdb scripts/step.tcl sw/dotprod/dotprod.elf 22 r5 r6 r7 r8 r9 r10 r11   # покроково
xsdb scripts/watch_buttons.tcl 30                            # стежити за GPIO
```

`source /opt/Xilinx/2025.2/Vitis/settings64.sh` перед xsdb.

## Файли

- `scripts/create_project.tcl` — блок-дизайн `mb_system`, адреси, бітстрім
- `src/lights.v` — топ (як lights.v з методички); `SW_ACTIVE_LOW=1` (кнопки активні нулем — перевірено), `LED_ACTIVE_LOW=0`
- `constraints/smart_zynq_sp_lab1.xdc` — піни (аналог DE1_SoC.qsf)
- `sw/lights/lights.S` — крок 21; `sw/running_light/main.c` — завдання 1; `sw/dotprod/dotprod.S` — завдання 2
- `sw/common/crt0.S`, `lmb.ld` — старт C-програм і розміщення в BRAM

`ERROR::14 ... END_ADDRESS_MAP` у логу Vivado — від генератора BMM, на JTAG-завантаження не впливає.
