"""Real slingshot -> game. A webcam watches two coloured markers (fork and pouch) from the side.

Two kinds of slingshot work, and the program finds out which one it is at the first pull:
- band: a bright fork (blue) with a bright rubber band of another colour (pink). The length of the band is the pull.
- papers: one bright paper on the fork and one on the pouch. The way the pouch paper moves is the pull.
Setting up needs no mouse: hold the slingshot in the picture, then pull it all the way back once and stay there for a
moment. Clicking the two colours (fork first) still works when the program picks the wrong ones.

The game starts this by itself (home page, button 弹弓设定) with --game: no window, the game shows the picture.
Play_with_camera.bat opens it with its own window instead.
Nothing is recorded or leaves this computer: the pull goes to the game at 127.0.0.1:4765, and the live picture
to 127.0.0.1:4767 while the setup page is open.
"""
import collections, json, math, os, socket, subprocess, sys, time
import cv2
import numpy as np

FROZEN = getattr(sys, "frozen", False)         # packed as sling_camera.exe for the exported game
HERE = os.path.dirname(os.path.abspath(sys.executable if FROZEN else __file__))
CONFIG = os.path.join(HERE, "settings.json")
GODOT = r"C:\Program Files\Godot\Godot.exe.exe"
_near = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Godot.exe")
if os.path.exists(_near):          # the zip that brings its own Godot
    GODOT = _near
PORT = 4765          # pull / fire / idle -> game
CMD_PORT = 4766      # buttons of the setup page -> this program
VIEW_PORT = 4767     # live picture and state -> setup page
WIDTH = 640
FIRE_MIN = 0.7       # letting go below 70 % of the full pull does not shoot (main.gd: CAM_FIRE_PULL)


