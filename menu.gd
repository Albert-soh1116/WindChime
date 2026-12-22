extends RefCounted
## The "退出" button in every act, the pause panel behind it, the level picker and the settings page (游戏设置).
## The picker and the settings open from the home page or from the pause panel.

const GOLD := Color("d9b36c")
const PALE := Color("f1e7d2")
const PAPER := Color("efe4cb")
const INK := Color("07090c")
const DARK_TEXT := Color("1a1410")

const CARD_W := 216.0
const CARD_H := 430.0
const CARD_GAP := 16.0
const THUMB := Vector2(200, 240)

var game: Node2D
var panel := ""             # "" = nothing open, "pause" = pause panel, "pick" = level picker, "set" = settings
var from_title := false     # the picker was opened from the home page
var t := 0.0                # seconds since the panel opened
var hover := ""
var hover_t := 0.0          # how long the mouse has stayed on the same card
var lift := {}              # button id -> 0..1, grows while the mouse is on it
var thumbs: Array = []      # one picture per act, made with --thumbs (see main.gd)
var light_test := 0.0       # "试灯": the light runs through all its colours

func _init(g: Node2D) -> void:
	game = g
	for i in game.LEVELS.size():
		var path := "res://art/levels/l%d.jpg" % (i + 1)
		thumbs.append(load(path) if ResourceLoader.exists(path) else null)

func is_open() -> bool:
	return panel != ""

## The small "退出" button shows in every act: chapter card, playing and the result.
func shows_exit() -> bool:
	return panel == "" and game.state in [game.S.INTRO, game.S.PLAY, game.S.RESULT]

func exit_rect() -> Rect2:
	return Rect2(game.W - 132, 16, 112, 42)

# ------------------------------------------------------------------ open and close

func open_pause() -> void:
	panel = "pause"
	_opened()
	game.aiming = false            # a half pulled shot is dropped, the bead stays
	game.pull = Vector2.ZERO
	game.get_tree().paused = true   # the bead, the bells and the wind stand still
	game._play(game.snd["paper"], -8.0)

func open_picker(title: bool) -> void:
	panel = "pick"
	from_title = title
	_opened()
	game._play(game.snd["paper"], -8.0)

func open_settings(title: bool) -> void:
	panel = "set"
	from_title = title
	_opened()
	game._play(game.snd["paper"], -8.0)

func _opened() -> void:
	t = 0.0
	hover = ""
	hover_t = 0.0

## Closes everything and lets the game run on.
func close() -> void:
	if panel != "":
		game._play(game.snd["click"], -8.0)
	panel = ""
	hover = ""
	game.get_tree().paused = false

## Esc: one step back.
func back() -> void:
	if panel in ["pick", "set"] and not from_title:
		panel = "pause"
		_opened()
		game._play(game.snd["click"], -8.0)
	else:
		close()

# ------------------------------------------------------------------ buttons

func buttons() -> Array:
	var W: float = game.W
	var out := []
	match panel:
		"pause":
			var x := W / 2 - 160
			out.append(["resume", Rect2(x, 284, 320, 58), "继续游戏"])
			out.append(["restart", Rect2(x, 352, 320, 52), "重新这一关"])
			out.append(["pick", Rect2(x, 412, 320, 52), "选择关卡"])
			out.append(["set", Rect2(x, 472, 320, 52), "游戏设置"])
			out.append(["home", Rect2(x, 532, 320, 52), "回到主页"])
		"set":
			var x := set_box().position.x + 196
			var o = game.opt
			var rows := [
				[190, [["c_mouse", "鼠标", o.control == "mouse"], ["c_sling", "真弹弓", o.control == "sling"], ["c_hand", "手势", o.control == "hand"]]],
				[290, [["v_first", "第一视角", o.first_person], ["v_side", "侧面", not o.first_person]]],
				[350, [["f_on", "开", o.follow], ["f_off", "关", not o.follow]]],
				[410, [["p_on", "开", o.parallax], ["p_off", "关", not o.parallax]]],
				[470, [["l_on", "开", o.rgb], ["l_off", "关", not o.rgb]]],
				[552, [["s_on", "开", o.voice], ["s_off", "关", not o.voice]]],
			]
			for row in rows:
				var cx := x
				for chip in row[1]:
					var w := 128.0 if chip[1].length() > 2 else 96.0
					out.append([chip[0], Rect2(cx, row[0], w, 44), chip[1], chip[2]])
					cx += w + 10.0
			var right := set_box().end.x - 300
			if o.rgb:
				out.append(["l_test", Rect2(x + 222, 470, 96, 44), "试灯"])
			if o.control == "hand":
				out.append(["k_color", Rect2(right, 412, 142, 40), "认彩色东西", o.hand_kind == "color"])
				out.append(["k_skin", Rect2(right + 150, 412, 126, 40), "认皮肤", o.hand_kind == "skin"])
				out.append(["hand_calib", Rect2(right, 460, 142, 40), "校准颜色"])
				out.append(["hand_cam", Rect2(right + 150, 460, 126, 40), "换摄像头"])
			elif o.control == "sling" and from_title:
				out.append(["sling_page", Rect2(right + 14, 412, 262, 40), "打开弹弓设定页"])
			out.append(["back", Rect2(W / 2 - 90, 610, 180, 46), "返回"])
		"pick":
			var n: int = game.LEVELS.size()
			var x0 := (W - (n * CARD_W + (n - 1) * CARD_GAP)) / 2.0
			for i in n:
				out.append(["L%d" % i, Rect2(x0 + i * (CARD_W + CARD_GAP), 150, CARD_W, CARD_H), ""])
			out.append(["back", Rect2(W / 2 - 90, 616, 180, 50), "返回"])
		"":
			if shows_exit():
				out.append(["exit", exit_rect(), "退出"])
	return out

