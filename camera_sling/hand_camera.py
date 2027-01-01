"""Hand tracker -> game. The webcam watches your hand, no slingshot needed.

  pinch thumb and index finger (or make a fist) = hold the pouch
  move the hand away from where you started      = pull (further = stronger)
  open the fingers                               = shoot

The game starts this by itself when 游戏设置 -> 操作方式 is 手势, with --game.
The hand is found by Google MediaPipe (21 points on the hand, model file hand_landmarker.task in this folder).
OpenCV only opens the camera and draws the small picture.
Nothing is recorded or leaves this computer: pull / fire go to 127.0.0.1:4765 (the same words as the real
slingshot), a small live picture goes to 127.0.0.1:4769 only while the settings page is open.
Run it alone (python hand_camera.py) to see the picture in its own window.
"""
import json, math, os, socket, sys, time
import cv2
import numpy as np

FROZEN = getattr(sys, "frozen", False)          # packed as hand_camera.exe for the exported game
HERE = os.path.dirname(os.path.abspath(sys.executable if FROZEN else __file__))
MODEL = os.path.join(getattr(sys, "_MEIPASS", HERE), "hand_landmarker.task")      # packed: in the folder _internal
PORT = 4765          # pull / fire / idle / hi -> game
CMD_PORT = 4768      # alive / quit / next (camera) / sens (灵敏度, left or right) <- game
VIEW_PORT = 4769     # small picture and state -> settings page
for _a in sys.argv:  # tests: --ports=4865 moves all three by +100
    if _a.startswith("--ports="):
        _d = int(_a.split("=")[1]) - PORT
        PORT, CMD_PORT, VIEW_PORT = PORT + _d, CMD_PORT + _d, VIEW_PORT + _d
PHOTO = next((a[8:] for a in sys.argv if a.startswith("--photo=")), "")      # tests: a photo instead of the camera
WIDTH, HEIGHT = 640, 480

GRAB = 0.42          # thumb tip to index tip, in hand sizes: closer = holding
LET_GO = 0.62        # further = open again
FIST = 0.6           # finger tips to the middle of the palm, in hand sizes: closer = a fist
FIST_OPEN = 0.8      # further = the fist opened
# 灵敏度 (sensitivity): how far the hand moves, in hand sizes, for 70 % (enough to shoot) and for 100 %.
# "high": a small pull is already 70 %; the rest of the way is slower, so the strength can still be chosen.
SENS = {"high": (0.55, 1.5), "mid": (1.0, 1.9), "low": (1.6, 2.3)}
REST = 0.08          # smaller moves than this count as not moved
LOST = 0.45          # seconds without a hand while holding: the shot is dropped, not fired
# 手掌大小: wrist to the middle knuckle, in pixels of the 640 x 480 picture. Outside these two the hand is left out.
HAND_MIN = 30        # smaller = too far away (people walking by). Raise it, e.g. 50, so only a near hand plays
HAND_MAX = 200       # bigger = too close to the camera


class Hand:
    """Turns the 21 points of one hand into pull / fire / idle. Knows nothing about cameras."""

    def __init__(self):
        self.holding = False
        self.anchor = None
        self.size = 1.0
        self.pull = np.zeros(2)
        self.hist = []            # (time, pull) of the last moments: opening the fingers moves the hand a bit
        self.seen_t = -9.0
        self.cool = 0.0
        self.grip = 9.0           # last pinch distance, for the picture
        self.by_fist = False      # held with a fist (else with a pinch)
        self.sens = "high"

    def strength(self, d):
        """How far the hand moved (in hand sizes) -> pull 0..1."""
        near, full = SENS[self.sens]
        if d <= near:
            return 0.7 * max(0.0, d - REST) / (near - REST)
        return min(1.0, 0.7 + 0.3 * (d - near) / (full - near))

    @staticmethod
    def palm(pts):
        return (pts[0] + pts[5] + pts[9] + pts[17]) / 4.0

    def update(self, pts, now):
        """pts: 21 x 2 array in pixels of the mirrored picture, or None when no hand is seen."""
        out = []
        if pts is None:
            if self.holding and now - self.seen_t > LOST:
                self.holding = False
                self.hist.clear()
                out.append(("idle", 0.0, 0.0))
            return out
        self.seen_t = now
        size = max(12.0, float(np.linalg.norm(pts[9] - pts[0])))
        pinch = float(np.linalg.norm(pts[4] - pts[8])) / size
        fist = float(np.mean([np.linalg.norm(pts[k] - pts[9]) for k in (8, 12, 16, 20)])) / size
        self.grip = pinch
        closed = pinch < GRAB or fist < FIST
        # a pinch opens when thumb and finger part, a fist when the fingers stretch out
        opened = (fist > FIST_OPEN or pinch > LET_GO + 0.25) if self.by_fist else pinch > LET_GO
        p = self.palm(pts)
        if not self.holding:
            if closed and now > self.cool:
                self.holding, self.anchor, self.size = True, p.copy(), size
                self.by_fist = fist < FIST
                self.pull[:] = 0.0
                self.hist = [(now, np.zeros(2))]
            return out
        raw = (self.anchor - p) / self.size                  # pulling back to the left = shooting to the right
        raw *= self.strength(float(np.linalg.norm(raw))) / max(1e-6, float(np.linalg.norm(raw)))
        self.pull += (raw - self.pull) * 0.6
        self.hist.append((now, self.pull.copy()))
        self.hist = [h for h in self.hist if now - h[0] < 0.4]
        if opened:
            # the pull from just before the fingers opened
            back = [h[1] for h in self.hist if now - h[0] >= 0.09] or [self.pull]
            shot = max(back[-3:], key=lambda v: float(np.linalg.norm(v)))
            self.holding = False
            self.cool = now + 0.5
            out.append(("fire", float(shot[0]), float(shot[1])))
        else:
            out.append(("pull", float(self.pull[0]), float(self.pull[1])))
        return out

    def power(self):
        return int(round(100 * min(1.0, float(np.linalg.norm(self.pull))))) if self.holding else 0


