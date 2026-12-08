# vitis -s vitis/create_ws.py : Vitis workspace for Lab 4
#   platform comp_arm_platform (export/comp_arm.xsa, standalone on ps7_cortexa9_0)
#   simple_program (asm): starts at _start, own lscript.ld places it in DDR
#     from 0x00100000, the BSP start-up code is not used (as in Lab 3)
#   uart_example, uart_leds (C): the BSP start-up code; stdin/stdout = PS UART0
#     (the terminal of the host computer instead of semihosting)
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="comp_arm_platform",
    hw_design=os.path.join(root, "export", "comp_arm.xsa"),
    os="standalone", cpu="ps7_cortexa9_0", domain_name="standalone_ps7_cortexa9_0")
plat.build()
xpfm = os.path.join(ws, "comp_arm_platform", "export", "comp_arm_platform", "comp_arm_platform.xpfm")
for name in ["simple_program", "uart_example", "uart_leds"]:
    src = os.path.join(root, "vitis", "src", name)
    app = client.create_app_component(name=name, platform=xpfm,
        domain="standalone_ps7_cortexa9_0", template="empty_application")
    app.import_files(from_loc=src, files=sorted(os.listdir(src)), dest_dir_in_cmp="src")
    try:
        app.build()
        print("APP OK:", name)
    except Exception as e:
        print("APP FAILED:", name, e)
print("VITIS WS DONE:", ws)
vitis.dispose()