class Tracker:
    """Finds the markers in each picture and turns their movement into pull / fire / idle."""

    last_area = 0                   # size of the patch that find() returned last

    def __init__(self, cfg):
        self.cfg = cfg              # fork_hsv, pouch_hsv, rest (pouch minus fork), max_px, flip
        self.fork = self.pouch = None
        self.hist = collections.deque()
        self.pulling = False
        self.cool = -1.0
        self.smooth = np.zeros(2)
        self.weak = 0               # the last pull was let go too early, at this %
        self.seen_t = -9.0
        self.last_t = None
        self.dt = 1 / 30

    @staticmethod
    def mask(hsv, colour):
        h, s, v = colour
        if 18 <= h <= 34:        # yellow paper: skin, wood and brown rubber are close to it, so be stricter
            low, wide, lo_s, lo_v = 3, 8, max(90, int(s * 0.62)), max(60, int(v * 0.5))
        else:
            low, wide, lo_s, lo_v = 10, 10, max(65, int(s * 0.5)), max(40, int(v * 0.35))
        mask = np.zeros(hsv.shape[:2], np.uint8)
        for shift in (-180, 0, 180):                          # red sits on both ends of the colour circle
            a, b = h - low + shift, h + wide + shift
            if b < 0 or a > 179:
                continue
            mask |= cv2.inRange(hsv, (max(0, a), lo_s, lo_v), (min(179, b), 255, 255))
        mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        return cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))

    @staticmethod
    def core(part, x, y):
        """Middle of the thickest place of a patch: the paper, not a rubber band of nearly the same colour stuck to it."""
        d = cv2.distanceTransform(cv2.copyMakeBorder(part.astype(np.uint8), 1, 1, 1, 1, cv2.BORDER_CONSTANT), cv2.DIST_L2, 3)
        ys, xs = np.nonzero(d > 0.55 * d.max())
        return np.array([x + xs.mean() - 1, y + ys.mean() - 1])

    @staticmethod
    def find(hsv, colour, near=None, area0=None, reach=160.0):
        """near: where it was. area0: how big the paper was at the setup, so a shirt of that colour is not taken."""
        n, lab, stats, mid = cv2.connectedComponentsWithStats(Tracker.mask(hsv, colour))
        best, score = None, 0.0
        for i in range(1, n):
            area = stats[i, cv2.CC_STAT_AREA]
            if area < 40:
                continue
            sc = math.sqrt(area)
            if area0 and area > 3.5 * area0:
                sc *= 0.12
            if near is not None:
                sc /= 1.0 + np.linalg.norm(mid[i] - near) / reach
            if sc > score:
                best, score = i, sc
        if best is None:
            return None
        x, y, w, h = stats[best, :4]
        Tracker.last_area = int(stats[best, cv2.CC_STAT_AREA])
        return Tracker.core(lab[y:y + h, x:x + w] == best, x, y)

    @staticmethod
    def band(hsv, fork_colour, band_colour, fork_area=None):
        """The rubber band: where it is tied to the fork, its far end (the fingers), its length and mean width.
        None when no band of this colour touches the fork."""
        n, lab, st, _ = cv2.connectedComponentsWithStats(Tracker.mask(hsv, fork_colour))
        big = st[1:, cv2.CC_STAT_AREA].max() if n > 1 else 0
        if big < 60:
            return None
        keep = np.zeros(n, np.uint8)
        for i in range(1, n):
            a = st[i, cv2.CC_STAT_AREA]
            keep[i] = a >= 40 and (not fork_area or a < 5 * fork_area)
        fork = keep[lab]
        if not fork.any():
            return None
        far = cv2.distanceTransform(1 - fork, cv2.DIST_L2, 3)      # how far each spot is from the fork
        raw = Tracker.mask(hsv, band_colour)
        joined = cv2.morphologyEx(cv2.copyMakeBorder(raw, 12, 12, 12, 12, cv2.BORDER_CONSTANT), cv2.MORPH_CLOSE,
                                  np.ones((13, 13), np.uint8))[12:-12, 12:-12]      # a finger over it does not cut it
        n, lab, st, _ = cv2.connectedComponentsWithStats(joined)
        good = np.zeros(n, bool)
        for i in range(1, n):
            x, y, w, h = st[i, :4]
            if st[i, cv2.CC_STAT_AREA] >= 60:
                good[i] = far[y:y + h, x:x + w][lab[y:y + h, x:x + w] == i].min() < 26
        ys, xs = np.nonzero(good[lab] & (raw > 0))
        if len(xs) < 60:
            return None
        pts = np.column_stack([xs, ys]).astype(np.float64)
        d = far[ys, xs]
        root = pts[d <= np.percentile(d, 8) + 1.5].mean(0)
        q = np.linalg.norm(pts - root, axis=1)
        end = pts[q >= np.percentile(q, 94)].mean(0)
        # aiming up, the band runs along the handle, so "closest to the fork" is too low: take the other end of the band
        q = np.linalg.norm(pts - end, axis=1)
        root = pts[q >= np.percentile(q, 94)].mean(0)
        size = float(np.linalg.norm(end - root))
        return root, end, size, len(xs) / max(1.0, size)

    def update(self, frame, t):
        """Returns a list of (kind, x, y). x, y: pull from 0 to 1, right and down are positive."""
        if self.last_t is not None:
            self.dt += (min(0.2, max(0.001, t - self.last_t)) - self.dt) * 0.1
        self.last_t = t
        hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
        banded = self.cfg.get("mode") == "band"
        if banded:
            m = self.band(hsv, self.cfg["fork_hsv"], self.cfg["pouch_hsv"], self.cfg.get("fork_area"))
            self.pouch = None if m is None else m[1]
            if m is not None:
                self.fork = m[0] if self.fork is None else self.fork + (m[0] - self.fork) * 0.5
        else:
            f = self.find(hsv, self.cfg["fork_hsv"], self.fork, self.cfg.get("fork_area"))
            if f is not None:
                self.fork = f if self.fork is None else self.fork + (f - self.fork) * 0.25
            self.pouch = self.find(hsv, self.cfg["pouch_hsv"], None, self.cfg.get("pouch_area"))
        if self.fork is None:
            return []
        if self.pouch is None:
            if self.pulling and t - self.seen_t > 0.6:        # hand covers the marker for too long
                return self._idle()
            return []
        gap = t - self.seen_t
        self.seen_t = t
        if banded:                    # from the fingers to the fork, as long as the band is stretched
            v = self.fork - self.pouch
            size = max(1.0, float(np.linalg.norm(v)))
            v = v / size * max(0.0, size - self.cfg["len0"]) / self.cfg["max_px"]
        else:
            v = (self.fork + np.array(self.cfg["rest"]) - self.pouch) / self.cfg["max_px"]
        if t < self.cool:
            return []

        # let go = the pull collapses within a few pictures (or while the marker was a blur)
        window = max(0.13, 2.6 * self.dt, gap + 0.1 if gap < 0.6 else 0)
        recent = [(tt, p) for tt, p in self.hist if t - tt <= window]
        if self.pulling and recent:
            top = max(recent, key=lambda q: np.linalg.norm(q[1]))[1]
            size = np.linalg.norm(top)
            if size > 0.2 and float(np.dot(v, top)) / size < 0.45 * size:
                # aim from just before the fingers opened, not from the jerk at the end
                held = [p for tt, p in self.hist if t - tt < 0.3 + window and np.linalg.norm(p) > 0.85 * size
                        and np.linalg.norm(p - top) < 0.25]
                aim = np.median(np.array(held[-8:]), axis=0)
                self.pulling = False
                self.hist.clear()
                self.cool = t + 0.6                            # wait until the rubber stops swinging
                aim = self._clip(aim)
                self.weak = 0 if math.hypot(*aim) >= FIRE_MIN else int(round(100 * math.hypot(*aim)))
                return [("idle", 0.0, 0.0)] if self.weak else [("fire", *aim)]
        self.hist.append((t, v))
        while self.hist and t - self.hist[0][0] > 1.0:
            self.hist.popleft()

        size = np.linalg.norm(v)
        if not self.pulling:
            if size > 0.18 and v[0] > 0.05:
                self.pulling = True
                self.smooth = v.copy()
            else:
                return []
        elif size < 0.12:                                      # put back slowly: no shot
            return self._idle()
        k = min(1.0, 0.35 + np.linalg.norm(v - self.smooth) * 4.0)
        self.smooth += (v - self.smooth) * k
        return [("pull", *self._clip(self.smooth))]

    def _idle(self):
        self.pulling = False
        self.hist.clear()
        return [("idle", 0.0, 0.0)]

    @staticmethod
    def _clip(v):
        n = np.linalg.norm(v)
        v = v / n if n > 1.0 else v
        return float(v[0]), float(v[1])


