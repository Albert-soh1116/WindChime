"""RGB light -> game. Finds the Arduino with the WindChime_RGB sketch on a USB port and passes on the colours.

The game starts this by itself when 游戏设置 -> RGB 灯 is on, with --game. Godot cannot talk to a USB port,
so the game sends "rgb R G B" to 127.0.0.1:4770 and this program writes "R,G,B" to the Arduino.
Arduino side (WindChime_RGB.ino): 115200 baud, "PING" -> "WINDCHIME_RGB", "R,G,B" -> "OK".
State for the settings page goes to 127.0.0.1:4771. Nothing leaves this computer.
Run it alone (python rgb_light.py) to try the light: it fades cyan -> yellow -> orange -> red.
"""
import json, socket, sys, threading, time

try:
    import serial
    from serial.tools import list_ports
except ImportError:                       # the settings page says what is missing
    serial = None

CMD_PORT = 4770
STATE_PORT = 4771
BAUD = 115200
HELLO = b"WINDCHIME_RGB"
KNOWN = (0x2341, 0x2A03, 0x1A86, 0x0403, 0x10C4)   # Arduino, Arduino.org, CH340, FTDI, CP210x


def ports():
    """USB serial ports, the likely Arduinos first. Bluetooth ports can hang for seconds, so they are skipped."""
    found = [p for p in list_ports.comports() if "bluetooth" not in (p.description or "").lower()]
    return sorted(found, key=lambda p: (p.vid not in KNOWN, p.device))


def try_port(name):
    """Opens one port and waits for the sketch to say hello. Opening an Uno restarts it (about 2 s)."""
    try:
        s = serial.Serial(name, BAUD, timeout=0.1, write_timeout=0.5)
    except (serial.SerialException, OSError, ValueError):
        return None                       # busy (for example the Arduino IDE) or gone
    end = time.perf_counter() + 3.2
    pinged = 0.0
    buf = b""
    while time.perf_counter() < end:
        buf += s.read(64)
        if HELLO in buf:
            s.reset_input_buffer()
            return s
        now = time.perf_counter()
        if now > end - 1.6 and now - pinged > 0.4:    # the hello on start may be missed: ask again
            try:
                s.write(b"PING\n")
            except serial.SerialException:
                break
            pinged = now
    s.close()
    return None


class Light:
    def __init__(self):
        self.port = None
        self.name = ""
        self.want = (0, 0, 0)
        self.sent = None
        self.sent_t = 0.0
        self.searching = False
        self.busy = False
        self.reply = b""
        self.tried = []
        self.lock = threading.Lock()
        self.error = "" if serial else "这台电脑少了 pyserial（pip install pyserial）"

    def search(self):
        """In the background, so the game's colours never wait for it."""
        if self.searching or serial is None:
            return
        self.searching = True

        def run():
            try:
                names = [p.device for p in ports()]
                self.tried = names
                for n in names:
                    s = try_port(n)
                    if s:
                        with self.lock:
                            self.port, self.name, self.sent, self.busy = s, n, None, False
                        return
            finally:
                self.searching = False
        threading.Thread(target=run, daemon=True).start()

    def tick(self, now):
        with self.lock:
            s = self.port
        if s is None:
            return
        try:
            if s.in_waiting:
                self.reply += s.read(s.in_waiting)
            if self.busy and (b"\n" in self.reply or now - self.sent_t > 0.15):
                self.busy = False                           # the sketch answered (or a line was lost): go on
            self.reply = self.reply[-64:] if b"\n" not in self.reply else b""
            if self.busy:
                return                                      # one line at a time: the LEDs block the port while they update
            # a new colour at once; the same colour again every second, else the sketch turns the light off after 5 s
            if self.want == self.sent and now - self.sent_t < 1.0:
                return
            s.write(("%d,%d,%d\n" % self.want).encode())
            self.sent, self.sent_t, self.busy = self.want, now, True
        except (serial.SerialException, OSError):
            self.drop()

    def drop(self):
        with self.lock:
            if self.port:
                try:
                    self.port.close()
                except Exception:
                    pass
            self.port, self.name = None, ""

    def off(self):
        with self.lock:
            s = self.port
        if s:
            try:
                s.write(b"0,0,0\n")
                s.flush()
            except Exception:
                pass
        self.drop()

    def state(self):
        return {"found": self.port is not None, "port": self.name, "searching": self.searching,
                "ports": len(self.tried), "error": self.error}


def run_in_game():
    box = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        box.bind(("127.0.0.1", CMD_PORT))
    except OSError:
        return                                              # already running
    box.settimeout(0.02)
    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    light = Light()
    alive = told = look = time.perf_counter()
    light.search()
    while True:
        try:
            word = box.recv(200).decode("utf-8", "ignore").split()
        except (socket.timeout, ConnectionError, OSError):
            word = []
        now = time.perf_counter()
        if word:
            alive = now
            if word[0] == "rgb" and len(word) == 4:
                try:
                    light.want = tuple(max(0, min(255, int(float(v)))) for v in word[1:])
                except ValueError:
                    pass
            elif word[0] == "quit":
                light.off()
                return
        if now - alive > 6.0:                               # the game was closed
            light.off()
            return
        if light.port is None and now - look > 4.0:         # plugged in later: look again
            look = now
            light.search()
        light.tick(now)
        if now - told > 0.5:
            told = now
            out.sendto(b"S" + json.dumps(light.state()).encode(), ("127.0.0.1", STATE_PORT))


def main():
    if serial is None:
        print("pip install pyserial")
        return
    light = Light()
    print("Looking for the WindChime RGB light ...")
    light.search()
    while light.searching:
        time.sleep(0.1)
    if not light.port:
        print("Not found. Ports tried:", light.tried or "none")
        return
    print("Found on", light.name)
    stops = [(0.0, (0, 255, 255)), (0.4, (255, 255, 0)), (0.7, (255, 140, 0)), (1.0, (255, 0, 0))]
    for k in range(101):
        x = k / 100
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= x <= b:
                f = (x - a) / (b - a)
                light.want = tuple(int(ca[i] + (cb[i] - ca[i]) * f) for i in range(3))
                break
        light.tick(time.perf_counter())
        time.sleep(0.04)
    time.sleep(1.0)
    light.off()
    print("Done.")


if __name__ == "__main__":
    run_in_game() if "--game" in sys.argv else main()