func _at(p: Vector2) -> String:
	for b in buttons():
		if b[1].grow(4).has_point(p):
			return b[0]
	return ""

func mouse_moved(p: Vector2) -> void:
	var now := _at(p)
	if now != hover:
		hover_t = 0.0
		if now != "":
			game._play(game.snd["click"], -20.0, 1.3)
	hover = now

## Returns true when the click was used here.
func pressed(p: Vector2) -> bool:
	var id := _at(p)
	if panel == "":
		if id == "exit":
			open_pause()
			return true
		return false
	if panel == "pause" and t < 0.15:     # the click that opened it
		return true
	match id:
		"resume":
			close()
		"restart":
			game.restart_level()
		"pick":
			panel = "pick"
			from_title = false
			_opened()
			game._play(game.snd["paper"], -8.0)
		"set":
			open_settings(false)
		"c_mouse", "c_sling", "c_hand":
			game.use_control({"c_mouse": "mouse", "c_sling": "sling", "c_hand": "hand"}[id])
			game._play(game.snd["click"], -8.0)
		"v_first", "v_side", "f_on", "f_off", "p_on", "p_off":
			var o = game.opt
			match id:
				"v_first", "v_side":
					o.first_person = id == "v_first"
				"f_on", "f_off":
					o.follow = id == "f_on"
				_:
					o.parallax = id == "p_on"
			if game.view != null:
				game.view.first_person = o.first_person
				game.view.follow = o.follow
			o.save()
			game._play(game.snd["click"], -8.0)
		"s_on", "s_off":
			game.opt.voice = id == "s_on"
			game.opt.save()
			if not game.opt.voice:
				game.stop_voice()
			game._play(game.snd["click"], -8.0)
		"l_on", "l_off":
			game.use_rgb(id == "l_on")
			game._play(game.snd["click"], -8.0)
		"l_test":
			light_test = 2.4
			game._play(game.snd["stretch"], -10.0)
		"k_color", "k_skin":
			game.opt.hand_kind = "color" if id == "k_color" else "skin"
			game.opt.save()
			game.hand.extra = ["--mode=" + game.opt.hand_kind]
			game.hand.send("mode " + game.opt.hand_kind)
			game._play(game.snd["click"], -8.0)
		"hand_calib":
			game.hand.send("calib")
			game._play(game.snd["click"], -8.0)
		"hand_cam":
			game.hand.send("next")
			game._play(game.snd["click"], -8.0)
		"sling_page":
			close()
			game.setup.show_page()
		"home":
			close()
			game._to_title()
		"back":
			back()
		_:
			if id.begins_with("L"):
				game.play_level(int(id.substr(1)))
	return true

# ------------------------------------------------------------------ every frame

