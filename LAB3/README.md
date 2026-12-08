# ЛР3 на Smart ZYNQ SP: ядро ARM Cortex-A9 і налагоджувач

**Звіт:** [Zvit_LR3.pdf](Zvit_LR3.pdf)

Методичка `Lab3_DE1-SoC.pdf` (HPS DE1-SoC, DE1-SoC Computer, Intel FPGA Monitor Program),
перенесена на Zynq-7020: те саме ядро Cortex-A9 MPCore, приватний таймер і GIC, інші лише адреси.

| DE1-SoC | тут |
|---|---|
| HPS: Cortex-A9, DDR3 1 ГБ | PS7: Cortex-A9 666,7 МГц, DDR3 512 МБ |
| DE1-SoC Computer, міст 0xFF200000 | `de1_io_axi` у PL на M_AXI_GP0, **0x43C00000** (ті самі зміщення) |
| LEDR / HEX3..0 / SW / KEY | 8 LED, індикатор HW-069 (TM1637), кнопки butt1..8, KEY0/KEY1 = K21/J20 |
| приватний таймер 0xFFFEC600, GIC 0xFFFEC100/0xFFFED000 | 0xF8F00600, GIC 0xF8F00100/0xF8F01000 |
| переривання KEY: ID 73 | IRQ_F2P[0]: ID 61 |
| Preloader | `ps7_init` + `ps7_post_config` |
| Monitor Program | Vitis Unified IDE 2025.2 |

## Програми у Vitis Unified IDE

Робоча папка `vitis_ws`: платформа `sz_computer_platform` (з `export/sz_computer.xsa`, standalone на
`ps7_cortexa9_0`) і застосунки `simple_program`, `getting_started`, `interrupt_example`, `a9_timer`.
Кожна програма — один файл `src/<назва>.s` (на початку карта пам'яті, далі код), старт з `_start`.
Власний `lscript.ld` кладе код у DDR з 0x00100000 (як пресет Basic у Monitor Program),
стартовий код BSP не використовується.

```bash
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py        # платформа + 4 застосунки, збірка
vitis -w vitis_ws                  # відкрити IDE: Build / Run / Debug
```

## Апаратура

```bash
scripts/build_hw.sh      # Vivado: export/sz_computer.bit + .xsa
```

## Файли

- `src/` — sz_computer.v (топ), de1_io_axi.v (паралельні порти з картою DE1-SoC Computer), tm1637.v
- `constraints/smart_zynq_sp_lab3.xdc` — піни
- `vitis/src/<програма>/` — `.s` і `lscript.ld` для створення робочої папки Vitis
- `sw/` — перша версія тих самих програм (окремі файли, Makefile, запуск через xsdb `scripts/*.tcl`)
