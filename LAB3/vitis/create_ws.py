# vitis -s vitis/create_ws.py : Vitis workspace for Lab 3
#   platform sz_computer_platform (export/sz_computer.xsa, standalone on ps7_cortexa9_0)
#   applications simple_program, getting_started, a9_timer, interrupt_example
# The samples are kept as in the tutorial: they start at _start and set their own
# stacks and vector table; lscript.ld (ENTRY(_start)) places them in DDR from
# 0x00100000, so the BSP start-up code is not used.
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="sz_computer_platform",
    hw_design=os.path.join(root, "export", "sz_computer.xsa"),
    os="standalone", cpu="ps7_cortexa9_0", domain_name="standalone_ps7_cortexa9_0")
plat.build()
xpfm = os.path.join(ws, "sz_computer_platform", "export", "sz_computer_platform", "sz_computer_platform.xpfm")
for name in ["simple_program", "getting_started", "a9_timer", "interrupt_example"]:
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