func update(delta: float) -> void:
	t += delta
	hover_t += delta
	for b in buttons():
		var id: String = b[0]
		lift[id] = lerpf(lift.get(id, 0.0), 1.0 if hover == id else 0.0, 1.0 - exp(-14.0 * delta))
	light_test = maxf(0.0, light_test - delta)
	if panel == "set" and from_title and game.idle_t > game.END_BACK_TO_TITLE:
		close()
	if panel == "pick" and from_title:
		# on the home page the place behind the cards follows the card under the mouse
		if hover.begins_with("L") and hover_t > 0.35 and game.home.scene_i != int(hover.substr(1)):
			game.home.show_scene(int(hover.substr(1)))
		if game.idle_t > game.END_BACK_TO_TITLE:      # nobody there: back to the turning home page
			close()

# ------------------------------------------------------------------ drawing

func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))

func draw(c: CanvasItem) -> void:
	var home = game.home
	for b in buttons():
		if b[0] == "exit":
			var r: Rect2 = b[1]
			var k: float = lift.get("exit", 0.0)
			home._plaque(c, r, 6, Color(INK.lerp(PAPER, k), lerpf(0.55, 0.95, k)), Color(GOLD, 0.8), 1.3)
			# a small door with an arrow going out
			var d := r.position + Vector2(20, 11)
			var col := Color(PALE.lerp(INK, k))
			c.draw_polyline(PackedVector2Array([d + Vector2(10, 4), d + Vector2(10, 0), d, d + Vector2(0, 20), d + Vector2(10, 20), d + Vector2(10, 16)]), col, 2.0, true)
			c.draw_line(d + Vector2(6, 10), d + Vector2(20, 10), col, 2.0, true)
			c.draw_colored_polygon(PackedVector2Array([d + Vector2(23, 10), d + Vector2(17, 5), d + Vector2(17, 15)]), col)
			home._mid(c, game.font_title, b[2], Rect2(r.position + Vector2(40, 0), Vector2(r.size.x - 50, r.size.y)), 22, col)
	if panel == "pause":
		_draw_pause(c)
	elif panel == "pick":
		_draw_picker(c)
	elif panel == "set":
		_draw_settings(c)

func _draw_pause(c: CanvasItem) -> void:
	var home = game.home
	var W: float = game.W
	var a := _ease(t / 0.25)
	c.draw_rect(Rect2(0, 0, W, game.H), Color(INK, 0.62 * a))
	var r := Rect2(W / 2 - 220, 120 + (1.0 - a) * 16.0, 440, 490)
	home._plaque(c, r, 16, Color(Color("0d1117"), 0.94 * a), Color(GOLD, 0.75 * a), 2.0)
	home._plaque(c, r.grow(-9), 12, Color(0, 0, 0, 0), Color(GOLD, 0.3 * a), 1.0)
	home._mid(c, home.font_brush, "暂 停", Rect2(r.position.x, r.position.y + 26, r.size.x, 80), 64, Color(PALE, a))
	home._mid(c, game.font_title, game.LEVELS[game.level]["title"], Rect2(r.position.x, r.position.y + 104, r.size.x, 34), 22, Color(GOLD, a))
	for b in buttons():
		var id: String = b[0]
		var br: Rect2 = b[1]
		br.position.y += (1.0 - a) * 16.0
		var k: float = lift.get(id, 0.0)
		if id == "resume":
			home._plaque(c, br.grow(k * 3.0), 9, Color(PAPER.lightened(k * 0.3), a), Color(GOLD, a), 1.5)
			home._mid(c, game.font_title, b[2], br, 30, Color(DARK_TEXT, a))
		else:
			home._plaque(c, br, 7, Color(INK.lerp(PAPER, k), a * lerpf(0.55, 0.95, k)), Color(GOLD, a * 0.55), 1.2)
			home._mid(c, game.font_title, b[2], br, 26, Color(PALE.lerp(INK, k), a))
	home._mid(c, game.font_ui, "按 Esc 也可以继续", Rect2(r.position.x, r.end.y + 14, r.size.x, 30), 16, Color(PALE, 0.55 * a))