class Photo:
    """Stands in for the camera, to check the packed program without switching a camera on."""
    def read(self):
        time.sleep(1 / 30)
        frame = np.full((HEIGHT, WIDTH, 3), 120, np.uint8)
        im = cv2.imdecode(np.fromfile(PHOTO, np.uint8), cv2.IMREAD_COLOR)
        k = min(300 / im.shape[0], 400 / im.shape[1])
        im = cv2.resize(im, None, fx=k, fy=k)
        frame[90:90 + im.shape[0], 120:120 + im.shape[1]] = im
        return True, frame

    def release(self):
        pass


def open_camera(index):
    if PHOTO:
        return Photo()
    cap = cv2.VideoCapture(index, cv2.CAP_DSHOW)
    cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, WIDTH)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, HEIGHT)
    cap.set(cv2.CAP_PROP_FPS, 30)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    return cap


def _landmarker(video, sure):
    from mediapipe.tasks.python import vision, BaseOptions
    with open(MODEL, "rb") as fh:                          # MediaPipe itself cannot open a path with Chinese letters
        model = fh.read()
    opt = vision.HandLandmarkerOptions(
        base_options=BaseOptions(model_asset_buffer=model),
        running_mode=vision.RunningMode.VIDEO if video else vision.RunningMode.IMAGE, num_hands=1,
        min_hand_detection_confidence=sure, min_hand_presence_confidence=sure, min_tracking_confidence=sure)
    return vision.HandLandmarker.create_from_options(opt)


