# vitis -s vitis/build_app.py : build the mkr_app component of the Vitis workspace
import os, vitis
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
client = vitis.create_client()
client.set_workspace(path=os.path.join(root, "vitis_ws"))
app = client.get_component(name="mkr_app")
app.build()
print("BUILD APP OK")
vitis.dispose()
