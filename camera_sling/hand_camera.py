"""Hand tracker -> game, OpenCV only. The webcam follows your hand, no slingshot needed.

Two ways to find the hand (游戏设置 -> 手势):
  颜色 (easiest, the default): hold something brightly coloured - a green bottle cap, a red ball, neon tape
        round a finger. 校准 learns its colour once. A bright colour is easy to find in any room.
  皮肤: the bare hand by skin colour (the face is found and left out). Harder in some rooms.

How to shoot, the same for both:
  hold still a moment            = grab (a ring shows where)
  move back to the left          = pull (further = stronger)
  stop and hold still about 1 s  = shoot   (or flick forward to the right: shoots at once)
  come back to where you started = put it back, no shot
  with 皮肤 a fist / an open hand also grabs / shoots.

The game starts this by itself when 游戏设置 -> 操作方式 is 手势, with --game.
Nothing is recorded or leaves this computer: pull / fire go to 127.0.0.1:4765 (the same words as the real
slingshot), a small live picture goes to 127.0.0.1:4769 only while the settings page is open.
Run it alone (python hand_camera.py) to see the picture in its own window.
"""
import json, os, socket, sys, time
import cv2
import numpy as np

FROZEN = getattr(sys, "frozen", False)          # packed as hand_camera.exe for the exported game
HERE = os.path.dirname(os.path.abspath(sys.executable if FROZEN else __file__))
PORT = 4765          # pull / fire / idle / hi -> game
CMD_PORT = 4768      # alive / quit / next (camera) <- game
VIEW_PORT = 4769     # small picture and state -> settings page
for _a in sys.argv:  # tests: --ports=4865 moves all three by +100
    if _a.startswith("--ports="):
        _d = int(_a.split("=")[1]) - PORT
        PORT, CMD_PORT, VIEW_PORT = PORT + _d, CMD_PORT + _d, VIEW_PORT + _d
WIDTH, HEIGHT = 640, 480
SMALL = 2            # the search works on a picture this many times smaller (320 x 240): fast

SKIN_LO = (0, 138, 85)        # skin in YCrCb before a face or the 校准 button was seen: Y, Cr, Cb
SKIN_HI = (255, 173, 121)     # (narrow on purpose: pink curtains and beige walls sit just above Cb 121)
SKIN_FILE = os.path.join(HERE, "hand_skin.json")       # the colour of this player's hand, from 校准手的颜色
MIN_PALM = 7         # smallest palm radius in the small picture: thinner things (a fold in a curtain) are no hand
CALIB_BOX = (240, 160, 160, 160)                       # x, y, w, h in the big picture: put the palm here
MIN_AREA = 0.006     # smallest hand, part of the picture
REACH = 4.6          # moving the fist this many palm radii = full pull
LOST = 0.45          # seconds without a hand while holding: the shot is dropped, not fired
REACH_PX = 150.0     # moving this far (in the 640 x 480 picture) = full pull
GRAB_STILL = 0.4     # hold still this long = grab
DWELL = 0.9          # pulled and held still this long = shoot
STILL_SPEED = 70.0   # slower than this (pixels a second) counts as holding still
FIRE_MIN = 0.3       # a shorter pull is not shot when standing still (the game needs about 0.35)
FLICK = 4.0          # the pull shrinking faster than this (full pulls a second) = let go
COLOR_FILE = os.path.join(HERE, "hand_color.json")     # the colour of the thing in the hand, from 校准
MODE = "color"
for _a in sys.argv:
    if _a.startswith("--mode="):
        MODE = "skin" if _a.split("=")[1] == "skin" else "color"


# ------------------------------------------------------------------ the hand: pull / fire / idle