COLOURS = [("红色", 177, 187), ("橙色", 8, 18), ("黄色", 19, 34), ("绿色", 35, 86), ("蓝色", 87, 128), ("紫色", 129, 146),
           ("粉红色", 147, 176)]


def colour_name(h):
    for name, a, b in COLOURS:
        if a <= h <= b or a <= h + 180 <= b:
            return name
    return "橙色"


class AutoFinder:
    """Finds the two bright papers of the slingshot without a mouse.
    Every bright patch of paper size is a candidate. Patches that moved lately (the player holds them) count more.
    When the best two colours stay still together for a moment, they are taken."""

    def __init__(self):
        self.gray = None
        self.moved = None
        self.seen = {}            # colour name -> best patch in this picture
        self.pair = None          # names of the two best
        self.still_t = 0.0
        self.places = None

    def patches(self, frame, hsv):
        gray = cv2.GaussianBlur(cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY), (7, 7), 0)
        if self.gray is None:
            mv = np.zeros(gray.shape, np.uint8)
        else:
            mv = cv2.dilate((cv2.absdiff(gray, self.gray) > 16).astype(np.uint8), np.ones((9, 9), np.uint8))
            if mv.mean() > 0.6:                          # only the light changed
                mv[:] = 0
        self.gray = gray
        self.moved = mv.astype(np.float32) if self.moved is None else np.maximum(self.moved * 0.985, mv)
        H, S, V = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
        total = gray.size
        out = {}
        for name, a, b in COLOURS:
            warm = name in ("红色", "橙色")               # skin, lips and wood are red and orange too, but paler
            hue = ((H >= a) & (H <= min(b, 179))) | (H <= b - 180) if b > 179 else (H >= a) & (H <= b)
            m = (hue & (S > (150 if warm else 120 if name == "黄色" else 66)) & (V > (70 if name == "黄色" else 32))).astype(np.uint8)
            m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
            m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
            n, lab, st, mid = cv2.connectedComponentsWithStats(m)
            for i in range(1, n):
                area = int(st[i, cv2.CC_STAT_AREA])
                if area < 110 or area > 0.12 * total:
                    continue
                x, y, w, h = st[i, :4]
                fill = area / float(w * h)               # a paper fills its box, a Y fork or a band less
                if fill < 0.13 or max(w, h) > 14 * min(w, h):
                    continue
                part = lab[y:y + h, x:x + w] == i
                sat = float(S[y:y + h, x:x + w][part].mean())
                mov = float(self.moved[y:y + h, x:x + w][part].mean())
                sc = math.sqrt(min(area, 6000)) * (0.4 + 0.6 * fill) * (sat / 255.0) * (0.3 + mov) * (0.3 if warm else 1.0)
                if name in self.seen and np.linalg.norm(mid[i] - self.seen[name]["mid"]) < 30:
                    sc *= 1.4                            # two bands of one colour: stay with the same one
                if name not in out or sc > out[name]["score"]:
                    at = Tracker.core(part, x, y)
                    out[name] = {"at": at, "area": area, "score": sc, "mid": mid[i].copy(),
                                 "hsv": sample(frame, int(at[0]), int(at[1]), hsv)}
        self.seen = out
        return out

    def step(self, frame, hsv, t, dt):
        """Returns the two patches when they were still for long enough, else None."""
        out = self.patches(frame, hsv)
        best, pair = 0.0, None
        names = list(out)
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                d = abs(out[a]["hsv"][0] - out[b]["hsv"][0])
                if min(d, 180 - d) < 18:
                    continue
                far = np.linalg.norm(out[a]["at"] - out[b]["at"])
                sc = min(out[a]["score"], out[b]["score"]) / (1.0 + far / 300.0)
                if self.pair == (a, b):
                    sc *= 1.25                           # do not jump between nearly equal pairs
                if sc > best:
                    best, pair = sc, (a, b)
        if pair is None:
            self.pair, self.places, self.still_t = None, None, 0.0
            return None
        now = np.array([out[pair[0]]["at"], out[pair[1]]["at"]])
        if pair != self.pair or self.places is None or np.abs(now - self.places).max() > 14.0:
            self.pair, self.places, self.still_t = pair, now, 0.0
            return None
        self.places += (now - self.places) * 0.1
        self.still_t += dt
        return (out[pair[0]], out[pair[1]]) if self.still_t > 1.0 else None


