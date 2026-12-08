# vitis -s vitis/create_ws.py : Vitis workspace for Lab 5
#   platform audio_system_platform (export/audio_system.xsa, standalone on ps7_cortexa9_0)
#   applications (each = its program + the audio port src/usb/*):
#     audio       - the program of the tutorial (record 10 s / play), 8 kHz
#     audio_line  - individual task 1: line input, 48 kHz
#     audio_live  - individual tasks 2, 3: audio passes at once, FIR low-pass filter, 48 kHz
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="audio_system_platform",
    hw_design=os.path.join(root, "export", "audio_system.xsa"),
    os="standalone", cpu="ps7_cortexa9_0", domain_name="standalone_ps7_cortexa9_0")
plat.build()
xpfm = os.path.join(ws, "audio_system_platform", "export", "audio_system_platform", "audio_system_platform.xpfm")
usb = os.path.join(root, "vitis", "src", "usb")
for name, rate in [("audio", None), ("audio_line", 48000), ("audio_live", 48000)]:
    src = os.path.join(root, "vitis", "src", name)
    app = client.create_app_component(name=name, platform=xpfm,
        domain="standalone_ps7_cortexa9_0", template="empty_application")
    app.import_files(from_loc=src, files=sorted(os.listdir(src)), dest_dir_in_cmp="src")
    app.import_files(from_loc=usb, files=sorted(os.listdir(usb)), dest_dir_in_cmp="src")
    if rate:
        cfg = os.path.join(ws, name, "src", "UserConfig.cmake")
        txt = open(cfg).read().replace('set(USER_COMPILE_DEFINITIONS\n""\n)',
                                       'set(USER_COMPILE_DEFINITIONS\n"SAMPLE_RATE=%d"\n)' % rate)
        open(cfg, "w").write(txt)
    try:
        app.build()
        print("APP OK:", name)
    except Exception as e:
        print("APP FAILED:", name, e)
print("VITIS WS DONE:", ws)
vitis.dispose()
