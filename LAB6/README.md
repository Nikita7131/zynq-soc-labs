# ЛР6 на Smart ZYNQ SP: обробка відеосигналу

**Звіт:** [Zvit_LR6.pdf](Zvit_LR6.pdf)

Методичка `Lab6_DE1-SoC.pdf` (DE1-SoC Computer: Video-In (ADV7180) → детектор контурів → VGA,
програма `video_in.c`; частина 2 — проєкт DE1_SoC_TV без процесора). На Smart ZYNQ SP відеовходу
немає, тому камерою є ПК: кадри 320×240 RGB565 надходять через роз'єм **USB slave** (плата —
CDC-ACM пристрій `/dev/ttyACM0`), а результат виводиться на вбудований **HDMI** 640×480@60
і зчитується назад через USB.

| DE1-SoC | тут |
|---|---|
| Video-In 0xFF203060 | `video_sys` @ 0x43C80060 (ті самі регістри) |
| Edge detection 0xFF203070 | 0x43C80070 + 0x43C80074 (поріг, підсилення — інд. завдання) |
| Pixel buffer 0xC8000000 | 0x43CC0000 (xpm BRAM 320×240×16) |
| VGA | HDMI (`dvi_tx`, MMCM 25/125 МГц) |
| ADV7180 | `pc/video_camera.py` → USB (`vitis/src/usb/video_link.c`) |
| Monitor Program | Vitis Unified IDE 2025.2 |

Протокол USB: `FRM0`+153600 байт — кадр на плату; `GET0` → `OUT0`+статус+153600 байт — буфер;
`KEY`+символ — кнопка з ПК (`k` = KEY0, `e` = SW0, `t` поріг, `g` підсилення).

## Збірка

```bash
scripts/build_hw.sh                     # Vivado: export/video_system.bit + .xsa
source /opt/Xilinx/2025.2/Vitis/settings64.sh
vitis -s vitis/create_ws.py             # платформа + video, video_filter
vitis -w vitis_ws                       # Build / Run
python3 pc/video_camera.py --source file --file test/board_video.mp4
```

- `video` — програма з методички (змінено тільки `address_map_arm.h`)
- `video_filter` — індивідуальне завдання: поріг SW1..3, підсилення SW4..5
- `tv/` — частина 2: генератор у PL → ч/б / негатив (butt1/butt2) → HDMI, без процесора
- `sim/` — testbench `video_sys` і Python-модель фільтра Собеля

Перевірено через USB: буфер = вхідний кадр (0 розбіжностей), Собель = модель (0 розбіжностей), ~49 кадрів/с.
Частина 2 перевірена на моніторі через HDMI (фото у звіті).
