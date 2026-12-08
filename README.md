# Системи на кристалі на Zynq-7020 (Smart ZYNQ SP)

Лабораторні роботи курсу, написаного для плати Terasic DE1-SoC (Intel Cyclone V,
Quartus, Platform Designer, Nios II, HPS), виконані на платі **Smart ZYNQ SP**
(Xilinx Zynq-7000 XC7Z020-CLG484-2) у **Vivado 2025.2** і **Vitis Unified IDE 2025.2**.

| Папка | Робота | Звіт | Що всередині |
|---|---|---|---|
| [LAB1/zynq_lab1](LAB1/zynq_lab1) | ЛР1. Перші кроки: система з м'яким процесором | [Zvit_LR1.pdf](LAB1/zynq_lab1/Zvit_LR1.pdf) | MicroBlaze + BRAM + AXI GPIO, програми lights (asm), вогник (C), скалярний добуток (asm) |
| [LAB2](LAB2) | ЛР2. Створення власних компонентів системи | [Zvit_LR2.pdf](LAB2/Zvit_LR2.pdf) | власний IP reg32 (AXI4-Lite), MicroBlaze, індикатор TM1637; програма кнопки → індикатор (C) |
| [LAB3](LAB3) | ЛР3. Ядро ARM та налагоджувач: основи роботи | [Zvit_LR3.pdf](LAB3/Zvit_LR3.pdf) | PS7 Cortex-A9 + паралельні порти в PL, приклади simple_program, Getting Started, Interrupt Example (GIC), A9 Timer (asm) |
| [LAB4](LAB4) | ЛР4. Ядро ARM: налаштування ядра і власна система | [Zvit_LR4.pdf](LAB4/Zvit_LR4.pdf) | PS7 + мости GP0/GP1/S_GP0, Onchip SRAM, AXI GPIO, JTAG to AXI; програми asm і C (термінал через UART) |
| [LAB5](LAB5) | ЛР5. Обробка аудіосигналів | [Zvit_LR5.pdf](LAB5/Zvit_LR5.pdf) | плата як USB-звукова карта (UAC2) замість кодека WM8731; запис/відтворення, 48 кГц, FIR ФНЧ; програма спектра для ПК |
| [LAB6](LAB6) | ЛР6. Обробка відеосигналу | [Zvit_LR6.pdf](LAB6/Zvit_LR6.pdf) | ПК як «камера» по USB (CDC-ACM), апаратний фільтр Собеля, буфер кадру в BRAM, вихід HDMI; частина 2 — відеосистема без процесора (ч/б, негатив) |
| [LAB7](LAB7) | ЛР7. Завантаження Linux і перший модуль ядра | [Zvit_LR7.pdf](LAB7/Zvit_LR7.pdf) | Linux 6.12 (U-Boot + Buildroot) з microSD, SSH/SFTP через USB slave (USB Ethernet), helloworld, increment_leds, модуль переривань від кнопок, біжучий вогник і лічильник натискань на HEX; Ubuntu (Xillinux) з робочим столом і Doom |
| [LAB8](LAB8) | ЛР8. Таймер та простий символьний пристрій | [Zvit_LR8.pdf](LAB8/Zvit_LR8.pdf) | FPGA Timer0 у PL (LW + 0x2000, IRQ GIC 62), модуль переривань таймера, /dev/chardev; рухомий напис «Intel SoC FPGA», годинник ММ:SS:DD від таймера (/dev/rtc_clock), /dev/hexdisp |
| [MKR](MKR) | МКР. Добуток двох 8-розрядних чисел на MicroBlaze | [Zvit_MKR.pdf](MKR/Zvit_MKR.pdf) | UART `$1,x,y;` → `$1=x*y;`, LED показують x і y, індикатор TM1637 — добуток |

Апаратура плати, що використовується в роботах: 8 світлодіодів (H19, E18, F17, C17, G19,
E20, D22, B22), 8 кнопок (H20, F18, G17, C18, F19, E19, C22, B21), генератор 50 МГц (M19),
4-розрядний індикатор HW-069 / TM1637 (CLK B16, DIO B17, живлення 3,3 В).

Виконав: студент групи РЕ-61мн Мартиненко Нікіта.
