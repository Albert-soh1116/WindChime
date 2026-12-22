extends RefCounted
## 游戏设置 (game settings). Kept in user://settings.cfg, so the choices stay after the game is closed.

const PATH := "user://settings.cfg"

var control := "mouse"     # how to shoot: "mouse", "sling" (real slingshot + camera) or "hand" (hand tracker + camera)
var first_person := true   # true = behind the slingshot, false = from the side
var follow := true         # the camera flies along with the bead
var parallax := true       # the picture moves a little with the mouse, the bells swing when the mouse touches them
var rgb := false           # RGB light on a USB port (camera_sling/rgb_light.py)
var voice := true         # 兔子讲解: the mascot reads each act's tip aloud
var hand_kind := "color"   # 手势 finds: "color" = a brightly coloured thing in the hand (easiest), "skin" = the bare hand

func load_cfg() -> void:
	var f := ConfigFile.new()
	if f.load(PATH) != OK:
		return
	control = str(f.get_value("game", "control", control))
	if control not in ["mouse", "sling", "hand"]:
		control = "mouse"
	first_person = bool(f.get_value("game", "first_person", first_person))
	follow = bool(f.get_value("game", "follow", follow))
	parallax = bool(f.get_value("game", "parallax", parallax))
	rgb = bool(f.get_value("game", "rgb", rgb))
	voice = bool(f.get_value("game", "voice", voice))
	hand_kind = "skin" if str(f.get_value("game", "hand_kind", hand_kind)) == "skin" else "color"

func save() -> void:
	var f := ConfigFile.new()
	for k in ["control", "first_person", "follow", "parallax", "rgb", "hand_kind", "voice"]:
		f.set_value("game", k, get(k))
	f.save(PATH)