class Hand:
    """Turns where the hand is (and, with 皮肤, fist or open) into pull / fire / idle.
    No gesture needed: hold still = grab, move = pull, hold still again (or flick forward) = shoot."""

    def __init__(self):
        self.holding = False      # pulling now
        self.anchor = None        # where the grab was
        self.pull = np.zeros(2)
        self.hist = []            # (time, pull) of the last moments
        self.seen_t = -9.0
        self.cool = 0.0
        self.pos = None           # smoothed position
        self.speed = 0.0
        self.still_t = 0.0        # how long the hand has stood still
        self.last_t = None
        self.ready = False        # grabbed, not pulled yet
        self.rest = None

    def update(self, seen, now):
        """seen: dict with palm (x, y), closed / opened (True, False or None) - or None when nothing is seen."""
        out = []
        dt = 1 / 30 if self.last_t is None else min(0.2, max(1e-3, now - self.last_t))
        self.last_t = now
        if seen is None:
            if now - self.seen_t > LOST:
                self.ready = False
                self.pos = None
                self.still_t = 0.0
                if self.holding:
                    self.holding = False
                    self.hist.clear()
                    out.append(("idle", 0.0, 0.0))
            return out
        self.seen_t = now
        p = np.array(seen["palm"], float)
        if self.pos is None:
            self.pos, self.speed = p.copy(), 0.0
        else:
            old = self.pos.copy()
            self.pos += (p - self.pos) * 0.55
            self.speed += (float(np.linalg.norm(self.pos - old)) / dt - self.speed) * 0.5
        self.still_t = self.still_t + dt if self.speed < STILL_SPEED else 0.0
        if not self.holding:
            if now < self.cool:
                return out
            if seen.get("closed") or self.still_t >= GRAB_STILL:
                if not self.ready or self.still_t >= GRAB_STILL:
                    self.anchor = self.pos.copy()          # the grab follows a hand that rests somewhere else
                self.ready = True
            if self.ready and np.linalg.norm(self.anchor - self.pos) > 0.12 * REACH_PX:
                self.holding = True
                self.pull[:] = 0.0
                self.hist = [(now, np.zeros(2))]
                self.still_t = 0.0
            else:
                return out
        raw = (self.anchor - self.pos) / REACH_PX           # pulling back to the left = shooting to the right
        n = float(np.linalg.norm(raw))
        if n > 1.0:
            raw /= n
        before = float(np.linalg.norm(self.pull))
        self.pull += (raw - self.pull) * 0.7
        now_n = float(np.linalg.norm(self.pull))
        self.hist.append((now, self.pull.copy()))
        self.hist = [h for h in self.hist if now - h[0] < 0.5]
        best = max((h[1] for h in self.hist), key=lambda v: float(np.linalg.norm(v)))
        flick = (before - now_n) / dt > FLICK and float(np.linalg.norm(best)) >= FIRE_MIN
        if seen.get("opened") or flick or (now_n >= FIRE_MIN and self.still_t >= DWELL):
            shot = self.pull.copy() if not flick and not seen.get("opened") else best
            self.holding = self.ready = False
            self.cool = now + 0.8
            self.still_t = 0.0
            out.append(("fire", float(shot[0]), float(shot[1])))
        elif now_n < 0.1 and self.still_t >= GRAB_STILL:
            self.holding = False                            # brought back: no shot
            self.anchor = self.pos.copy()
            out.append(("idle", 0.0, 0.0))
        else:
            out.append(("pull", float(self.pull[0]), float(self.pull[1])))
        return out

    def power(self):
        return int(round(100 * min(1.0, float(np.linalg.norm(self.pull))))) if self.holding else 0

    def aim_left(self):
        """0..1: how far the 'hold still to shoot' countdown has come."""
        return min(1.0, self.still_t / DWELL) if self.holding and np.linalg.norm(self.pull) >= FIRE_MIN else 0.0