def sample(frame, x, y, hsv=None):
    if hsv is None:
        hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
    p = hsv[max(0, y - 4):y + 5, max(0, x - 4):x + 5].reshape(-1, 3).astype(float)
    a = p[:, 0] * math.pi / 90
    hue = math.atan2(np.sin(a).mean(), np.cos(a).mean()) * 90 / math.pi % 180
    return [int(round(hue)) % 180, int(np.median(p[:, 1])), int(np.median(p[:, 2]))]


def text(img, lines):
    from PIL import Image, ImageDraw, ImageFont
    global FONT
    try:
        FONT
    except NameError:
        try:
            FONT = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 20)
        except OSError:
            FONT = ImageFont.load_default()
    pil = Image.fromarray(cv2.cvtColor(img, cv2.COLOR_BGR2RGB))
    d = ImageDraw.Draw(pil)
    for i, (s, col) in enumerate(lines):
        d.text((14, 8 + i * 28), s, font=FONT, fill=col)
    img[:] = cv2.cvtColor(np.array(pil), cv2.COLOR_RGB2BGR)


def open_camera(index):
    cap = cv2.VideoCapture(index, cv2.CAP_DSHOW)
    cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
    cap.set(cv2.CAP_PROP_FPS, 60)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    return cap


class Session:
    """Camera, the four setup steps and the tracking. Used by the window and by the game."""

    def __init__(self):
        self.cfg = {"camera": 0, "flip": False, "exposure": None}
        if os.path.exists(CONFIG):
            try:
                with open(CONFIG, encoding="utf-8") as fh:
                    self.cfg.update(json.load(fh))
            except ValueError:
                pass
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        ready = self.cfg.get("v") == 2 and all(k in self.cfg for k in ("fork_hsv", "pouch_hsv", "rest", "max_px"))
        self.step, self.tr, self.note = (4 if ready else 1), (Tracker(self.cfg) if ready else None), ""
        self.fork_at, self.flash, self.hello, self.fps, self.frame, self.ok = None, 0.0, 0.0, 30.0, None, False
        self.last = time.perf_counter()
        self.lens = ([], [])      # band length of the last pictures: [as set up, colours swapped]
        self.weak_at, self.weak = -9.0, 0
        self.auto = AutoFinder()  # no-mouse setup; None after a click
        self.full_t, self.full_at, self.lost_t, self.over_t = 0.0, None, 0.0, 0.0
        self.open()

    def open(self):
        self.cap = open_camera(self.cfg["camera"])
        if self.cfg["exposure"] is not None:
            self.cap.set(cv2.CAP_PROP_EXPOSURE, self.cfg["exposure"])

    def send(self, msg):
        self.sock.sendto(msg.encode(), ("127.0.0.1", PORT))

    def reset(self):
        self.step, self.tr, self.note, self.fork_at = 1, None, "", None
        self.auto = AutoFinder()
        self.full_t, self.full_at, self.lost_t, self.over_t = 0.0, None, 0.0, 0.0
        self.send("idle 0 0")

    def flip(self):
        self.cfg["flip"] = not self.cfg["flip"]
        self.reset()

    def next_camera(self):
        self.cap.release()
        self.cfg["camera"] = (self.cfg["camera"] + 1) % 4
        self.cfg["exposure"] = None
        self.open()
        self.reset()

    def bright(self, d):
        e = self.cap.get(cv2.CAP_PROP_EXPOSURE) + d
        self.cap.set(cv2.CAP_PROP_EXPOSURE, e)
        self.cfg["exposure"] = e

    def click(self, x, y):
        if self.step not in (1, 2, 3) or not self.ok:
            return
        if self.auto is not None or self.step == 3:             # the player shows the papers with the mouse instead
            self.step, self.tr, self.auto = 1, None, None
        cfg, frame = self.cfg, self.frame
        colour = sample(frame, x, y)
        if colour[1] < 70:
            self.note = "这个颜色太淡，请点更鲜艳的地方，或把灯调亮"
        elif self.step == 1:
            cfg["fork_hsv"], self.fork_at, self.step, self.note = colour, (x, y), 2, ""
        else:
            diff = abs(colour[0] - cfg["fork_hsv"][0])
            if min(diff, 180 - diff) < 22:
                self.note = "两个颜色太像，请用差别大的颜色"
                return
            cfg["pouch_hsv"] = colour
            hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
            a = Tracker.find(hsv, cfg["fork_hsv"], np.array(self.fork_at, float))
            cfg["fork_area"] = Tracker.last_area
            b = Tracker.find(hsv, colour, np.array([x, y], float))
            cfg["pouch_area"] = Tracker.last_area
            if a is None or b is None:
                self.note = "看起来太小，请把弹弓靠近摄像头一点"
            else:
                cfg["rest"] = [float(b[0] - a[0]), float(b[1] - a[1])]
                cfg["max_px"] = 1.0
                self.tr, self.step, self.note = Tracker(cfg), 3, ""
                self.full_t, self.full_at, self.lost_t, self.calm = 0.0, None, 0.0, 0
                self.lens, self.len0, self.stretch = ([], []), [None, None], None

    def take(self, a, b):
        """The two papers were found without a mouse. Which one is the pouch shows at the first pull."""
        cfg = self.cfg
        cfg["fork_hsv"], cfg["pouch_hsv"], cfg["fork_area"], cfg["pouch_area"] = a["hsv"], b["hsv"], a["area"], b["area"]
        cfg["rest"] = [float(b["at"][0] - a["at"][0]), float(b["at"][1] - a["at"][1])]
        cfg["max_px"] = 1.0
        self.tr, self.step, self.note = Tracker(cfg), 3, ""
        self.tr.fork, self.tr.pouch = a["at"].copy(), b["at"].copy()
        self.rest_at = (a["at"].copy(), b["at"].copy())
        self.full_t, self.full_at, self.lost_t, self.calm = 0.0, None, 0.0, 0
        self.lens, self.len0, self.stretch = ([], []), [None, None], None

    def watch_band(self, hsv, dt):
        """Step 3, slingshot with a coloured band. Returns True while a band is being stretched."""
        cfg = self.cfg
        for k, (fork, band) in enumerate((("fork", "pouch"), ("pouch", "fork"))):       # which colour is the band?
            m = Tracker.band(hsv, cfg[fork + "_hsv"], cfg[band + "_hsv"], cfg.get(fork + "_area"))
            if m is None:
                continue
            root, end, size, width = m
            last = self.lens[k]
            last.append(size)
            del last[:-10]
            if len(last) < 8:
                continue
            mid = float(np.median(last))
            if self.len0[k] is None or mid < self.len0[k]:
                self.len0[k] = mid                              # the shortest it has been = relaxed
            long = mid - self.len0[k]
            if long < 45 or size < 2.2 * width or mid < 1.3 * self.len0[k]:
                continue
            way = root - end
            if abs(way[0]) < 0.4 * np.linalg.norm(way):
                self.note, self.full_t = "要横着拉：弹弓侧面对着摄像头，往左或往右拉", 0.0
                return True
            self.note = ""
            if self.stretch is None or self.stretch[0] != k or abs(mid - self.stretch[1]) > max(7.0, 0.07 * mid):
                self.stretch, self.full_t = (k, mid), 0.0
                return True
            self.full_t += dt
            if self.full_t > 0.8:
                if k == 1:
                    for e in ("_hsv", "_area"):
                        cfg["fork" + e], cfg["pouch" + e] = cfg["pouch" + e], cfg["fork" + e]
                if way[0] < 0:                                  # pulled to the right: turn the picture round
                    cfg["flip"] = not cfg["flip"]
                cfg["mode"], cfg["len0"], cfg["max_px"] = "band", self.len0[k] + 0.06 * long, 0.94 * long
                self.done()
            return True
        self.stretch = None
        return False

    def watch_full(self, hsv, dt):
        """Step 3: waits until the pouch is pulled back and stays there for a moment."""
        tr, cfg = self.tr, self.cfg
        if self.watch_band(hsv, dt):
            self.lost_t = 0.0
            return
        if tr.fork is None or tr.pouch is None:
            self.full_t = 0.0
            self.lost_t += dt
            if self.lost_t > 0.6:
                self.note = "看不到其中一个颜色，手不要挡住它"
            if self.lost_t > 6.0 and self.auto is not None:
                self.reset()
            return
        self.lost_t = 0.0
        d = tr.fork + np.array(cfg["rest"]) - tr.pouch
        n = float(np.linalg.norm(d))
        self.note = ""
        if n < 45:
            self.full_t, self.full_at = 0.0, None
            self.calm += n < 30
            return
        if self.calm < 5:                                       # never seen relaxed: the papers were mixed up, look again
            self.lost_t = 0.0
            self.calm -= 1
            if self.calm < -20 and self.auto is not None:
                self.reset()
            return
        if abs(d[0]) < 0.4 * n:
            self.full_t = 0.0
            self.note = "要横着拉：弹弓侧面对着摄像头，往左或往右拉"
            return
        if self.full_at is None or np.linalg.norm(d - self.full_at) > max(8.0, 0.07 * n):
            self.full_t, self.full_at = 0.0, d
            return
        self.full_t += dt
        if self.full_t > 0.8:
            self.learn(d)

    def learn(self, d):
        cfg = self.cfg
        if self.auto is not None:
            fork_moved = np.linalg.norm(self.tr.fork - self.rest_at[0])
            pouch_moved = np.linalg.norm(self.tr.pouch - self.rest_at[1])
            if fork_moved > pouch_moved:                        # the other paper is the pouch
                for k in ("_hsv", "_area"):
                    cfg["fork" + k], cfg["pouch" + k] = cfg["pouch" + k], cfg["fork" + k]
                cfg["rest"] = [-cfg["rest"][0], -cfg["rest"][1]]
                d = -d
        if d[0] < 0:                                            # pulled to the right: turn the picture round
            cfg["flip"] = not cfg["flip"]
            cfg["rest"][0] = -cfg["rest"][0]
        cfg["max_px"], cfg["mode"] = float(np.linalg.norm(d)), "papers"
        self.done()

    def save(self):
        with open(CONFIG, "w", encoding="utf-8") as fh:
            json.dump(self.cfg, fh, indent=1)

    def done(self):
        self.cfg["v"] = 2
        self.save()
        self.tr, self.step, self.note, self.over_t = Tracker(self.cfg), 4, "", 0.0
        self.tr.cool = time.perf_counter() + 1.5                # letting go after the setup is not a shot

    def full(self):
        """The pouch is pulled all the way back now (space key, or the button of older versions)."""
        if self.step != 3:
            return
        tr = self.tr
        if tr.fork is None or tr.pouch is None:
            self.note = "看不到其中一个颜色，手不要挡住它"
            return
        d = tr.fork + np.array(self.cfg["rest"]) - tr.pouch
        if np.linalg.norm(d) < 45:
            self.note = "拉得太短，请拉满一点，或把摄像头靠近"
        else:
            self.learn(d)

    def grow(self, dt):
        """The first pull was not really full: when the player pulls further and stays there, that is full now."""
        tr = self.tr
        n = float(np.linalg.norm(tr.hist[-1][1])) if tr.pulling and tr.hist else 0.0
        self.over_t = self.over_t + dt if 1.08 < n < 1.8 else 0.0
        if self.over_t > 0.35:
            self.cfg["max_px"] *= n
            tr.hist = collections.deque((tt, p / n) for tt, p in tr.hist)
            tr.smooth = tr.smooth / n
            self.over_t = 0.0
            self.save()

    def tick(self):
        """Reads one picture, follows the markers and tells the game."""
        self.ok, frame = self.cap.read()
        now = time.perf_counter()
        if not self.ok:
            frame = np.zeros((480, WIDTH, 3), np.uint8)
            time.sleep(0.05)
        elif frame.shape[1] != WIDTH:
            frame = cv2.resize(frame, (WIDTH, int(frame.shape[0] * WIDTH / frame.shape[1])))
        if self.cfg["flip"]:
            frame = cv2.flip(frame, 1)
        self.fps += (1 / max(1e-3, now - self.last) - self.fps) * 0.05
        dt = min(0.2, max(0.001, now - self.last))
        self.last, self.frame = now, frame
        tr, cfg = self.tr, self.cfg
        if self.ok and self.step == 1 and self.auto is not None:
            hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
            two = self.auto.step(frame, hsv, now, dt)
            if two is not None:
                self.take(*two)
        elif self.ok and self.step == 3:
            hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
            tr.fork = Tracker.find(hsv, cfg["fork_hsv"], tr.fork, cfg.get("fork_area"))
            tr.pouch = Tracker.find(hsv, cfg["pouch_hsv"], tr.pouch, cfg.get("pouch_area"), 320.0)
            self.watch_full(hsv, dt)
        elif self.ok and self.step == 4:
            for kind, x, y in tr.update(frame, now):
                self.send("%s %.4f %.4f" % (kind, x, y))
                if kind == "fire":
                    self.flash = now
                elif kind == "idle" and tr.weak:
                    self.weak_at, self.weak = now, tr.weak
                    tr.weak = 0
            self.grow(dt)
            if now - self.hello > 0.4:
                self.send("hi 0 0")
                self.hello = now

    def sees(self):
        return self.tr is not None and self.tr.fork is not None and (self.tr.pouch is not None or self.tr.pulling)

    def power(self):
        return int(round(100 * min(1, np.linalg.norm(self.tr.smooth)))) if self.step == 4 and self.tr.pulling else 0

    def names(self):
        """Colours seen now (step 1) or taken (later), for the text of the setup page."""
        if self.step == 1:
            return sorted(self.auto.seen, key=lambda k: -self.auto.seen[k]["score"])[:3] if self.auto is not None else []
        return [colour_name(self.cfg[k][0]) for k in ("fork_hsv", "pouch_hsv") if k in self.cfg]

    def picture(self):
        """The camera picture with rings round the markers."""
        show, tr = self.frame.copy(), self.tr
        if self.step == 1 and self.auto is not None:            # every bright patch gets a thin ring, the best two a thick one
            for name, c in self.auto.seen.items():
                at, best = (int(c["at"][0]), int(c["at"][1])), self.auto.pair is not None and name in self.auto.pair
                cv2.circle(show, at, 20, (120, 255, 120) if best else (210, 210, 210), 3 if best else 1, cv2.LINE_AA)
        if tr is not None:
            for p, col in ((tr.fork, (80, 200, 255)), (tr.pouch, (120, 255, 120))):
                if p is not None:
                    cv2.circle(show, (int(p[0]), int(p[1])), 16, col, 2, cv2.LINE_AA)
            if tr.fork is not None and tr.pouch is not None:
                cv2.line(show, tuple(int(c) for c in tr.fork), tuple(int(c) for c in tr.pouch), (255, 255, 255), 2, cv2.LINE_AA)
        elif self.step == 2 and self.fork_at:
            cv2.circle(show, self.fork_at, 16, (80, 200, 255), 2, cv2.LINE_AA)
        return show


