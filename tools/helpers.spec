# Packs the three helper programs into one folder: pyinstaller tools/helpers.spec -> dist/camera_sling
import os, cv2
SRC = os.path.join(SPECPATH, "..", "camera_sling")
FACE = os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_default.xml")
parts = []
for name in ("sling_camera", "hand_camera", "rgb_light"):
    a = Analysis([os.path.join(SRC, name + ".py")], excludes=["tkinter"],
                 datas=[(FACE, "cv2/data")] if name == "hand_camera" else [])
    a.binaries = [b for b in a.binaries if "ffmpeg" not in b[0].lower()]    # only for video files, not needed
    exe = EXE(PYZ(a.pure), a.scripts, exclude_binaries=True, name=name, console=False,
              icon=os.path.join(SPECPATH, "..", "icon.ico"))
    parts += [exe, a.binaries, a.datas]
COLLECT(*parts, name="camera_sling")
