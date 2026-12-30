extends RefCounted
## The slingshot setup page inside the game: live camera picture, three steps, no mouse needed.
## The camera work is done by camera_sling/sling_camera.py, which runs unseen in the background.
## Everything stays on this computer (127.0.0.1). The camera goes off when the game closes.

const CMD_PORT := 4766
const VIEW_PORT := 4767
const C_RED := Color("8f2f22")
const C_GREEN := Color("4f7a4a")
const STEPS := ["弹弓放松，侧面对着镜头", "横着拉到最满，停 1 秒", "完成，拉拉看"]

var game: Node2D
var view_port := VIEW_PORT       # tests use other ports
var open := false
var pid := -1
var started := 0.0
var t := 0.0
var beat := 0.0
var hover := ""
var out := PacketPeerUDP.new()
var inp := PacketPeerUDP.new()
var info := {}                   # last state from the camera program
var last_info := -99.0
var tex: ImageTexture
var tex_size := Vector2(640, 480)
var mini: ImageTexture           # the small picture while playing
var mini_t := -99.0
var problem := ""
var last_step := 0

func _init(g: Node2D) -> void:
	game = g

func connected() -> bool:
	return game.sling_seen < 1.5 and game.opt.control != "hand"     # the hand tracker sends the same words

func running() -> bool:
	return pid > 0 and t - last_info < 3.0 or connected()

## The slingshot was set up once already (camera_sling/settings.json).
func has_config() -> bool:
	for p in [OS.get_executable_path().get_base_dir().path_join("camera_sling/settings.json"), ProjectSettings.globalize_path("res://camera_sling/settings.json")]:
		if FileAccess.file_exists(p) and "\"v\": 2" in FileAccess.get_file_as_string(p):      # older ones must be set up again
			return true
	return false

## 游戏设置 → 真弹弓: the camera program runs unseen, no page.
func start_quiet() -> void:
	_start()

func show_page() -> void:
	if game.opt.control != "sling":            # the slingshot needs the camera: the hand tracker steps aside
		game.use_control("sling")
	open = true
	hover = ""
	problem = ""
	game._play(game.snd["paper"], -8.0)
	if not connected() or pid > 0:
		_start()

func close_page() -> void:
	open = false
	game._play(game.snd["click"], -8.0)
	if int(info.get("step", 0)) != 4:      # not finished: no reason to keep the camera on
		stop()
	else:
		_send("alive 0")

func stop() -> void:
	_send("quit")
	pid = -1
	info = {}
	tex = null
	mini = null
	mini_t = -99.0
	last_info = -99.0

func _start() -> void:
	if not game.sling_in.is_bound() and game.sling_in.bind(4765, "127.0.0.1") != OK:
		problem = "另一个风铃弹珠游戏还开着，弹弓连在那边。\n请先关掉它，再按「重新连接」"
		return
	if not inp.is_bound():
		inp.bind(view_port, "127.0.0.1", 1 << 21)
		out.connect_to_host("127.0.0.1", CMD_PORT)
	_send("alive 1")
	if pid > 0 and t - last_info < 3.0 and OS.is_process_running(pid):
		return
	started = t
	var script := ProjectSettings.globalize_path("res://camera_sling/sling_camera.py")
	# the exported game brings its own camera program, so that computer needs no Python
	var packed := OS.get_executable_path().get_base_dir().path_join("camera_sling/sling_camera.exe")
	if FileAccess.file_exists(packed):
		pid = OS.create_process(packed, ["--game"])
	elif OS.has_feature("template"):
		pid = -1
	else:
		pid = OS.create_process("python", [script, "--game"])
	if pid <= 0:
		problem = "打不开摄像头程序：游戏旁边的 camera_sling 文件夹不见了" if OS.has_feature("template") else "打不开摄像头程序：这台电脑还没有安装 Python"

func _send(s: String) -> void:
	if out.is_socket_connected():
		out.put_packet(s.to_utf8_buffer())

