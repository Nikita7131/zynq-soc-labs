# vitis -s vitis/create_ws.py : Vitis workspace for the MKR program
#   platform mkr_platform  (export/mkr.xsa, standalone on microblaze_0)
#   application mkr_app    (empty application + src/mkr.c)
import os, shutil, vitis

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ws = os.path.join(root, "vitis_ws")
if os.path.isdir(ws):
    shutil.rmtree(ws)
os.makedirs(ws)

client = vitis.create_client()
client.set_workspace(path=ws)

plat = client.create_platform_component(
    name="mkr_platform",
    hw_design=os.path.join(root, "export", "mkr.xsa"),
    os="standalone", cpu="microblaze_0",
    domain_name="standalone_microblaze_0")
plat.build()

xpfm = os.path.join(ws, "mkr_platform", "export", "mkr_platform", "mkr_platform.xpfm")
app = client.create_app_component(
    name="mkr_app", platform=xpfm,
    domain="standalone_microblaze_0", template="empty_application")
app.import_files(from_loc=os.path.join(root, "sw", "mkr"), files=["mkr.c"], dest_dir_in_cmp="src")
app.build()
print("VITIS WS OK:", ws)
vitis.dispose()