func _draw_picker(c: CanvasItem) -> void:
	var home = game.home
	var W: float = game.W
	var a := _ease(t / 0.3)
	c.draw_rect(Rect2(0, 0, W, game.H), Color(INK, (0.72 if from_title else 0.82) * a))
	home._mid(c, home.font_brush, "选择关卡", Rect2(0, 40, W, 80), 60, Color(PALE, a))
	c.draw_line(Vector2(W / 2 - 150, 124), Vector2(W / 2 + 150, 124), Color(GOLD, 0.5 * a), 1.2)
	for b in buttons():
		var id: String = b[0]
		var r: Rect2 = b[1]
		var k: float = lift.get(id, 0.0)
		if id == "back":
			home._plaque(c, r, 7, Color(INK.lerp(PAPER, k), a * lerpf(0.55, 0.95, k)), Color(GOLD, a * 0.55), 1.2)
			home._mid(c, game.font_title, b[2], r, 26, Color(PALE.lerp(INK, k), a))
			continue
		var i := int(id.substr(1))
		var show := _ease((t - 0.05 - i * 0.06) / 0.35)      # the cards come in one after the other
		r.position.y += (1.0 - show) * 24.0 - k * 8.0
		_card(c, i, r, a * show, k)

func _card(c: CanvasItem, i: int, r: Rect2, a: float, k: float) -> void:
	var home = game.home
	var L: Dictionary = game.LEVELS[i]
	home._plaque(c, r, 10, Color(Color("0d1117"), 0.92 * a), Color(GOLD, a * lerpf(0.45, 1.0, k)), lerpf(1.2, 2.2, k))
	var pic := Rect2(r.position + Vector2(8, 8), THUMB)
	var tex: Texture2D = thumbs[i]
	if tex != null:
		# a tall slice out of the wide picture, around the wind chime
		var ts := tex.get_size()
		var w := ts.y * THUMB.x / THUMB.y
		var x := clampf(ts.x * 0.64 - w / 2.0, 0.0, ts.x - w)
		c.draw_texture_rect_region(tex, pic, Rect2(x, 0, w, ts.y), Color(1, 1, 1, a).lerp(Color(1.15, 1.1, 1.0, a), k))
	else:
		c.draw_rect(pic, Color(Color("25385a"), a))
	var none := Color(INK, 0.0)
	var dark := Color(INK, 0.85 * a)
	c.draw_polygon(PackedVector2Array([pic.position + Vector2(0, pic.size.y - 90), pic.position + Vector2(pic.size.x, pic.size.y - 90), pic.end, pic.position + Vector2(0, pic.size.y)]), PackedColorArray([none, none, dark, dark]))
	c.draw_rect(pic, Color(GOLD, 0.35 * a), false, 1.0)
	var title: String = L["title"]
	home._mid(c, game.font_title, title.get_slice(" · ", 0), Rect2(pic.position.x, pic.end.y - 78, pic.size.x, 28), 19, Color(GOLD, a))
	home._mid(c, home.font_brush, title.get_slice(" · ", 1), Rect2(pic.position.x, pic.end.y - 52, pic.size.x, 50), 40, Color(PALE, a))
	# the rule of the act, two short lines
	var y := pic.end.y + 34
	for line in game._wrap(L.get("rule", ""), r.size.x - 24, 16):
		home._mid(c, game.font_ui, line, Rect2(r.position.x, y - 20, r.size.x, 26), 16, Color(PALE, 0.82 * a))
		y += 24
	# best stars so far
	var best: int = game.best[i]
	var stars := ""
	for s in 3:
		stars += "★" if s < best else "☆"
	home._mid(c, game.font_ui, stars, Rect2(r.position.x, r.end.y - 62, r.size.x, 30), 24, Color(GOLD if best > 0 else PALE, a * (1.0 if best > 0 else 0.4)))
	var word := "最好成绩" if best > 0 else "还没玩过"
	if not from_title and i == game.level:
		word = "现在这一关"
	home._mid(c, game.font_ui, word, Rect2(r.position.x, r.end.y - 34, r.size.x, 24), 14, Color(PALE, 0.55 * a))

# ------------------------------------------------------------------ settings page (游戏设置)

func set_box() -> Rect2:
	return Rect2(game.W / 2 - 460, 92, 920, 576)

