# ЛР5 на Smart ZYNQ SP: обробка аудіосигналів

**Звіт:** [Zvit_LR5.pdf](Zvit_LR5.pdf)

Методичка `Lab5_DE1-SoC.pdf` (DE1-SoC Computer, аудіокодек WM8731, AV_Config + Audio_Subsystem,
програма `audio.c`: запис 10 с по KEY0 і відтворення по KEY1). На Smart ZYNQ SP аудіокодека немає,
тому кодеком є ПК: плата підключається роз'ємом **USB slave** і працює як USB-звукова карта
(USB Audio Class 2, гарнітура, 16 біт стерео). Що ПК відтворює на карту — вхід системи,
що ПК з неї записує — вихід.

| DE1-SoC | тут |
|---|---|
| HPS Cortex-A9 | PS7 Cortex-A9 666,7 МГц, USB0 (MIO 28..39, ULPI USB3320), UART0 (EMIO) |
| LEDR / KEY | `de1_io_axi` з ЛР3 @ 0x43C00000, KEY0/KEY1 = K21/J20 |
| AV_Config + Audio_Subsystem + WM8731 | `vitis/src/usb/audio_port.c`: USB Audio + FIFO і регістри Audio core |
| Monitor Program | Vitis Unified IDE 2025.2 |

## Програми (Vitis)

- `audio` — програма з методички, 8 кГц
- `audio_line` — індивідуальне завдання 1: лінійний вхід, 48 кГц
- `audio_live` — завдання 2 і 3: звук проходить наживо, FIR ФНЧ 1 кГц (63 коефіцієнти)

Кнопки плати можна натискати і з ПК (UART 115200: `0` = KEY0, `1` = KEY1, `f` = фільтр),
програми надсилають назад свій стан (REC / PLAY / IDLE / LIVE / LIVE FILTER).

```bash
scripts/build_hw.sh                                   # Vivado: export/audio_system.bit + .xsa
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py                           # платформа + 3 застосунки
vitis -w vitis_ws                                     # Build / Run
```

## Програма для ПК

`pc/audio_spectrum.py` (Python, Qt + pyqtgraph, звук через aplay/arecord): подає на плату тон,
два тони, шум, свіп, WAV або мікрофон, записує вихід плати і показує спектри входу й виходу,
АЧХ обробки, осцилограми; кнопки KEY0/KEY1/SW0 і стан плати.

```bash
python3 pc/audio_spectrum.py                          # далі «Старт»
python3 pc/audio_spectrum.py --demo record --shots report_img/demo_record
```
