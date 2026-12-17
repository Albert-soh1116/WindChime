"""Real slingshot -> game. A webcam watches two coloured markers (fork and pouch) from the side.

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


class Tracker:
    """Finds the markers in each picture and turns their movement into pull / fire / idle."""

    def __init__(self, cfg):
        self.cfg = cfg              # fork_hsv, pouch_hsv, rest (pouch minus fork), max_px, flip
        self.fork = self.pouch = None
        self.hist = collections.deque()
        self.pulling = False
        self.cool = -1.0
        self.smooth = np.zeros(2)
        self.seen_t = -9.0
        self.last_t = None
        self.dt = 1 / 30

    @staticmethod
    def find(hsv, colour, near=None):
        h, s, v = colour
        lo_s, lo_v = max(70, int(s * 0.5)), max(45, int(v * 0.35))
        mask = np.zeros(hsv.shape[:2], np.uint8)
        for shift in (-180, 0, 180):                          # red sits on both ends of the colour circle
            a, b = h - 9 + shift, h + 9 + shift
            if b < 0 or a > 179:
                continue
            mask |= cv2.inRange(hsv, (max(0, a), lo_s, lo_v), (min(179, b), 255, 255))
        mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
        n, _, stats, mid = cv2.connectedComponentsWithStats(mask)
        best, score = None, 0.0
        for i in range(1, n):
            area = stats[i, cv2.CC_STAT_AREA]
            if area < 40:
                continue
            sc = math.sqrt(area)
            if near is not None:
                sc /= 1.0 + np.linalg.norm(mid[i] - near) / 160.0
            if sc > score:
                best, score = mid[i], sc
        return best

    def update(self, frame, t):
        """Returns a list of (kind, x, y). x, y: pull from 0 to 1, right and down are positive."""
        if self.last_t is not None:
            self.dt += (min(0.2, max(0.001, t - self.last_t)) - self.dt) * 0.1
        self.last_t = t
        hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
        f = self.find(hsv, self.cfg["fork_hsv"], self.fork)
        if f is not None:
            self.fork = f if self.fork is None else self.fork + (f - self.fork) * 0.25
        self.pouch = self.find(hsv, self.cfg["pouch_hsv"], None)
        if self.fork is None:
            return []
        if self.pouch is None:
            if self.pulling and t - self.seen_t > 0.6:        # hand covers the marker for too long
                return self._idle()
            return []
        gap = t - self.seen_t
        self.seen_t = t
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
                return [("fire", *self._clip(aim))]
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


def sample(frame, x, y):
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
        ready = all(k in self.cfg for k in ("fork_hsv", "pouch_hsv", "rest", "max_px"))
        self.step, self.tr, self.note = (4 if ready else 1), (Tracker(self.cfg) if ready else None), ""
        self.fork_at, self.flash, self.hello, self.fps, self.frame, self.ok = None, 0.0, 0.0, 30.0, None, False
        self.last = time.perf_counter()
        self.open()

    def open(self):
        self.cap = open_camera(self.cfg["camera"])
        if self.cfg["exposure"] is not None:
            self.cap.set(cv2.CAP_PROP_EXPOSURE, self.cfg["exposure"])

    def send(self, msg):
        self.sock.sendto(msg.encode(), ("127.0.0.1", PORT))

    def reset(self):
        self.step, self.tr, self.note = 1, None, ""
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
        if self.step not in (1, 2) or not self.ok:
            return
        cfg, frame = self.cfg, self.frame
        colour = sample(frame, x, y)
        if colour[1] < 90:
            self.note = "这个颜色太淡，请换更鲜艳的贴纸，或把灯调亮"
        elif self.step == 1:
            cfg["fork_hsv"], self.fork_at, self.step, self.note = colour, (x, y), 2, ""
        else:
            diff = abs(colour[0] - cfg["fork_hsv"][0])
            if min(diff, 180 - diff) < 22:
                self.note = "两张贴纸的颜色太像，请用差别大的颜色"
                return
            cfg["pouch_hsv"] = colour
            hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
            a = Tracker.find(hsv, cfg["fork_hsv"], np.array(self.fork_at, float))
            b = Tracker.find(hsv, colour, np.array([x, y], float))
            if a is None or b is None:
                self.note = "贴纸看起来太小，请把摄像头靠近一点"
            else:
                cfg["rest"] = [float(b[0] - a[0]), float(b[1] - a[1])]
                cfg["max_px"] = 1.0
                self.tr, self.step, self.note = Tracker(cfg), 3, ""

    def full(self):
        """The pouch is pulled all the way back now."""
        if self.step != 3:
            return
        tr, cfg = self.tr, self.cfg
        if tr.fork is None or tr.pouch is None:
            self.note = "看不到贴纸，手不要挡住它"
            return
        d = tr.fork + np.array(cfg["rest"]) - tr.pouch
        if np.linalg.norm(d) < 60:
            self.note = "拉得太短，请拉满一点，或把摄像头靠近"
        elif d[0] <= 0:
            self.note = "要往画面左边拉。请按「左右翻转」再设定一次"
        else:
            cfg["max_px"] = float(np.linalg.norm(d))
            with open(CONFIG, "w", encoding="utf-8") as fh:
                json.dump(cfg, fh, indent=1)
            self.tr, self.step, self.note = Tracker(cfg), 4, ""
            self.tr.cool = time.perf_counter() + 1.5        # letting go after the setup is not a shot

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
        self.last, self.frame = now, frame
        tr, cfg = self.tr, self.cfg
        if self.ok and self.step == 3:
            hsv = cv2.cvtColor(cv2.GaussianBlur(frame, (5, 5), 0), cv2.COLOR_BGR2HSV)
            tr.fork = Tracker.find(hsv, cfg["fork_hsv"], tr.fork)
            tr.pouch = Tracker.find(hsv, cfg["pouch_hsv"])
        elif self.ok and self.step == 4:
            for kind, x, y in tr.update(frame, now):
                self.send("%s %.4f %.4f" % (kind, x, y))
                if kind == "fire":
                    self.flash = now
            if now - self.hello > 0.4:
                self.send("hi 0 0")
                self.hello = now

    def sees(self):
        return self.tr is not None and self.tr.fork is not None and (self.tr.pouch is not None or self.tr.pulling)

    def power(self):
        return int(round(100 * min(1, np.linalg.norm(self.tr.smooth)))) if self.step == 4 and self.tr.pulling else 0

    def picture(self):
        """The camera picture with rings round the markers."""
        show, tr = self.frame.copy(), self.tr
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
    alive, watching, sent = time.perf_counter(), True, 0.0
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
        if watching and now - sent > 0.038:
            sent = now
            show = s.picture()
            jpg = None
            for q in (75, 50, 25):
                jpg = cv2.imencode(".jpg", show, [cv2.IMWRITE_JPEG_QUALITY, q])[1].tobytes()
                if len(jpg) < 60000:
                    break
            if len(jpg) < 60000:
                out.sendto(b"I" + jpg, ("127.0.0.1", VIEW_PORT))
            state(step=s.step, note=s.note, cam=s.cfg["camera"] + 1, ok=bool(s.ok), sees=bool(s.sees()),
                  power=s.power(), fired=bool(now - s.flash < 0.8), fps=round(s.fps))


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
            1: "第 1 步：弹弓放松不要拉，点击【弹弓架】上的贴纸",
            2: "第 2 步：保持放松，点击【皮兜】上的贴纸",
            3: "第 3 步：把皮兜往后拉到最满，拉着不放，按【空格】",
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
            lines.append(("弹弓要往画面左边拉。方向反了就按 F", white))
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
