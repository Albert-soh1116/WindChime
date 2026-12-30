extends RefCounted
## 游戏设置 (game settings). Kept in user://settings.cfg, so the choices stay after the game is closed.

const PATH := "user://settings.cfg"

var control := "mouse"     # how to shoot: "mouse", "sling" (real slingshot + camera) or "hand" (hand tracker + camera)
var hand_sens := "high"    # 手势灵敏度: "low", "mid" or "high" (a small pull is enough), see SENS in hand_camera.py
var hand_side := "right"   # only this hand plays: "left" or "right"
var first_person := true   # true = behind the slingshot, false = from the side
var follow := true         # the camera flies along with the bead
var parallax := true       # the picture moves a little with the mouse, the bells swing when the mouse touches them
var rgb := false           # RGB light on a USB port (camera_sling/rgb_light.py)
var voice := true         # 兔子讲解: the mascot reads each act's tip aloud

func hand_word() -> String:
	return "左手" if hand_side == "left" else "右手"

func load_cfg() -> void:
	var f := ConfigFile.new()
	if f.load(PATH) != OK:
		return
	control = str(f.get_value("game", "control", control))
	if control not in ["mouse", "sling", "hand"]:
		control = "mouse"
	hand_sens = str(f.get_value("game", "hand_sens", hand_sens))
	if hand_sens not in ["low", "mid", "high"]:
		hand_sens = "high"
	hand_side = "left" if str(f.get_value("game", "hand_side", hand_side)) == "left" else "right"
	first_person = bool(f.get_value("game", "first_person", first_person))
	follow = bool(f.get_value("game", "follow", follow))
	parallax = bool(f.get_value("game", "parallax", parallax))
	rgb = bool(f.get_value("game", "rgb", rgb))
	voice = bool(f.get_value("game", "voice", voice))

func save() -> void:
	var f := ConfigFile.new()
	for k in ["control", "hand_sens", "hand_side", "first_person", "follow", "parallax", "rgb", "voice"]:
		f.set_value("game", k, get(k))
	f.save(PATH)
