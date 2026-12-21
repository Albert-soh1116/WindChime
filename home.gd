extends RefCounted
## The home page: calligraphy title and buttons on the left, the wind chime on the right.
## The four rounds' scenery takes turns behind it.

const SCENE_SECONDS := 11.0      # how long each scenery stays
const C_RED := Color("8f2f22")
const C_SEAL := Color("a8321f")
const C_GOLD := Color("d9b36c")
const C_INK := Color("131c2c")

var game: Node2D
var font_brush := SystemFont.new()
var hover := ""
var help := false
var help_t := 0.0
var scene_i := 0
var scene_t := 0.0
var fade := 0.0                  # 1 = screen covered while the scenery changes
var lift := {}                   # button id -> 0..1, grows while the mouse is on it

func _init(g: Node2D) -> void:
	game = g
	font_brush.font_names = PackedStringArray(["STXingkai", "华文行楷", "KaiTi", "STKaiti", "Kaiti SC", "SimSun"])

func reset() -> void:
	help = false
	hover = ""
	scene_i = 0
	scene_t = 0.0
	fade = 0.0

func show_scene(i: int) -> void:
	scene_i = i
	game._build_level(i, true)
	if game.view != null:
		game.view.snap_camera()

func update(delta: float) -> void:
	if game.setup.open or game.menu.is_open():      # the scenery waits while a page is open
		fade = maxf(0.0, fade - delta / 0.9)
	elif help:
		help_t += delta
		fade = maxf(0.0, fade - delta / 0.9)
		if game.idle_t > game.END_BACK_TO_TITLE:
			help = false
	else:
		scene_t += delta
		if scene_t > SCENE_SECONDS:
			fade = minf(1.0, fade + delta / 0.6)
			if fade >= 1.0:
				scene_t = 0.0
				show_scene((scene_i + 1) % game.LEVELS.size())
		elif scene_t > 0.15:
			fade = maxf(0.0, fade - delta / 0.9)
	for b in buttons():
		var id: String = b[0]
		lift[id] = lerpf(lift.get(id, 0.0), 1.0 if hover == id else 0.0, 1.0 - exp(-14.0 * delta))

func buttons() -> Array:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	return [
		["start", Rect2(64, 566, 236, 66), "拉弓开始" if game.sling_words() else "开始游戏"],
		["levels", Rect2(316, 574, 124, 50), "选择关卡"],
		["help", Rect2(454, 574, 104, 50), "怎么玩"],
		["sling", Rect2(572, 574, 124, 50), "弹弓设定"],
		["settings", Rect2(710, 574, 124, 50), "游戏设置"],
		["prev", Rect2(60, 498, 34, 40), "‹"],
		["next", Rect2(330, 498, 34, 40), "›"],
		["sound", Rect2(1030, 36, 104, 38), "声音：关" if game.muted else "声音：开"],
		["full", Rect2(1146, 36, 92, 38), "退出全屏" if full else "全屏"],
	]

func _at(p: Vector2) -> String:
	if help:
		return ""
	for b in buttons():
		if b[1].grow(4).has_point(p):
			return b[0]
	return ""

func mouse_moved(p: Vector2) -> void:
	if game.setup.open:
		hover = ""
		game.setup.mouse_moved(p)
		return
	var now := _at(p)
	if now != hover and now != "":
		game._play(game.snd["click"], -20.0, 1.3)
	hover = now

func pressed(p: Vector2) -> void:
	if game.setup.open:
		game.setup.pressed(p)
		return
	if help:
		if help_t > 0.3:
			help = false
			game._play(game.snd["click"], -8.0)
			mouse_moved(p)
		return
	match _at(p):
		"start":
			game._advance()
		"levels":
			hover = ""
			game.menu.open_picker(true)
		"help":
			open_help()
		"sling":
			hover = ""
			game.setup.show_page()
		"settings":
			hover = ""
			game.menu.open_settings(true)
		"prev", "next":
			game._play(game.snd["click"], -8.0)
			show_scene(posmod(scene_i + (1 if _at(p) == "next" else -1), game.LEVELS.size()))
			scene_t = 0.2
		"sound":
			game._toggle_sound()
			game._play(game.snd["click"], -8.0)
		"full":
			game._play(game.snd["click"], -8.0)
			game._toggle_fullscreen()

func open_help() -> void:
	help = true
	help_t = 0.0
	hover = ""
	game._play(game.snd["paper"], -8.0)

# ------------------------------------------------------------------ drawing

func _ease(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))