class Finder:
    """Finds one hand: the right or the left one (self.side). The other hand is left out. While the hand holds
    the pouch (self.locked) the same hand is followed by its place, also when a fist looks like the other hand.
    Three helps for hard pictures:
    - a dark room: the picture is brightened before the search (the camera picture itself is not changed)
    - a small hand far away: when the whole picture shows no hand, it looks closer, at one zoomed part
      of the picture after the other, or right around the place where the hand was a moment ago
    - lower thresholds than the MediaPipe default, so a half-turned hand still counts
    """
    SURE = 0.3
    PARTS = [(x, y) for y in (0, 210) for x in (0, 140, 280)]      # 360 x 270 parts of the 640 x 480 picture

    def __init__(self):
        import mediapipe as mp
        self.mp = mp
        self.video = _landmarker(True, self.SURE)
        self.still = _landmarker(False, self.SURE)
        self.start = time.perf_counter()
        self.stamp = -1
        self.level = 128.0         # how bright the room is, 0..255
        self.side = "right"        # the hand that plays
        self.locked = False        # it holds the pouch now
        self.other = False         # only the other hand is there
        self.other_t = -9.0
        self.cover = None          # (x0, y0, x1, y1) of the other hand: painted over before the search
        self.cover_t = -9.0
        self.sure = 0              # pictures in a row with the right side
        self.sure_t = -9.0
        self.near = None           # (x, y, size) where the hand was last seen
        self.near_t = -9.0
        self.k = 0
        self.zoomed = False        # the last hand was found by looking closer

    def _brighten(self, frame):
        # tested on dark pictures: plain gain after a light blur (against the noise) works far better
        # than CLAHE or gamma, which made the grain look like edges
        self.level += (float(cv2.resize(frame, (32, 24)).mean()) - self.level) * 0.2
        if self.level > 110:
            return frame
        return cv2.convertScaleAbs(cv2.GaussianBlur(frame, (3, 3), 0), alpha=min(3.0, 110.0 / max(self.level, 12.0)))

    def _image(self, bgr):
        return self.mp.Image(image_format=self.mp.ImageFormat.SRGB, data=np.ascontiguousarray(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)))

    def _look(self, how, img, now, x0=0, y0=0):
        """One search. Gives the points when it is the hand that plays; the other hand gets covered."""
        h, w = img.shape[:2]
        res = how(self._image(img))
        if not res.hand_landmarks:
            return None
        pts = np.array([[x0 + q.x * w, y0 + q.y * h] for q in res.hand_landmarks[0]], float)
        lo, hi = pts.min(0), pts.max(0)
        mid, size = (lo + hi) / 2, float(max(hi - lo))
        palm = float(np.linalg.norm(pts[9] - pts[0]))
        if not self.locked and not HAND_MIN <= palm <= HAND_MAX:      # never in the middle of a pull
            self.cover = [int(max(0, v)) for v in (lo[0], lo[1], hi[0], hi[1])]      # the next search finds another hand
            self.cover_t = now
            return None
        # MediaPipe names the hand as if the picture were not mirrored, but ours is (checked with photos)
        ours = {"Left": "right", "Right": "left"}.get(res.handedness[0][0].category_name) == self.side
        same = (self.near is not None and now - self.near_t < 1.2
                and float(np.hypot(*(mid - self.near[:2]))) < 0.8 * max(20.0, self.near[2]))
        if ours:
            self.sure += 1
            self.sure_t = now
        elif not (same and (self.locked or now - self.sure_t < 0.4)):
            # the other hand: cover it, so the next search finds the right one
            edge = 0.12 * size
            self.cover = [int(max(0, v)) for v in (lo[0] - edge, lo[1] - edge, hi[0] + edge, hi[1] + edge)]
            self.cover_t = self.other_t = now
            self.sure = 0
            return None
        if self.sure < 2 and not self.locked:          # one picture alone can be wrong about the side
            return None
        self.near, self.near_t = (mid[0], mid[1], size), now
        return pts

    def find(self, frame, now=None):
        now = time.perf_counter() if now is None else now
        img = self._brighten(frame)
        H, W = img.shape[:2]
        if self.cover is not None:
            if now - self.cover_t > 0.5:               # look again whether the other hand is still there
                self.cover = None
            else:
                x0, y0, x1, y1 = self.cover
                img = img.copy()
                img[y0:y1, x0:x1] = 110
        self.stamp = max(self.stamp + 1, int((now - self.start) * 1000))
        self.zoomed = False
        had = self.sure
        pts = self._look(lambda im: self.video.detect_for_video(im, self.stamp), img, now)
        if pts is not None:
            self.cover = None                          # the search follows this hand by itself now
        seen_other = now - self.other_t < 0.8
        recent = self.near is not None and now - self.near_t < 1.2
        if pts is None and self.sure <= had and (recent or not seen_other):
            # look closer: around the last place, or one part of the picture after the other
            if recent:
                cx, cy, size = self.near
                side = int(np.clip(size * 4.5, 200, 420))
                x0 = int(np.clip(cx - side / 2, 0, W - side))
                y0 = int(np.clip(cy - side / 2, 0, H - side))
                box = (x0, y0, side, side)
            else:
                x0, y0 = self.PARTS[self.k % len(self.PARTS)]
                self.k += 1
                box = (x0, y0, 360, 270)
            x0, y0, bw, bh = box
            pts = self._look(self.still.detect, img[y0:y0 + bh, x0:x0 + bw], now, x0, y0)
            self.zoomed = pts is not None
        if now - self.sure_t > 0.4 and pts is None:
            self.sure = 0
        self.other = pts is None and now - self.other_t < 0.8
        return pts


def make_finder():
    return Finder()


