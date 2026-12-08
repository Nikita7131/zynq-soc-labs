# vitis -s vitis/create_ws.py : Vitis workspace for Lab 2
#   platform component_tutorial_platform (export/component_tutorial.xsa, standalone on microblaze_0)
#   application switches_display (self-study task 2)
import os, shutil, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)
client = vitis.create_client()
client.set_workspace(path=ws)
plat = client.create_platform_component(name="component_tutorial_platform",
    hw_design=os.path.join(root, "export", "component_tutorial.xsa"),
    os="standalone", cpu="microblaze_0", domain_name="standalone_microblaze_0")
plat.build()
xpfm = os.path.join(ws, "component_tutorial_platform", "export", "component_tutorial_platform", "component_tutorial_platform.xpfm")
for name, files in [("switches_display", ["main.c"])]:
    app = client.create_app_component(name=name, platform=xpfm,
        domain="standalone_microblaze_0", template="empty_application")
    app.import_files(from_loc=os.path.join(root, "vitis", "src", name), files=files, dest_dir_in_cmp="src")
    try:
        app.build()
        print("APP OK:", name)
    except Exception as e:
        print("APP FAILED:", name, e)
print("VITIS WS DONE:", ws)
vitis.dispose()