func _column(c: CanvasItem, f: Font, s: String, x: float, y: float, size: int, step: float, col: Color, t := 99.0, gap := 0.1, outline := 0) -> void:
	for i in s.length():
		var a := _ease((t - i * gap) / 0.7)
		if a <= 0.0 or s[i] == " ":
			continue
		var w := f.get_string_size(s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p := Vector2(x - w / 2.0, y + i * step + (1.0 - a) * 14.0)
		if outline > 0:
			c.draw_string_outline(f, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(C_INK, a * 0.35))
		c.draw_string(f, p + Vector2(2, 3), s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_INK, a * 0.75 * col.a))
		c.draw_string(f, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a * col.a))

func _mid(c: CanvasItem, f: Font, s: String, r: Rect2, size: int, col: Color) -> void:
	var y := r.position.y + (r.size.y + f.get_ascent(size) - f.get_descent(size)) / 2.0
	c.draw_string(f, Vector2(r.position.x, y), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, col)

## A plaque with cut-in corners, like an old wooden sign.
func _plaque(c: CanvasItem, r: Rect2, cut: float, fill: Color, line: Color, width := 2.0) -> void:
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x - cut, a.y + cut), Vector2(b.x, a.y + cut),
		Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y),
		Vector2(a.x + cut, b.y - cut), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut), Vector2(a.x + cut, a.y + cut)])
	c.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	c.draw_polyline(pts, line, width, true)

func _seal(c: CanvasItem, p: Vector2, size: float, a: float) -> void:
	c.draw_set_transform(p, -0.04, Vector2.ONE)
	c.draw_rect(Rect2(-size / 2, -size / 2, size, size), Color(C_SEAL, a))
	c.draw_rect(Rect2(-size / 2 + 4, -size / 2 + 4, size - 8, size - 8), Color(game.C_BEIGE, a * 0.85), false, 1.5)
	var h := size / 2 - 7
	for i in 4:      # read from the right column to the left one
		var ch: String = "器语无声"[i]
		_mid(c, game.font_title, ch, Rect2(0.0 if i < 2 else -h, -h if i % 2 == 0 else 0.0, h, h), int(h * 0.92), Color(game.C_BEIGE, a))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw(c: CanvasItem) -> void:
	var W: float = game.W
	var H: float = game.H
	var t: float = game.shown_t
	var ink := Color("07090c")
	var none := Color(ink, 0.0)
	if fade > 0.0:                          # cut to the next place through black
		c.draw_rect(Rect2(0, 0, W, H), Color(ink, _ease(fade)))
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(760, 0), Vector2(760, H), Vector2(0, H)]), PackedColorArray([Color(ink, 0.35), none, none, Color(ink, 0.9)]))
	c.draw_polygon(PackedVector2Array([Vector2(0, H - 330), Vector2(W, H - 330), Vector2(W, H), Vector2(0, H)]), PackedColorArray([none, none, Color(ink, 0.7), Color(ink, 0.85)]))
	var a0 := _ease((t - 0.1) / 0.8)
	c.draw_line(Vector2(66, 292), Vector2(66 + 46 * a0, 292), Color(C_GOLD, a0), 2.0)
	c.draw_string_outline(game.font_title, Vector2(126, 300), game.GAME_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 10, Color(ink, 0.7 * a0))
	c.draw_string(game.font_title, Vector2(126, 300), game.GAME_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(C_GOLD, a0))
	# title, one brush character after the other
	var title: String = game.GAME_TITLE
	var x := 56.0
	for i in title.length():
		var a := _ease((t - 0.25 - i * 0.16) / 0.7)
		var w := font_brush.get_string_size(title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 148).x
		c.draw_string_outline(font_brush, Vector2(x, 446 + (1.0 - a) * 14.0), title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 148, 14, Color(ink, 0.35 * a))
		c.draw_string(font_brush, Vector2(x, 446 + (1.0 - a) * 14.0), title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 148, Color("f4ead6", a))
		x += w * 0.97
	_seal(c, Vector2(x + 46, 404), 62.0 + 26.0 * (1.0 - _ease((t - 1.2) / 0.25)), _ease((t - 1.2) / 0.25))

	var ba := _ease((t - 0.6) / 0.6)
	for b in buttons():
		var id: String = b[0]
		var r: Rect2 = b[1]
		var k: float = lift.get(id, 0.0)
		if id == "start":
			var pulse := 0.5 + 0.5 * sin(t * 2.6)
			r = r.grow(k * 4.0)
			_plaque(c, r.grow(4.0 + pulse * 5.0), 11, Color(C_GOLD, 0.0), Color(C_GOLD, ba * (0.5 - 0.35 * pulse)), 1.3)
			_plaque(c, r, 9, Color(Color("efe4cb").lightened(k * 0.3), ba), Color(C_GOLD, ba), 1.5)
			_mid(c, game.font_title, b[2], r, 36, Color(Color("1a1410"), ba))
		elif id in ["prev", "next"]:
			_mid(c, game.font_ui, b[2], r, 34, Color(C_GOLD.lerp(Color.WHITE, k), ba))
		else:
			_plaque(c, r, 6, Color(ink.lerp(Color("efe4cb"), k), ba * lerpf(0.5, 0.92, k)), Color(C_GOLD, ba * 0.55), 1.2)
			if id == "sling":      # green lamp = slingshot connected
				c.draw_circle(r.position + Vector2(r.size.x - 4, 4), 7.0, Color(ink, ba))
				c.draw_circle(r.position + Vector2(r.size.x - 4, 4), 5.0, Color("7fd27a" if game.setup.connected() else "8a8f99", ba))
			var big: bool = id in ["help", "sling", "levels", "settings"]
			_mid(c, game.font_title if big else game.font_ui, b[2], r, 24 if big else 17, Color(Color("f1e7d2").lerp(ink, k), ba))
	# the five places
	var name_: String = game.LEVELS[scene_i]["title"].get_slice(" · ", 1)
	_mid(c, game.font_title, name_, Rect2(94, 498, 236, 40), 29, Color(Color("f1e7d2"), ba))
	var n: int = game.LEVELS.size()
	for i in n:
		var seg := Rect2(66 + i * 60, 546, 50, 3)
		c.draw_rect(seg, Color(Color("f1e7d2"), 0.25 * ba))
		if i == scene_i:
			c.draw_rect(Rect2(seg.position, Vector2(50.0 * clampf(scene_t / SCENE_SECONDS, 0.0, 1.0), 3)), Color(C_GOLD, ba))
	if help:
		_draw_help(c)