func update(delta: float) -> void:
	t += delta
	if not inp.is_bound():
		return
	beat += delta
	if beat > 0.5 and pid > 0:
		beat = 0.0
		_send("alive 1" if open else ("alive 2" if game.playing() else "alive 0"))
	var jpg := PackedByteArray()
	while inp.get_available_packet_count() > 0:
		var p := inp.get_packet()
		if p.size() < 2:
			continue
		if p[0] == 73:           # I = picture
			jpg = p.slice(1)
		elif p[0] == 83:         # S = state
			var d: Variant = JSON.parse_string(p.slice(1).get_string_from_utf8())
			if d is Dictionary:
				info = d
				last_info = t
				problem = ""
				if d.has("error"):
					problem = "摄像头程序出错了：" + str(d["error"]).left(120)
					last_info = -99.0
	if not open:
		if jpg.size() > 0 and game.playing():
			var small := Image.new()
			if small.load_jpg_from_buffer(jpg) == OK:
				if mini != null and Vector2i(mini.get_size()) == small.get_size():
					mini.update(small)
				else:
					mini = ImageTexture.create_from_image(small)
				mini_t = t
		return
	if jpg.size() > 0:
		var img := Image.new()
		if img.load_jpg_from_buffer(jpg) == OK:
			tex_size = Vector2(img.get_size())
			if tex != null and Vector2(tex.get_size()) == tex_size:
				tex.update(img)
			else:
				tex = ImageTexture.create_from_image(img)
	if pid > 0 and t - last_info > 3.0 and t - started > 5.0 and problem == "":
		if not OS.is_process_running(pid):
			problem = "摄像头程序停了。请检查摄像头接线，再按「重新连接」" if OS.has_feature("template") else "摄像头程序停了。请确认已安装 Python，并运行过：\npip install opencv-python pillow numpy"
		elif t - started > 20.0:
			problem = "摄像头没有反应。请检查接线，再按「重新连接」"
	if step() != last_step:
		if step() > last_step and step() >= 3:      # found, or finished: a small sound, the player looks at the slingshot
			game._play(game.snd["coin"], -8.0)
		last_step = step()

# ------------------------------------------------------------------ input

func _pic() -> Rect2:
	var box := Rect2(64, 112, 704, 528)
	var k := minf(box.size.x / tex_size.x, box.size.y / tex_size.y)
	return Rect2(box.position + (box.size - tex_size * k) / 2.0, tex_size * k)

func step() -> int:
	return int(info.get("step", 0)) if t - last_info < 3.0 else 0

func buttons() -> Array:
	var b := []
	if step() == 4:
		b.append(["done", Rect2(800, 396, 400, 64), "完成，回主页"])
	elif problem != "":
		b.append(["retry", Rect2(800, 396, 400, 64), "重新连接"])
	b.append_array([
		["flip", Rect2(800, 478, 194, 46), "左右翻转"], ["next", Rect2(1006, 478, 194, 46), "换摄像头"],
		["dark", Rect2(800, 534, 194, 46), "画面暗一点"], ["light", Rect2(1006, 534, 194, 46), "画面亮一点"],
		["reset", Rect2(800, 590, 194, 46), "重新设定"], ["off", Rect2(1006, 590, 194, 46), "关掉摄像头"],
		["close", Rect2(1150, 48, 52, 44), "×"]])
	return b

func _at(p: Vector2) -> String:
	for b in buttons():
		if b[1].grow(3).has_point(p):
			return b[0]
	return ""

func mouse_moved(p: Vector2) -> void:
	hover = _at(p)

func pressed(p: Vector2) -> void:
	var id := _at(p)
	if id != "":
		game._play(game.snd["click"], -8.0)
	match id:
		"close", "done":
			close_page()
		"retry":
			stop()
			problem = ""
			_start()
		"off":
			stop()
			open = false
		"flip", "next", "reset":
			_send(id)
		"dark":
			_send("bright 0")
		"light":
			_send("bright 1")
		"":
			var r := _pic()
			if step() in [1, 2, 3] and r.has_point(p):
				var q := (p - r.position) / r.size * tex_size
				_send("click %d %d" % [int(q.x), int(q.y)])
				game._play(game.snd["tok"], -10.0)

# ------------------------------------------------------------------ drawing