def run_in_game():
    """No window. The game shows the picture and sends the buttons. Stops when the game is gone."""
    box = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        box.bind(("127.0.0.1", CMD_PORT))
    except OSError:
        return                                              # already running
    box.setblocking(False)
    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

    def state(**kw):
        out.sendto(b"S" + json.dumps(kw).encode(), ("127.0.0.1", VIEW_PORT))

    state(step=0, note="", cam=0)
    try:
        serve(box, out, state)
    except Exception as e:                                  # the setup page shows it instead of a silent stop
        state(step=0, error="%s: %s" % (type(e).__name__, e))
        raise


def serve(box, out, state):
    s = Session()
    alive, watching, sent = time.perf_counter(), 1, 0.0        # watching: 0 = no picture, 1 = setup page, 2 = small one while playing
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
                watching = {"1": 1, "2": 2}.get(word[-1], 0)
            elif word[0] == "quit":
                s.send("idle 0 0")
                s.cap.release()
                return
            elif word[0] == "click" and len(word) == 3:
                s.click(int(float(word[1])), int(float(word[2])))
            elif word[0] == "full":
                s.full()
            elif word[0] == "flip":
                s.flip()
            elif word[0] == "next":
                s.next_camera()
                alive = time.perf_counter()
            elif word[0] == "reset":
                s.reset()
            elif word[0] == "bright" and len(word) == 2:
                s.bright(1 if word[1] == "1" else -1)
        if now - alive > 8.0:                               # the game was closed: switch the camera off
            s.cap.release()
            return
        if watching and now - sent > (0.038 if watching == 1 else 0.066):
            sent = now
            show = s.picture()
            if watching == 2:
                show = cv2.resize(show, (320, int(320 * show.shape[0] / show.shape[1])), interpolation=cv2.INTER_AREA)
            jpg = None
            for q in (75, 50, 25):
                jpg = cv2.imencode(".jpg", show, [cv2.IMWRITE_JPEG_QUALITY, q])[1].tobytes()
                if len(jpg) < 60000:
                    break
            if len(jpg) < 60000:
                out.sendto(b"I" + jpg, ("127.0.0.1", VIEW_PORT))
            state(step=s.step, note=s.note, colours=s.names(), auto=s.auto is not None,
                  hold=round(min(1.0, s.full_t / 0.8), 2), cam=s.cfg["camera"] + 1, ok=bool(s.ok), sees=bool(s.sees()),
                  power=s.power(), fired=bool(now - s.flash < 0.8), weak=s.weak if now - s.weak_at < 2.0 else 0, fps=round(s.fps))


