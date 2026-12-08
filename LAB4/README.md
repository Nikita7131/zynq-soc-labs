# ЛР4 на Smart ZYNQ SP: налаштування ядра ARM і власна система Computer_System

**Звіт:** [Zvit_LR4.pdf](Zvit_LR4.pdf)

Методичка `Lab4_DE1-SoC.pdf` (HPS Cyclone V у Qsys, мости LWH2F / H2F / F2H, програма на C з semihosting),
перенесена на Zynq-7020: блок ZYNQ7 Processing System `ARM_A9_HPS` і компоненти в PL у Vivado IP Integrator.

| DE1-SoC | тут |
|---|---|
| HPS: FPGA Interfaces / Peripheral Pins / Clocks / SDRAM | PS7: PS-PL / MIO / Clock / DDR Configuration |
| Lightweight HPS-to-FPGA (LWH2F) | M_AXI_GP0: LEDs 0x41200000, HEX3_HEX0 0x41210000, Slider_Switches 0x41220000, SysID 0x41230000 |
| HPS-to-FPGA (H2F) | M_AXI_GP1: Onchip_SRAM 256 КБ @ 0x80000000 |
| FPGA-to-HPS (F2H) | S_AXI_GP0 ← JTAG to AXI Master |
| System and SDRAM Clocks | Clocking Wizard `System_PLL`, 50 → 100 МГц |
| System ID | AXI GPIO-константи: 0x4C414234 («LAB4») + час збірки |
| Terminal device = Semihosting | PS UART0 (EMIO → USB-UART, M17/L17), 115200 8N1 |
| Monitor Program | Vitis Unified IDE 2025.2 |

## Програми у Vitis Unified IDE

Робоча папка `vitis_ws`: платформа `comp_arm_platform` (з `export/comp_arm.xsa`, standalone на
`ps7_cortexa9_0`, stdin/stdout = PS UART0) і застосунки:

- `simple_program` — асемблер: кнопки → LED, десяткове значення на HEX2..HEX0 (власний `lscript.ld`, старт з `_start`);
- `uart_example` — програма з методички, термінал ПК через UART замість semihosting;
- `uart_leds` — індивідуальне завдання: вік на LEDR[7:0] і HEX1..HEX0.

Налагоджувач Vitis не підтримує semihosting для Cortex-A9, тому `printf`/`scanf` працюють через UART.
Час від старту рахує глобальний таймер A9 (333,33 МГц), бо годинника реального часу на платі немає.

```bash
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py        # платформа + 3 застосунки, збірка
vitis -w vitis_ws                  # відкрити IDE: Build / Run / Debug, Serial Monitor
```

## Апаратура

```bash
scripts/build_hw.sh      # Vivado: export/comp_arm.bit + .xsa
```

## Файли

- `src/comp_arm.v` — топ (екземпляр Computer_System, драйвер TM1637, UART), `src/tm1637.v`
- `constraints/smart_zynq_sp_lab4.xdc` — піни
- `vitis/src/<програма>/` — джерела для створення робочої папки Vitis
- `sw/` — перша версія з semihosting (newlib rdimon, власний semihosting-сервер `scripts/semihost.tcl` для xsdb)