func draw(c: CanvasItem) -> void:
	var h = game.home
	var ink: Color = game.C_BLUE
	var ui: Font = game.font_ui
	c.draw_rect(Rect2(0, 0, game.W, game.H), Color("131c2c", 0.8))
	var r := Rect2(36, 28, 1208, 664)
	h._plaque(c, r, 16, game.C_BEIGE, game.C_WOOD, 3.0)
	h._mid(c, game.font_title, "弹弓设定", Rect2(64, 42, 704, 56), 40, ink)
	# camera picture
	var pic := _pic()
	c.draw_rect(Rect2(64, 112, 704, 528), Color("131c2c"))
	var st := step()
	if tex != null and st > 0:
		c.draw_texture_rect(tex, pic, false)
	if st == 0 or not info.get("ok", true):
		var s := "摄像头打开中，请等几秒……"
		if problem != "":
			s = problem
		elif st > 0:
			s = "没有画面。请检查接线，或按「换摄像头」"
		elif pid <= 0 and connected():
			s = "弹弓已经在另一个摄像头窗口连上了，可以直接玩"
		var y := 360.0
		for l in game._wrap(s, 600.0, 24):
			h._mid(c, ui, l, Rect2(64, y, 704, 40), 24, game.C_WARM)
			y += 38.0
	c.draw_rect(Rect2(64, 112, 704, 528), game.C_WOOD, false, 2.0)
	if st == 3:                      # reminder: sideways, left or right are both fine
		var a := 0.6 + 0.4 * sin(t * 4.0)
		for d in [-1.0, 1.0]:
			var p := Vector2(416 + d * 150, 150)
			c.draw_line(Vector2(416 + d * 95, 150), p, Color(game.C_WARM, a), 6.0, true)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(d * 24, 0), p + Vector2(-d * 2, -14), p + Vector2(-d * 2, 14)]), Color(game.C_WARM, a))
		c.draw_string_outline(ui, Vector2(326, 158), "横着拉满，停住", HORIZONTAL_ALIGNMENT_CENTER, 180, 22, 6, Color("131c2c", 0.8))
		c.draw_string(ui, Vector2(326, 158), "横着拉满，停住", HORIZONTAL_ALIGNMENT_CENTER, 180, 22, game.C_WARM)
	# steps
	var at: int = [0, 1, 1, 2, 3][clampi(st, 0, 4)]
	for i in 3:
		var y := 134.0 + i * 52.0
		var done := at > i + 1 or st == 4
		var now := at == i + 1 and not done
		c.draw_circle(Vector2(818, y), 16.0, C_GREEN if done else (C_RED if now else Color(game.C_WOOD, 0.45)), true, -1.0, true)
		h._mid(c, ui, "✓" if done else str(i + 1), Rect2(802, y - 16, 32, 32), 18, game.C_BEIGE)
		c.draw_string(ui, Vector2(846, y + 8), STEPS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ink, 1.0 if now or done else 0.5))
	# what to do or what is wrong
	var msg := ""
	var bad := false
	match st:
		1:
			var seen: Array = info.get("colours", [])
			if not info.get("auto", true):
				msg = "用鼠标点一下弹弓架。"
			elif seen.is_empty():
				msg = "还看不到鲜艳的颜色。弹弓拿近一点，或把灯开亮。"
			elif seen.size() == 1:
				msg = "看到%s了，还差另一个颜色。" % seen[0]
			else:
				msg = "看到%s了。拿稳 1 秒，不要拉。" % "、".join(seen)
		2: msg = "再点一下橡皮筋（或皮兜上的纸）。"
		3: msg = "认到了：%s。现在拉满，停住 1 秒。" % " + ".join(info.get("colours", []))
		4:
			if not info.get("sees", true):
				msg = "看不到弹弓。检查灯光，或按「重新设定」。"
				bad = true
			else:
				if int(info.get("weak", 0)) > 0 and int(info.get("power", 0)) == 0:
					msg = "只拉了 %d%%，没有射。拉过 70%% 再放手。" % int(info["weak"])
				else:
					msg = "发射！很好！" if info.get("fired", false) else ("拉力 %d%%" % int(info.get("power", 0)) if int(info.get("power", 0)) > 0 else "准备好了！拉一下再放手试试。")
	if str(info.get("note", "")) != "" and st in [1, 2, 3]:
		msg = info["note"]
		bad = true
	var yy := 326.0
	for l in game._wrap(msg, 390.0, 20):
		c.draw_string(ui, Vector2(804, yy), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_RED if bad else ink)
		yy += 27.0
	if st == 4 and not bad:
		c.draw_rect(Rect2(804, 352, 392, 18), Color(game.C_WOOD, 0.35))
		var pw := float(info.get("power", 0)) / 100.0
		c.draw_rect(Rect2(804, 352, 392.0 * pw, 18), C_GREEN if pw >= 0.7 else C_RED)
		c.draw_rect(Rect2(804 + 392.0 * 0.7 - 1, 347, 3, 28), ink)            # from here on it shoots
	if st == 3 and float(info.get("hold", 0.0)) > 0.0:
		c.draw_rect(Rect2(804, 420, 392, 18), Color(game.C_WOOD, 0.35))
		c.draw_rect(Rect2(804, 420, 392.0 * float(info["hold"]), 18), C_GREEN)
	elif st in [1, 2, 3]:
		c.draw_string(ui, Vector2(804, 434), "圈错了？用鼠标先点弹弓架，再点橡皮筋。", HORIZONTAL_ALIGNMENT_LEFT, 396, 17, Color(ink, 0.65))
	for b in buttons():
		var id: String = b[0]
		var on: bool = hover == id
		if id in ["done", "retry"]:
			h._plaque(c, b[1], 8, C_RED.lightened(0.14 if on else 0.0), Color("d9b36c"), 2.5)
			h._mid(c, game.font_title, b[2], b[1], 30, game.C_WARM)
		else:
			h._plaque(c, b[1], 6, Color(ink, 0.92 if on else 0.0), Color(ink, 0.7), 1.5)
			h._mid(c, ui, b[2], b[1], 30 if id == "close" else 20, game.C_WARM if on else ink)
	var foot := "画面只在这台电脑里即时分析，不录影、不上传。关掉游戏，摄像头也会关。"
	if st > 0:
		foot += "　摄像头 %d，每秒 %d 张" % [int(info.get("cam", 1)), int(info.get("fps", 0))]
	h._mid(c, ui, foot, Rect2(64, 648, 1136, 30), 16, Color(game.C_DARK, 0.85))