def main():
    s = Session()
    win = "Slingshot camera"
    cv2.namedWindow(win)
    cv2.setMouseCallback(win, lambda e, x, y, *_: s.click(x, y) if e == cv2.EVENT_LBUTTONDOWN and s.frame is not None else None)
    white, gold, red = (255, 255, 255), (255, 210, 120), (255, 110, 90)
    while True:
        s.tick()
        now = time.perf_counter()
        show = s.picture()
        cv2.rectangle(show, (0, 0), (WIDTH, 122), (40, 28, 20), -1)
        lines = [({
            1: "第 1 步：弹弓放松，侧面对着镜头停 1 秒",
            2: "第 2 步：保持放松，点击【皮兜】上的贴纸",
            3: "第 2 步：把皮兜横着拉到最满，停 1 秒",
            4: "准备好了！按 G 打开游戏。这个窗口不要关",
        }[s.step], gold)]
        if not s.ok:
            lines.append(("找不到摄像头画面，按 N 换另一个摄像头", red))
        elif s.step == 4:
            if not s.sees():
                lines.append(("看不到贴纸：检查灯光，或按 R 重新设定", red))
            else:
                lines.append(("发射！" if now - s.flash < 0.7 else ("力度 %d%%" % s.power() if s.tr.pulling else "等待拉弓"), white))
        elif s.note:
            lines.append((s.note, red))
        else:
            lines.append(("看到：" + "、".join(s.names()) if s.names() else "还看不到鲜艳的颜色", white))
        lines.append(("R 重新设定   F 左右翻转   N 换摄像头   - / + 亮度   Q 退出", (190, 190, 190)))
        lines.append(("每秒 %d 张画面" % round(s.fps), (190, 190, 190)))
        text(show, lines)
        cv2.imshow(win, show)
        key = cv2.waitKey(1) & 0xFF
        if key in (ord("q"), ord("Q")) or cv2.getWindowProperty(win, cv2.WND_PROP_VISIBLE) < 1:
            break
        elif key in (ord("r"), ord("R")):
            s.reset()
        elif key in (ord("f"), ord("F")):
            s.flip()
        elif key in (ord("n"), ord("N")):
            s.next_camera()
        elif key in (ord("-"), ord("="), ord("+")):
            s.bright(-1 if key == ord("-") else 1)
        elif key == ord(" "):
            s.full()
        elif key in (ord("g"), ord("G")) and s.step == 4:
            packed = os.path.join(os.path.dirname(HERE), "WindChime.exe")
            subprocess.Popen([packed] if os.path.exists(packed) else [GODOT, "--path", os.path.dirname(HERE), "--fullscreen"])
    s.cap.release()
    cv2.destroyAllWindows()


if __name__ == "__main__":
    run_in_game() if "--game" in sys.argv else main()