## One line under a row: what the game sees right now. 1 = found (green), 2 = a problem (red).
func _status() -> Dictionary:
	var o = game.opt
	var out := {}
	match o.control:
		"mouse":
			out["c"] = ["用鼠标按住、往后拉、放开就发射。", 0]
		"sling":
			if game.setup.connected():
				out["c"] = ["✓ 已检测到弹弓：摄像头正在看着贴纸", 1]
			elif not game.setup.has_config():
				out["c"] = ["还没设定弹弓：按右边「打开弹弓设定页」" if from_title else "还没设定弹弓：请先回主页按「弹弓设定」", 2]
			elif game.setup.problem != "":
				out["c"] = [game.setup.problem.get_slice("\n", 0), 2]
			else:
				out["c"] = ["正在打开摄像头……", 0]
		"hand":
			var h = game.hand
			if h.problem != "":
				out["c"] = [h.problem, 2]
			elif not h.alive():
				out["c"] = ["正在打开摄像头和手势程序……（第一次要几秒）", 0]
			elif not h.info.get("ok", false):
				out["c"] = ["摄像头没有画面：按「换摄像头」", 2]
			elif float(h.info.get("calib", -1)) >= 0.0:
				var what := "那个彩色东西" if o.hand_kind == "color" else "张开的手掌"
				out["c"] = ["把%s放进画面中间的黄框，盖满它……%d" % [what, int(h.info["calib"]) + 1], 0]
			elif h.info.get("calib_note", "") == "fail" and not h.info.get("hand", false):
				out["c"] = ["校准没成功：黄框里要放满%s，再按一次「校准颜色」" % ("颜色鲜艳的东西" if o.hand_kind == "color" else "手掌"), 2]
			elif h.info.get("mode", o.hand_kind) == "color" and not h.info.get("calibrated", false):
				out["c"] = ["拿一个颜色鲜艳的东西（绿瓶盖、红球、荧光胶带），按右边「校准颜色」", 0]
			elif h.info.get("holding", false):
				out["c"] = ["✓ 拉住了：停住不动 1 秒就发射（或往右一甩）", 1]
			elif h.info.get("ready", false):
				out["c"] = ["✓ 抓住了：往左后方拉", 1]
			elif h.info.get("hand", false):
				out["c"] = ["✓ 看到了：先停住不动一下 = 抓住", 1]
			elif h.info.get("dark", false):
				out["c"] = ["画面太暗，认不到：开灯，或面向光", 2]
			elif o.hand_kind == "color":
				out["c"] = ["看不到那个颜色：拿到镜头前，或再校准一次", 0]
			elif not h.info.get("calibrated", false) and not h.info.get("face", false):
				out["c"] = ["看不到你的脸：先按右边「校准颜色」，认手会准很多", 0]
			else:
				out["c"] = ["把手举到镜头前挥一挥（手动一下才认得到）", 0]
	if not o.rgb:
		out["l"] = ["关着。插上 Arduino 灯条后，按「开」。", 0]
	else:
		var r = game.rgb
		if r.problem != "":
			out["l"] = [r.problem, 2]
		elif str(r.info.get("error", "")) != "":
			out["l"] = [str(r.info["error"]), 2]
		elif r.alive() and r.info.get("found", false):
			out["l"] = ["✓ RGB 灯已连接（%s）" % r.info.get("port", ""), 1]
		elif not r.alive() or r.info.get("searching", false):
			out["l"] = ["正在找 RGB 灯……", 0]
		else:
			out["l"] = ["找不到 RGB 灯：请用 USB 插上 Arduino（试了 %d 个端口）" % int(r.info.get("ports", 0)), 2]
	return out

