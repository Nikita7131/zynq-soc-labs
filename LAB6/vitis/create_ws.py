# vitis -s vitis/create_ws.py : Vitis workspace for Lab 6
#   platform video_system_platform (export/video_system.xsa, standalone on ps7_cortexa9_0)
#   applications (each = its program + the USB "camera" link src/usb/*):
#     video         - the program of the tutorial (video_in.c): picture / video, edge detection
#     video_filter  - individual task of part 1: settings of the edge detection filter
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="video_system_platform",
    hw_design=os.path.join(root, "export", "video_system.xsa"),
    os="standalone", cpu="ps7_cortexa9_0", domain_name="standalone_ps7_cortexa9_0")
plat.build()
xpfm = os.path.join(ws, "video_system_platform", "export", "video_system_platform", "video_system_platform.xpfm")
usb = os.path.join(root, "vitis", "src", "usb")
for name in ["video", "video_filter"]:
    src = os.path.join(root, "vitis", "src", name)
    app = client.create_app_component(name=name, platform=xpfm,
        domain="standalone_ps7_cortexa9_0", template="empty_application")
    app.import_files(from_loc=src, files=sorted(os.listdir(src)), dest_dir_in_cmp="src")
    app.import_files(from_loc=usb, files=sorted(os.listdir(usb)), dest_dir_in_cmp="src")
    try:
        app.build()
        print("APP OK:", name)
    except Exception as e:
        print("APP FAILED:", name, e)
print("VITIS WS DONE:", ws)
vitis.dispose()