BONES = [(0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (5, 9), (9, 10), (10, 11), (11, 12),
         (9, 13), (13, 14), (14, 15), (15, 16), (13, 17), (17, 18), (18, 19), (19, 20), (0, 17)]


def picture(frame, pts, hand):
    show = frame.copy()
    if pts is not None:
        col = (60, 200, 255) if hand.holding else (230, 230, 230)
        for a, b in BONES:
            cv2.line(show, tuple(int(c) for c in pts[a]), tuple(int(c) for c in pts[b]), col, 2, cv2.LINE_AA)
        for q in pts:
            cv2.circle(show, (int(q[0]), int(q[1])), 3, (255, 255, 255), -1, cv2.LINE_AA)
    if hand.holding and hand.anchor is not None:
        a = tuple(int(c) for c in hand.anchor)
        cv2.circle(show, a, 9, (80, 220, 120), 2, cv2.LINE_AA)
        if pts is not None:
            cv2.line(show, a, tuple(int(c) for c in Hand.palm(pts)), (80, 220, 120), 2, cv2.LINE_AA)
    return show


class Session:
    def __init__(self, camera=0):
        self.camera = camera
        self.cap = open_camera(camera)
        self.finder = make_finder()
        self.hand = Hand()
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.frame = np.zeros((HEIGHT, WIDTH, 3), np.uint8)
        self.pts = None
        self.ok = False
        self.fps = 30.0
        self.last = self.hello = time.perf_counter()
        self.flash = -9.0

    def send(self, msg):
        self.sock.sendto(msg.encode(), ("127.0.0.1", PORT))

    def next_camera(self):
        self.cap.release()
        self.camera = (self.camera + 1) % 4
        self.cap = open_camera(self.camera)

    def tick(self):
        self.ok, frame = self.cap.read()
        now = time.perf_counter()
        if not self.ok:
            frame = np.zeros((HEIGHT, WIDTH, 3), np.uint8)
            time.sleep(0.05)
        elif frame.shape[1] != WIDTH:
            frame = cv2.resize(frame, (WIDTH, int(frame.shape[0] * WIDTH / frame.shape[1])))
        frame = cv2.flip(frame, 1)                 # like a mirror: your right hand is on the right
        self.fps += (1 / max(1e-3, now - self.last) - self.fps) * 0.05
        self.last, self.frame = now, frame
        self.finder.locked = self.hand.holding
        self.pts = self.finder.find(frame) if self.ok else None
        for kind, x, y in self.hand.update(self.pts, now):
            self.send("%s %.4f %.4f" % (kind, x, y))
            if kind == "fire":
                self.flash = now
        if now - self.hello > 0.4:
            self.send("hi 0 0")
            self.hello = now

    def use_side(self, side):
        if side not in ("left", "right") or side == self.finder.side:
            return
        self.finder.side, self.finder.sure, self.finder.near = side, 0, None
        self.finder.cover, self.finder.other_t = None, -9.0
        if self.hand.holding:
            self.hand.holding = False
            self.send("idle 0 0")

    def state(self):
        now = time.perf_counter()
        return {"ok": bool(self.ok), "hand": self.pts is not None,
                "other": self.pts is None and self.finder.other, "side": self.finder.side, "holding": self.hand.holding,
                "power": self.hand.power(), "fired": now - self.flash < 0.8, "fps": round(self.fps),
                "light": round(self.finder.level), "dark": self.finder.level < 45,
                "cam": self.camera + 1}


def run_in_game():
    box = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        box.bind(("127.0.0.1", CMD_PORT))
    except OSError:
        return                                              # already running
    box.setblocking(False)
    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

    def state(d):
        out.sendto(b"S" + json.dumps(d).encode(), ("127.0.0.1", VIEW_PORT))

    state({"ok": False, "hand": False, "starting": True})
    try:
        s = Session()
    except Exception as e:                                  # the settings page shows it instead of a silent stop
        state({"error": "%s: %s" % (type(e).__name__, e)})
        if FROZEN:
            sys.exit(1)                                     # no Windows error box over the game
        raise
    alive, watching, sent = time.perf_counter(), False, 0.0
    while True:
        s.tick()
        now = time.perf_counter()
        while True:
            try:
                word = box.recv(200).decode("utf-8", "ignore").split()
            except (BlockingIOError, ConnectionError):
                break
            if not word:
                continue
            alive = now
            if word[0] == "alive":
                watching = word[-1] == "1"
            elif word[0] == "sens":
                if len(word) > 1 and word[1] in SENS:
                    s.hand.sens = word[1]
                if len(word) > 2:
                    s.use_side(word[2])
            elif word[0] == "quit":
                s.send("idle 0 0")
                s.cap.release()
                return
            elif word[0] == "next":
                s.next_camera()
                alive = time.perf_counter()
        if now - alive > 8.0:                               # the game was closed: switch the camera off
            s.cap.release()
            return
        if now - sent > (0.06 if watching else 0.5):
            sent = now
            if watching:
                small = cv2.resize(picture(s.frame, s.pts, s.hand), (320, 240), interpolation=cv2.INTER_AREA)
                jpg = cv2.imencode(".jpg", small, [cv2.IMWRITE_JPEG_QUALITY, 70])[1].tobytes()
                if len(jpg) < 60000:
                    out.sendto(b"I" + jpg, ("127.0.0.1", VIEW_PORT))
            state(s.state())


def main():
    s = Session()
    print("Hand tracker: pinch = hold, move = pull, open = shoot. Esc closes.")
    while True:
        s.tick()
        st = s.state()
        show = picture(s.frame, s.pts, s.hand)
        cv2.putText(show, "hand %s  power %d%%  %d fps" % ("yes" if st["hand"] else "no", st["power"], st["fps"]),
                    (12, 28), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2, cv2.LINE_AA)
        cv2.imshow("hand tracker", show)
        if cv2.waitKey(1) & 0xFF == 27:
            break
    s.send("idle 0 0")
    s.cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    run_in_game() if "--game" in sys.argv else main()