func _draw_settings(c: CanvasItem) -> void:
	var home = game.home
	var W: float = game.W
	var a := _ease(t / 0.25)
	var dy := (1.0 - a) * 14.0
	c.draw_rect(Rect2(0, 0, W, game.H), Color(INK, (0.6 if from_title else 0.72) * a))
	var r := set_box()
	r.position.y += dy
	home._plaque(c, r, 16, Color(Color("0d1117"), 0.95 * a), Color(GOLD, 0.75 * a), 2.0)
	home._plaque(c, r.grow(-9), 12, Color(0, 0, 0, 0), Color(GOLD, 0.3 * a), 1.0)
	home._mid(c, home.font_brush, "游戏设置", Rect2(r.position.x, r.position.y + 14, r.size.x, 70), 52, Color(PALE, a))
	var lx := r.position.x + 40
	var tx := lx + 156
	for n in [[190, "操作方式"], [290, "画面视角"], [350, "运镜跟球"], [410, "鼠标互动"], [470, "RGB 灯"], [552, "兔子讲解"]]:
		c.draw_string(game.font_title, Vector2(lx, n[0] + 31 + dy), n[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(GOLD, a))
	var st := _status()
	var cols := [Color(PALE, 0.7 * a), Color(Color("8fe08a"), a), Color(Color("ff9a7a"), a)]
	c.draw_string(game.font_ui, Vector2(tx, 256 + dy), st["c"][0], HORIZONTAL_ALIGNMENT_LEFT, 440, 17, cols[st["c"][1]])
	if game.opt.control == "hand":
		var how := "停住 = 抓住 · 往左后方拉 · 再停住 1 秒（或往右一甩）= 发射" if game.opt.hand_kind == "color" else "握拳或停住 = 抓住 · 往左后方拉 · 张开手或停住 1 秒 = 发射"
		c.draw_string(game.font_ui, Vector2(tx, 278 + dy), how, HORIZONTAL_ALIGNMENT_LEFT, 440, 15, Color(PALE, 0.5 * a))
	c.draw_string(game.font_ui, Vector2(tx, 538 + dy), st["l"][0], HORIZONTAL_ALIGNMENT_LEFT, 440, 17, cols[st["l"][1]])
	c.draw_string(game.font_ui, Vector2(tx + 216, 378 + dy), "铜珠飞的时候镜头跟着它", HORIZONTAL_ALIGNMENT_LEFT, 230, 15, Color(PALE, 0.5 * a))
	c.draw_string(game.font_ui, Vector2(tx + 216, 438 + dy), "画面跟着鼠标，碰到风铃会摇", HORIZONTAL_ALIGNMENT_LEFT, 230, 15, Color(PALE, 0.5 * a))
	c.draw_string(game.font_ui, Vector2(tx + 216, 580 + dy), "每一关开始，小兔子念出玩法", HORIZONTAL_ALIGNMENT_LEFT, 260, 15, Color(PALE, 0.5 * a))
	for b in buttons():
		var id: String = b[0]
		var br: Rect2 = b[1]
		br.position.y += dy
		var k: float = lift.get(id, 0.0)
		if b.size() > 3 and b[3]:            # the chosen one
			home._plaque(c, br, 7, Color(PAPER, a), Color(GOLD, a), 1.5)
			home._mid(c, game.font_title, b[2], br, 23, Color(DARK_TEXT, a))
		else:
			home._plaque(c, br, 7, Color(INK.lerp(PAPER, k * 0.8), a * lerpf(0.55, 0.92, k)), Color(GOLD, a * 0.5), 1.2)
			home._mid(c, game.font_title, b[2], br, 26 if id == "back" else 23, Color(PALE.lerp(INK, k * 0.8), a))
	# right side: the live camera picture of the hand
	var pic := Rect2(r.end.x - 300, 190 + dy, 276, 207)
	c.draw_rect(pic.grow(2), Color(GOLD, 0.45 * a), false, 1.0)
	var tex: Texture2D = game.hand.tex if game.opt.control == "hand" else null
	if tex != null:
		c.draw_texture_rect(tex, pic, false, Color(1, 1, 1, a))
	else:
		c.draw_rect(pic, Color(Color("05070a"), 0.8 * a))
		var words: String = {"mouse": "用鼠标玩\n不需要摄像头", "sling": "真弹弓的摄像头画面\n在「弹弓设定」里看", "hand": "摄像头画面\n马上出来……"}[game.opt.control]
		var y := pic.position.y + 74
		for line in words.split("\n"):
			home._mid(c, game.font_ui, line, Rect2(pic.position.x, y, pic.size.x, 26), 17, Color(PALE, 0.55 * a))
			y += 28
	# the lamp shows the colour of the RGB light right now; pulling (or 试灯) shows the strength
	var lamp := Vector2(r.end.x - 276, 600 + dy)
	var col: Color = game.light
	for i in 4:
		c.draw_circle(lamp, 22.0 - i * 4.0, Color(col, (0.12 + i * 0.2) * a))
	c.draw_arc(lamp, 23.0, 0, TAU, 40, Color(GOLD, 0.5 * a), 1.2, true)
	c.draw_string(game.font_ui, lamp + Vector2(34, -2), "灯的颜色 = 拉弓的力度", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PALE, 0.6 * a))
	c.draw_string(game.font_ui, lamp + Vector2(34, 18), "青 → 黄 → 橙 → 红", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PALE, 0.45 * a))
	var s: float = game.pull_power()
	if s >= 0.0:
		game._power_bar(c, Vector2(pic.position.x + 150, 548 + dy), s, 180.0, false)