func _draw_help(c: CanvasItem) -> void:
	var W: float = game.W
	var a := _ease(help_t / 0.3)
	var ink: Color = game.C_BLUE
	var sling: bool = game.sling_words()
	c.draw_rect(Rect2(0, 0, W, game.H), Color(C_INK, 0.72 * a))
	var r := Rect2(110, 60 + (1.0 - a) * 20.0, 1060, 600)
	_plaque(c, r, 16, Color(game.C_BEIGE, a), Color(game.C_WOOD, a), 3.0)
	_plaque(c, r.grow(-10), 12, Color(game.C_BEIGE, 0.0), Color(game.C_WOOD, a * 0.5), 1.5)
	_mid(c, game.font_title, "怎么玩", Rect2(r.position + Vector2(0, 22), Vector2(r.size.x, 60)), 48, Color(ink, a))
	var heads := ["一  往后拉", "二  瞄准", "三  松手"]
	var texts := [
		"捏住弹弓的皮兜，往后拉。\n拉得越长，飞得越远。\n皮兜里不用放珠子。" if sling else "按住鼠标或屏幕，往左下方拉。拉得越长，飞得越远。",
		"皮兜往下拉，就射得高。\n跟着光点瞄准风铃。\n金点顺风，蓝点逆风。" if sling else "跟着虚线瞄准风铃。右下角小图可以看远近。",
		"手一放，铜珠就飞出去。\n敲响全部风铃就过关。\n不想射？慢慢放回原位。" if sling else "铜珠飞出去，敲响风铃就过关。不想射？放回原位再松手。"]
	for i in 3:
		var card := Rect2(r.position + Vector2(40 + i * 333, 100), Vector2(314, 330))
		c.draw_rect(card, Color(1, 1, 1, 0.28 * a))
		c.draw_rect(card, Color(game.C_WOOD, 0.6 * a), false, 1.5)
		_picture(c, i, Rect2(card.position + Vector2(12, 12), Vector2(290, 160)), a)
		_mid(c, game.font_title, heads[i], Rect2(card.position + Vector2(0, 180), Vector2(314, 44)), 32, Color(C_RED, a))
		var y := card.position.y + 252
		for l in game._wrap(texts[i], 270.0, 20):
			c.draw_string(game.font_ui, Vector2(card.position.x + 22, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, a))
			y += 29
	# stars for each bead
	var n: int = game.BALLS_PER_LEVEL
	var cw := 960.0 / (n + 1)
	var y0 := r.position.y + 466
	_mid(c, game.font_title, "铜珠 = 铃数 + %d" % (n - 1), Rect2(r.position.x + 50, y0 - 20, cw, 40), 28 if n <= 3 else 19, Color(ink, a))
	for i in n:      # works for any BALLS_PER_LEVEL: a round gives 3 stars at most
		var x := r.position.x + 50 + cw * (i + 1)
		c.draw_string(game.font_ui, Vector2(x + 10, y0 + 8), "全中" if i == 0 else "失手 %d 次" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, a))
		c.draw_string(game.font_ui, Vector2(x + 128, y0 + 9), "★".repeat(clampi(n - i, 1, 3)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(C_SEAL, a))
	var gifts := PackedStringArray()
	for p in game.PRIZES:
		if p[0] > 0:
			gifts.append("%d★ %s" % [p[0], p[1]])
	_mid(c, game.font_ui, "集星换礼：" + "　·　".join(gifts), Rect2(r.position.x, y0 + 26, r.size.x, 40), 21, Color(ink, a))
	_mid(c, game.font_ui, "— " + ("拉一下弹弓" if sling else "点击任意处") + "返回 —", Rect2(r.position.x, y0 + 74, r.size.x, 36), 19, Color(game.C_DARK, a * (0.6 + 0.4 * sin(help_t * 3.0))))

## Little moving pictures for the three steps.
func _picture(c: CanvasItem, i: int, r: Rect2, a: float) -> void:
	c.draw_rect(r, Color(game.C_BLUE, 0.9 * a))
	var wood := Color("a9713f", a)
	var line := Color(game.C_WARM, a)
	var loop := fmod(help_t, 2.6) / 2.6
	if i < 2:
		var s := r.position + Vector2(150 if i == 0 else 84, 70)
		var k := _ease(loop * 1.8) if i == 0 else 1.0
		var bead := s + (Vector2(-78, 46) if i == 0 else Vector2(-40, 34)) * k
		c.draw_line(s + Vector2(14, -8), bead, Color("5d3420", a), 5.0, true)
		c.draw_line(s + Vector2(0, 80), s + Vector2(0, 32), wood, 11.0, true)
		c.draw_line(s + Vector2(0, 34), s + Vector2(-17, -8), wood, 9.0, true)
		c.draw_line(s + Vector2(0, 34), s + Vector2(17, -8), wood, 9.0, true)
		c.draw_circle(s + Vector2(0, 34), 6.0, wood)
		if game.sling_words():      # the real slingshot has an empty leather pouch
			var d := (bead - s).normalized()
			var n := d.orthogonal()
			c.draw_line(s + Vector2(-17, -8), bead - n * 8.0, Color("5d3420", a), 5.0, true)
			c.draw_colored_polygon(PackedVector2Array([bead - n * 15.0 - d * 5.0, bead + n * 15.0 - d * 5.0, bead + n * 11.0 + d * 10.0, bead - n * 11.0 + d * 10.0]), Color("c27a45", a))
			c.draw_line(bead - n * 11.0 + d * 10.0, bead + n * 11.0 + d * 10.0, Color("e9b27c", a), 2.5, true)
		else:
			game.Ball.paint(c, bead)
			c.draw_line(s + Vector2(-17, -8), bead + Vector2(0, -8), Color("5d3420", a), 5.0, true)
		if i == 0:
			var p := r.position + Vector2(78, 40)      # arrow: pull this way
			var d := Vector2(-44, 26) * (0.75 + 0.25 * k)
			c.draw_line(p - d * 0.5, p + d, line, 4.0, true)
			c.draw_colored_polygon(PackedVector2Array([p + d * 1.35, p + d + d.orthogonal() * 0.25, p + d - d.orthogonal() * 0.25]), line)
		else:
			for n in 8:
				var u := (n + 1) * 0.105
				var q := s + Vector2(200 * u, -95 * u + 78 * u * u)
				c.draw_circle(q, 5.5 - n * 0.35, Color(line, a * (0.45 + 0.55 * maxf(0.0, sin((loop * 8.0 - n) * 0.8)))))
	else:
		var b := r.position + Vector2(190, 44)
		var hit := clampf((loop - 0.42) / 0.58, 0.0, 1.0)
		var swing := sin(hit * 16.0) * 0.28 * (1.0 - hit) if loop > 0.42 else 0.0
		if loop > 0.42:
			for n in 2:
				c.draw_arc(b + Vector2(0, 40), 34 + hit * (60 - n * 22), 0, TAU, 40, Color(line, a * (1.0 - hit) * 0.8), 2.5, true)
		var from := r.position + Vector2(20, 146)
		var bead := from.lerp(b + Vector2(-34, 48), loop / 0.42) + Vector2(0, -60 * sin(PI * loop / 0.42)) if loop < 0.42 \
			else b + Vector2(-34 - 70 * hit, 48 + 160 * hit * hit)
		if bead.y < r.end.y - 14:
			game.Ball.paint(c, bead)
		c.draw_set_transform(b + Vector2(0, -44), swing, Vector2.ONE)
		c.draw_line(Vector2.ZERO, Vector2(0, 52), Color(C_SEAL.lightened(0.2), a), 3.0, true)
		var gold := Color("c9973f", a)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-10, 52), Vector2(10, 52), Vector2(19, 70), Vector2(23, 96), Vector2(30, 106), Vector2(-30, 106), Vector2(-23, 96), Vector2(-19, 70)]), gold)
		c.draw_line(Vector2(-22, 94), Vector2(22, 94), Color("7c5a22", a), 2.5)
		c.draw_circle(Vector2(0, 112), 5.0, gold)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
