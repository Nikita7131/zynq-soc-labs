# vitis -s vitis/create_ws.py : Vitis workspace for Lab 1
#   platform lights_platform (export/lights.xsa, standalone on microblaze_0)
#   applications lights, running_light, dotprod
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="lights_platform",
    hw_design=os.path.join(root, "export", "lights.xsa"),
    os="standalone", cpu="microblaze_0", domain_name="standalone_microblaze_0")
plat.build()
xpfm = os.path.join(ws, "lights_platform", "export", "lights_platform", "lights_platform.xpfm")
for name, files in [("lights", ["lights.S"]), ("running_light", ["main.c"]), ("dotprod", ["dotprod.S"])]:
    app = client.create_app_component(name=name, platform=xpfm,
        domain="standalone_microblaze_0", template="empty_application")
    app.import_files(from_loc=os.path.join(root, "vitis", "src", name), files=files, dest_dir_in_cmp="src")
    if name == "running_light":
        # the delay loop of the running light is tuned for -O1 (Settings -> Optimization)
        cfg = os.path.join(ws, name, "src", "UserConfig.cmake")
        txt = open(cfg).read().replace("set(USER_COMPILE_OPTIMIZATION_LEVEL -O0)",
                                       "set(USER_COMPILE_OPTIMIZATION_LEVEL -O1)")
        open(cfg, "w").write(txt)
    try:
        app.build()
        print("APP OK:", name)
    except Exception as e:
        print("APP FAILED:", name, e)
print("VITIS WS DONE:", ws)
vitis.dispose()