class ColorFinder:
    """Finds the brightly coloured thing in the hand by its colour (HSV), like the stickers of the real slingshot."""

    def __init__(self):
        self.hsv = None           # learned colour (h, s, v)
        self.calibrated = False
        self.level = 128.0
        self.prev = None
        self.faces = []
        self.contour = None
        try:
            with open(COLOR_FILE, encoding="utf-8") as fh:
                self.hsv = [float(v) for v in json.load(fh)["hsv"]]
            self.calibrated = True
        except (OSError, ValueError, KeyError, TypeError):
            pass

    def _small(self, frame):
        img = cv2.resize(frame, (WIDTH // SMALL, HEIGHT // SMALL), interpolation=cv2.INTER_AREA)
        self.level += (float(cv2.resize(img, (32, 24)).mean()) - self.level) * 0.2
        return img

    def calibrate(self, frame):
        x, y, w, h = CALIB_BOX
        hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0)[y + h // 4: y + h * 3 // 4, x + w // 4: x + w * 3 // 4], cv2.COLOR_BGR2HSV)
        px = hsv.reshape(-1, 3).astype(float)
        good = px[(px[:, 1] > 70) & (px[:, 2] > 40)]
        if len(good) < 0.25 * len(px):
            return False                       # nothing colourful in the box
        hue = good[:, 0]
        # red sits on both ends of the hue circle: use the side with more
        if (hue < 10).sum() + (hue > 170).sum() > 0.5 * len(hue):
            hue = np.where(hue > 90, hue - 180, hue)
        self.hsv = [float(np.median(hue)) % 180, float(np.median(good[:, 1])), float(np.median(good[:, 2]))]
        self.calibrated = True
        try:
            with open(COLOR_FILE, "w", encoding="utf-8") as fh:
                json.dump({"hsv": self.hsv}, fh)
        except OSError:
            pass
        return True

    def find(self, frame, now=None):
        img = self._small(frame)
        self.contour = None
        if self.hsv is None:
            return None
        hsv = cv2.cvtColor(cv2.GaussianBlur(img, (5, 5), 0), cv2.COLOR_BGR2HSV)
        h, s_, v = self.hsv
        lo_s, lo_v = max(60, int(s_ * 0.45)), max(35, int(v * 0.3))
        mask = np.zeros(hsv.shape[:2], np.uint8)
        for shift in (-180, 0, 180):
            a, b = h - 10 + shift, h + 10 + shift
            if b < 0 or a > 179:
                continue
            mask |= cv2.inRange(hsv, (int(max(0, a)), lo_s, lo_v), (int(min(179, b)), 255, 255))
        mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        n, lab, stats, mid = cv2.connectedComponentsWithStats(mask)
        best, score = 0, 0.0
        for i in range(1, n):
            area = stats[i, cv2.CC_STAT_AREA]
            if area < 12:
                continue
            sc = float(np.sqrt(area))
            if self.prev is not None:
                sc /= 1.0 + np.linalg.norm(mid[i] - self.prev) / 60.0
            if sc > score:
                best, score = i, sc
        if not best:
            self.prev = None
            return None
        self.prev = mid[best].copy()
        cnts, _ = cv2.findContours((lab == best).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        self.contour = max(cnts, key=cv2.contourArea)
        size = float(np.sqrt(stats[best, cv2.CC_STAT_AREA])) * SMALL
        return {"palm": (mid[best][0] * SMALL, mid[best][1] * SMALL), "size": size / 2,
                "closed": None, "opened": None, "fingers": 0}


# ------------------------------------------------------------------ finding the hand with OpenCV

class SkinFinder:
    def __init__(self):
        path = os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_default.xml") if hasattr(cv2, "data") else ""
        if not os.path.exists(path):
            path = os.path.join(HERE, "haarcascade_frontalface_default.xml")      # the packed program brings its own
        # OpenCV 5 has the face finder only in opencv-contrib-python; without it the hand is still found by colour
        self.face_det = cv2.CascadeClassifier(path) if hasattr(cv2, "CascadeClassifier") and os.path.exists(path) else None
        self.lo = np.array(SKIN_LO, float)
        self.hi = np.array(SKIN_HI, float)
        self.faces = []           # (x, y, w, h) in the small picture
        self.face_k = -99
        self.face_seen = False
        self.k = 0
        self.level = 128.0        # how bright the room is, 0..255
        self.still = None         # how long each spot has been skin-coloured without the hand: walls, furniture
        self.prev = None          # where the hand was in the last picture (small picture)
        self.mask = None
        self.gray = None          # last picture, to see what moves
        self.moved = None         # where something moved in the last seconds (fades)
        self.contour = None
        self.fingers = 0
        self.calibrated = False
        try:
            with open(SKIN_FILE, encoding="utf-8") as fh:
                d = json.load(fh)
            self.lo, self.hi, self.calibrated = np.array(d["lo"], float), np.array(d["hi"], float), True
        except (OSError, ValueError, KeyError):
            pass

    def calibrate(self, frame):
        """The palm is in CALIB_BOX: learn its colour, keep it for next time."""
        x, y, w, h = CALIB_BOX
        img = self._brighten(frame)
        ycc = cv2.cvtColor(img[y + h // 5: y + h * 4 // 5, x + w // 5: x + w * 4 // 5], cv2.COLOR_BGR2YCrCb).reshape(-1, 3).astype(float)
        m, sd = ycc.mean(0), ycc.std(0)
        if sd[1] > 14 or sd[2] > 14 or m[0] < 35:
            return False                       # not one even colour: no palm in the box, or far too dark
        self.lo = np.array([0, m[1] - max(2.5 * sd[1], 7), m[2] - max(2.5 * sd[2], 7)])
        self.hi = np.array([255, m[1] + max(2.5 * sd[1], 7), m[2] + max(2.5 * sd[2], 7)])
        self.calibrated = True
        self.still = None
        try:
            with open(SKIN_FILE, "w", encoding="utf-8") as fh:
                json.dump({"lo": self.lo.tolist(), "hi": self.hi.tolist()}, fh)
        except OSError:
            pass
        return True

    def _brighten(self, img):
        # tested on dark pictures: plain gain after a light blur (against the grain) works best
        self.level += (float(cv2.resize(img, (32, 24)).mean()) - self.level) * 0.2
        if self.level > 105:
            return img
        return cv2.convertScaleAbs(cv2.GaussianBlur(img, (3, 3), 0), alpha=min(3.0, 105.0 / max(self.level, 12.0)))

    def _learn_skin(self, img, ycc):
        """Every few pictures: find the face, learn the skin colour from its middle, and remember to leave it out."""
        self.k += 1
        if self.k % 6 != 1 or self.face_det is None or self.face_det.empty():
            return
        gray = cv2.equalizeHist(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY))
        found = self.face_det.detectMultiScale(gray, scaleFactor=1.15, minNeighbors=5, minSize=(34, 34))
        if len(found):
            self.faces = [tuple(int(v) for v in f) for f in found]
            self.face_k = self.k
        elif self.k - self.face_k > 18:                  # a face missed now and then is still there: keep it ~0.6 s
            self.faces = []
        if not len(found):
            return
        x, y, w, h = max(self.faces, key=lambda f: f[2] * f[3])
        mid = ycc[y + h // 4: y + 3 * h // 4, x + w // 4: x + 3 * w // 4].reshape(-1, 3).astype(float)
        if len(mid) < 50 or self.calibrated:     # the 校准 colour of the hand itself is better than the face
            return
        m, sd = mid.mean(0), mid.std(0)
        lo = np.array([0, m[1] - max(2.6 * sd[1], 9), m[2] - max(2.6 * sd[2], 9)])
        hi = np.array([255, m[1] + max(2.6 * sd[1], 9), m[2] + max(2.6 * sd[2], 9)])
        k = 1.0 if not self.face_seen else 0.25
        self.lo += (lo - self.lo) * k
        self.hi += (hi - self.hi) * k
        self.face_seen = True

    def find(self, frame, now=None):
        img = self._brighten(cv2.resize(frame, (WIDTH // SMALL, HEIGHT // SMALL), interpolation=cv2.INTER_AREA))
        h, w = img.shape[:2]
        ycc = cv2.cvtColor(img, cv2.COLOR_BGR2YCrCb)
        self._learn_skin(img, ycc)
        mask = cv2.inRange(ycc, self.lo.astype(np.uint8), np.minimum(self.hi, 255).astype(np.uint8))
        mask[ycc[:, :, 0] < 30] = 0                                # too dark to tell
        for (x, y, fw, fh) in self.faces:                          # the face and the neck are not a hand
            cv2.rectangle(mask, (x - fw // 6, y - fh // 5), (x + fw + fw // 6, y + fh + fh * 2 // 3), 0, -1)
        mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        if self.still is None:
            self.still = np.zeros(mask.shape, np.float32)
        busy = mask > 0
        live = mask.copy()
        live[self.still > 0.85] = 0                                # skin colour that never moves: wall, sofa, table
        self.mask = live
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        gray = cv2.GaussianBlur(gray, (5, 5), 0)                   # camera grain is not movement
        if self.gray is None:
            moving = np.zeros(mask.shape, np.uint8)
        else:
            moving = cv2.morphologyEx((cv2.absdiff(gray, self.gray) > 14).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
            moving = cv2.dilate(moving, np.ones((7, 7), np.uint8))
        if moving.mean() > 0.35:                                  # the camera changed its light, nothing really moved
            moving[:] = 0
        self.gray = gray
        self.moved = moving.astype(np.float32) if self.moved is None else np.maximum(self.moved * 0.97, moving)
        n, lab, stats, mid = cv2.connectedComponentsWithStats(live)
        best, score = 0, 0.0
        for i in range(1, n):
            area = stats[i, cv2.CC_STAT_AREA]
            if area < MIN_AREA * w * h or area > 0.3 * w * h:
                continue
            x0, y0, bw, bh = stats[i, :4]
            part = lab[y0:y0 + bh, x0:x0 + bw] == i
            mov = float(self.moved[y0:y0 + bh, x0:x0 + bw][part].mean())
            # the hand followed so far may stand still for a while (holding a pull), a few seconds at most
            held = self.prev is not None and lab[int(self.prev[1]), int(self.prev[0])] == i and mov > 0.015
            # a hand has moved in the last seconds; a wall that only looks like skin never does
            if mov < 0.06 and not held:
                continue
            # a hand has a palm: something as thin as a curtain fold or a door frame is not one
            if cv2.distanceTransform(part.astype(np.uint8), cv2.DIST_L2, 3).max() < MIN_PALM:
                continue
            sc = float(area) * (0.3 + min(1.0, mov * 2.0))
            if self.prev is not None:                              # the hand moves a little from picture to picture
                sc /= 1.0 + np.linalg.norm(mid[i] - self.prev) / 40.0
            if sc > score:
                best, score = i, sc
        hand = (lab == best) if best else np.zeros(mask.shape, bool)
        # learn the still things everywhere except where the hand moves (so a wrong pick is learned away too)
        moving_hand = hand & (moving > 0)
        self.still += ((busy & ~moving_hand).astype(np.float32) - self.still) * 0.012
        self.still[moving_hand] *= 0.9
        if not best:
            self.prev = None
            self.contour = None
            return None
        blob = hand.astype(np.uint8) * 255
        dist = cv2.distanceTransform(blob, cv2.DIST_L2, 5)
        _, r, _, c = cv2.minMaxLoc(dist)                           # middle of the palm = the point furthest inside
        cnts, _ = cv2.findContours(blob, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cnt = max(cnts, key=cv2.contourArea)
        self.contour = cnt
        gaps = 0
        hull = cv2.convexHull(cnt, returnPoints=False)
        if hull is not None and len(hull) > 3:
            try:
                defects = cv2.convexityDefects(cnt, hull)
            except cv2.error:
                defects = None
            if defects is not None:
                for s, e, f, d in defects.reshape(-1, 4):
                    a, b, q = cnt[s][0], cnt[e][0], cnt[f][0]
                    depth = d / 256.0
                    u, v = a - q, b - q
                    cosang = float(np.dot(u, v) / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-6))
                    # a gap between two fingers: deep, narrow, and above the middle of the palm
                    if depth > 0.55 * r and cosang > 0.0 and q[1] < c[1] + 0.5 * r:
                        gaps += 1
        area = cv2.contourArea(cnt)
        solid = area / max(1.0, cv2.contourArea(cv2.convexHull(cnt)))
        self.fingers = gaps + 1 if gaps else (1 if solid < 0.8 else 0)
        self.prev = np.array(c, float)
        return {"palm": (c[0] * SMALL, c[1] * SMALL), "size": r * SMALL,
                "closed": gaps == 0 and solid > 0.8, "opened": gaps >= 2 or (gaps >= 1 and solid < 0.72),
                "fingers": self.fingers}


def make_finder(mode=None):
    return SkinFinder() if (mode or MODE) == "skin" else ColorFinder()


def open_camera(index):
    cap = cv2.VideoCapture(index, cv2.CAP_DSHOW)
    cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, WIDTH)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, HEIGHT)
    cap.set(cv2.CAP_PROP_FPS, 30)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    return cap


def picture(frame, seen, finder, hand, calib_at=0.0):
    """The camera picture with the found hand drawn on it: outline, middle of the palm, fist or open."""
    show = frame.copy()
    if calib_at:                                   # 校准: a box for the palm and the seconds left
        x, y, w, h = CALIB_BOX
        cv2.rectangle(show, (x, y), (x + w, y + h), (80, 220, 255), 3)
        left = max(0.0, calib_at - time.perf_counter())
        cv2.putText(show, "%d" % (int(left) + 1), (x + w // 2 - 18, y - 14), cv2.FONT_HERSHEY_SIMPLEX, 1.6, (80, 220, 255), 3, cv2.LINE_AA)
        return show
    for (x, y, w, h) in finder.faces:
        cv2.rectangle(show, (x * SMALL, y * SMALL), ((x + w) * SMALL, (y + h) * SMALL), (120, 120, 120), 1)
    if seen is not None and finder.contour is not None:
        col = (60, 200, 255) if hand.holding else ((80, 220, 120) if hand.ready else (230, 230, 230))
        cv2.drawContours(show, [finder.contour * SMALL], -1, col, 2, cv2.LINE_AA)
        p = tuple(int(v) for v in seen["palm"])
        cv2.circle(show, p, 6, (255, 255, 255), -1, cv2.LINE_AA)
        k = hand.aim_left()
        if k > 0:                                  # hold still: the ring fills, then it shoots
            cv2.ellipse(show, p, (26, 26), -90, 0, 360 * k, (60, 120, 255), 4, cv2.LINE_AA)
    if hand.holding and hand.anchor is not None:
        a = tuple(int(c) for c in hand.anchor)
        cv2.circle(show, a, 9, (80, 220, 120), 2, cv2.LINE_AA)
        if seen is not None:
            cv2.line(show, a, tuple(int(v) for v in seen["palm"]), (80, 220, 120), 2, cv2.LINE_AA)
    elif hand.ready and hand.anchor is not None:
        cv2.circle(show, tuple(int(c) for c in hand.anchor), 14, (80, 220, 120), 2, cv2.LINE_AA)
    return show


class Session:
    def __init__(self, camera=0):
        self.camera = camera
        self.cap = open_camera(camera)
        self.mode = MODE
        self.finder = make_finder(self.mode)
        self.hand = Hand()
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.frame = np.zeros((HEIGHT, WIDTH, 3), np.uint8)
        self.seen = None
        self.ok = False
        self.fps = 30.0
        self.last = self.hello = time.perf_counter()
        self.flash = -9.0
        self.calib_at = 0.0       # when the 校准 picture is taken (0 = not now)
        self.calib_note = ""

    def start_calib(self):
        self.calib_at = time.perf_counter() + 3.0
        self.calib_note = ""

    def send(self, msg):
        self.sock.sendto(msg.encode(), ("127.0.0.1", PORT))

    def next_camera(self):
        self.cap.release()
        self.camera = (self.camera + 1) % 4
        self.cap = open_camera(self.camera)
        self.finder = make_finder(self.mode)

    def set_mode(self, mode):
        if mode in ("skin", "color") and mode != self.mode:
            self.mode = mode
            self.finder = make_finder(mode)
            self.hand = Hand()
            self.calib_note = ""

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
        if self.calib_at and now >= self.calib_at:
            self.calib_at = 0.0
            self.calib_note = "ok" if self.ok and self.finder.calibrate(frame) else "fail"
        self.seen = self.finder.find(frame) if self.ok and not self.calib_at else None
        for kind, x, y in self.hand.update(self.seen, now):
            self.send("%s %.4f %.4f" % (kind, x, y))
            if kind == "fire":
                self.flash = now
        if now - self.hello > 0.4:
            self.send("hi 0 0")
            self.hello = now

    def state(self):
        now = time.perf_counter()
        sn = self.seen
        return {"ok": bool(self.ok), "hand": sn is not None, "holding": self.hand.holding,
                "fist": bool(sn and sn["closed"]), "open": bool(sn and sn["opened"]),
                "fingers": int(sn["fingers"]) if sn else 0, "face": bool(self.finder.faces),
                "mode": self.mode, "ready": self.hand.ready, "aim": round(self.hand.aim_left(), 2),
                "power": self.hand.power(), "fired": now - self.flash < 0.8, "fps": round(self.fps),
                "light": round(self.finder.level), "dark": self.finder.level < 45,
                "calib": round(max(0.0, self.calib_at - now), 1) if self.calib_at else -1, "calib_note": self.calib_note,
                "calibrated": self.finder.calibrated,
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
            elif word[0] == "quit":
                s.send("idle 0 0")
                s.cap.release()
                return
            elif word[0] == "mode" and len(word) == 2:
                s.set_mode(word[1])
            elif word[0] == "calib":
                s.start_calib()
            elif word[0] == "next":
                s.next_camera()
                alive = time.perf_counter()
        if now - alive > 8.0:                               # the game was closed: switch the camera off
            s.cap.release()
            return
        if now - sent > (0.06 if watching else 0.5):
            sent = now
            if watching:
                small = cv2.resize(picture(s.frame, s.seen, s.finder, s.hand, s.calib_at), (320, 240), interpolation=cv2.INTER_AREA)
                jpg = cv2.imencode(".jpg", small, [cv2.IMWRITE_JPEG_QUALITY, 70])[1].tobytes()
                if len(jpg) < 60000:
                    out.sendto(b"I" + jpg, ("127.0.0.1", VIEW_PORT))
            state(s.state())


def main():
    s = Session()
    print("Hand tracker (OpenCV): hold still = grab, move = pull, hold still again = shoot. C = learn colour, Esc closes.")
    while True:
        s.tick()
        st = s.state()
        show = picture(s.frame, s.seen, s.finder, s.hand, s.calib_at)
        cv2.putText(show, "hand %s  fingers %d  power %d%%  %d fps" % ("yes" if st["hand"] else "no", st["fingers"], st["power"], st["fps"]),
                    (12, 28), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255, 255, 255), 2, cv2.LINE_AA)
        cv2.imshow("hand tracker", show)
        key = cv2.waitKey(1) & 0xFF
        if key == 27:
            break
        if key in (ord("c"), ord("C")):
            s.start_calib()
    s.send("idle 0 0")
    s.cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    run_in_game() if "--game" in sys.argv else main()
