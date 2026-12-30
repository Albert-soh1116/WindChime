# Packs the three helper programs into one folder: pyinstaller tools/helpers.spec -> dist/camera_sling
# hand_camera needs MediaPipe and its model file hand_landmarker.task
import os
from PyInstaller.utils.hooks import collect_all
SRC = os.path.join(SPECPATH, "..", "camera_sling")
MP_DATA, MP_BIN, MP_HIDDEN = collect_all("mediapipe")
MP_DATA.append((os.path.join(SRC, "hand_landmarker.task"), "."))
parts = []
for name in ("sling_camera", "hand_camera", "rgb_light"):
    a = Analysis([os.path.join(SRC, name + ".py")], excludes=["tkinter"],
                 datas=MP_DATA if name == "hand_camera" else [], binaries=MP_BIN if name == "hand_camera" else [],
                 hiddenimports=MP_HIDDEN if name == "hand_camera" else [])
    a.binaries = [b for b in a.binaries if "ffmpeg" not in b[0].lower()]    # only for video files, not needed
    exe = EXE(PYZ(a.pure), a.scripts, exclude_binaries=True, name=name, console=False,
              icon=os.path.join(SPECPATH, "..", "icon.ico"))
    parts += [exe, a.binaries, a.datas]
COLLECT(*parts, name="camera_sling")
