# МКР: добуток двох 8-розрядних чисел на MicroBlaze (Smart ZYNQ SP)

**Звіт:** [Zvit_MKR.pdf](Zvit_MKR.pdf). Програма в Vitis: `vitis/create_ws.sh` → `vitis_ws/mkr_app`.

UART `$1,x,y;` (x, y = 0..255) → відповідь `$1=x*y;` (`$1=ERR;` для неправильної команди).
LED показують x і y по черзі (1 с), індикатор HW-069 — добуток десятково
(до 9999 нерухомо, 5 цифр біжать справа наліво).

| Компонент | Адреса |
|---|---|
| LMB BRAM 32 КБ | 0x00000000 |
| AXI UART Lite 115200 8N1 (M17 rxd / L17 txd → USB-UART плати) | 0x40600000 |
| AXI GPIO leds (8) | 0x40000000 |
| AXI GPIO hex (32, сегменти HEX3..0 → TM1637 B16/B17) | 0x40010000 |
| AXI Timer (вільний лічильник 50 МГц) | 0x41C00000 |

## Збірка і запуск

```bash
scripts/build_hw.sh                                   # export/mkr.bit
make -C sw                                            # sw/mkr/mkr.elf
source /opt/Xilinx/2025.2/Vitis/settings64.sh
xsdb scripts/run.tcl sw/mkr/mkr.elf                   # прошити FPGA + запустити програму
python3 scripts/uart_console.py                       # інтерактивно: $1,12,34;
python3 scripts/uart_console.py 12 34 255 255         # пакетно
xsdb scripts/watch.tcl 5                              # LED і індикатор через JTAG
```

Тест логіки на ПК: `cd sim && python3 -c ...` (див. `sim/test_mkr.c`, `sim/mkr_host.c` — mkr.c з регістрами-змінними).
