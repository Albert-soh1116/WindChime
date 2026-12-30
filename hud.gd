extends RefCounted
## Everything written over the 3D picture while playing: wind gauge, bells, beads, chapter cards, results.

const INK := Color("07090c")
const GOLD := Color("e2bb74")
const PALE := Color("f1e7d2")
const FWD := Color("ffc24a")      # wind from behind
const BACK := Color("6fbcff")     # wind against the bead
const RED := Color("a8321f")

var game: Node2D
var brush: Font
var bars := 0.0          # cinema bars, 0 to 1
var needle := 0.0        # wind gauge, glides to the new wind
var flash := 0.0         # the gauge lights up when the wind turns
var last_wind := 0.0
var mascot_a := 0.0     # the PT mascot slides in for the tip, 0 to 1

func _init(g: Node2D) -> void:
	game = g
	brush = g.home.font_brush

func update(dt: float) -> void:
	var cine: bool = game.state in [game.S.INTRO, game.S.RESULT, game.S.END] or (game.state == game.S.PLAY and game.won)
	bars = lerpf(bars, 1.0 if cine else 0.0, 1.0 - exp(-5.0 * dt))
	needle = lerpf(needle, game.wind, 1.0 - exp(-7.0 * dt))
	flash = maxf(0.0, flash - dt * 1.2)
	if signf(game.wind) != signf(last_wind):
		flash = 1.0
	last_wind = game.wind
	var want: bool = (game.state == game.S.INTRO and game.shown_t > 0.9) or (game.state == game.S.PLAY and game.speaking())
	mascot_a = move_toward(mascot_a, 1.0 if want else 0.0, dt / (0.45 if want else 0.35))

func _text(c: CanvasItem, f: Font, s: String, p: Vector2, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	c.draw_string_outline(f, p, s, align, w, size, 6, Color(INK, col.a * 0.55))
	c.draw_string(f, p, s, align, w, size, col)

func _mid(c: CanvasItem, f: Font, s: String, y: float, size: int, col: Color) -> void:
	_text(c, f, s, Vector2(0, y), size, col, HORIZONTAL_ALIGNMENT_CENTER, game.W)

## Dark that fades out: top to bottom when h > 0.
func _fade(c: CanvasItem, r: Rect2, a: float, b: float, side := false) -> void:
	var x := Color(INK, a)
	var y := Color(INK, b)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([x, y, y, x] if side else [x, x, y, y]))

func draw_bars(c: CanvasItem) -> void:
	if bars > 0.01:
		c.draw_rect(Rect2(0, 0, game.W, 58 * bars), Color.BLACK)
		c.draw_rect(Rect2(0, game.H - 58 * bars, game.W, 58 * bars + 1), Color.BLACK)

# ------------------------------------------------------------------ while playing

func draw_play(c: CanvasItem) -> void:
	var W: float = game.W
	var H: float = game.H
	var a := 1.0 - bars
	if a < 0.02:
		return
	_fade(c, Rect2(0, 0, W, 120), 0.55 * a, 0.0)
	var k := Color(INK, 0.62 * a)
	var o := Color(INK, 0.0)
	c.draw_polygon(PackedVector2Array([Vector2(0, H - 190), Vector2(470, H), Vector2(0, H)]), PackedColorArray([o, o, k]))
	# place and act, bottom left
	var L: Dictionary = game.LEVELS[game.level]
	var act: String = L["title"].get_slice(" · ", 0)
	_text(c, game.font_title, act, Vector2(44, H - 112), 20, Color(GOLD, a))
	_text(c, brush, L["title"].get_slice(" · ", 1), Vector2(42, H - 66), 44, Color(PALE, a))
	c.draw_line(Vector2(44, H - 52), Vector2(252, H - 52), Color(GOLD, 0.55 * a), 1.0)
	for i in game.beads_total():
		var p := Vector2(54 + i * 27, H - 31)
		if i < game.balls_left:
			c.draw_circle(p, 9.0, Color("3a2814", a))
			c.draw_circle(p, 7.6, Color("b98a45", a))
			c.draw_circle(p + Vector2(-2, -2.4), 3.0, Color("ffe6b0", a))
		else:
			c.draw_arc(p, 7.6, 0, TAU, 20, Color(PALE, 0.35 * a), 1.3, true)
	_bells(c, a)
	_wind(c, a)
	_camera(c, a)

## The bells of this act, top right. In the cave they carry their number.
func _bells(c: CanvasItem, a: float) -> void:
	var n: int = game.bells.size()
	var order: bool = game.LEVELS[game.level].get("order", false)
	for i in n:
		var b: Node2D = game.bells[i]
		var p := Vector2(game.W - 186 - (n - 1 - i) * 50, 40)      # left of the 退出 button
		var beat := 0.5 + 0.5 * sin(game.level_t * 4.0)
		var col := Color(GOLD, a) if b.done else (Color(PALE, a * (0.65 + 0.35 * beat)) if b.lit else Color(PALE, 0.28 * a))
		var pts := PackedVector2Array([p + Vector2(-5, -13), p + Vector2(5, -13), p + Vector2(9, -2), p + Vector2(11, 8), p + Vector2(15, 13), p + Vector2(-15, 13), p + Vector2(-11, 8), p + Vector2(-9, -2)])
		if b.done:
			c.draw_circle(p, 24.0, Color(GOLD, 0.13 * a))
			c.draw_colored_polygon(pts, col)
		pts.append(pts[0])
		c.draw_polyline(pts, col, 1.8, true)
		c.draw_circle(p + Vector2(0, 17), 2.6, col)
		if order and not b.done:
			_text(c, game.font_title, "一二三四五六七八"[mini(i, 7)], p + Vector2(-9, 44), 18, col)

## Wind gauge, top left: arrow = now, bar = seconds until it turns, small arrow = what comes next.
func _wind(c: CanvasItem, a: float) -> void:
	var m := Vector2(208, 44)          # top left, so it never covers a bell
	if not game.windy():
		return
	var calm: bool = absf(game.wind) < 5.0
	var col := PALE if calm else (FWD if game.wind > 0.0 else BACK)
	var half := 150.0
	c.draw_line(m - Vector2(half, 0), m + Vector2(half, 0), Color(PALE, 0.3 * a), 1.2, true)
	for k in range(-3, 4):
		c.draw_line(m + Vector2(k * 50, -4), m + Vector2(k * 50, 4), Color(PALE, (0.7 if k == 0 else 0.35) * a), 1.2, true)
	var tip := clampf(needle / 240.0, -1.0, 1.0) * half
	if absf(tip) > 6.0:
		var d := signf(tip)
		c.draw_line(m, m + Vector2(tip - d * 10.0, 0), Color(col, (0.3 + 0.4 * flash) * a), 13.0)
		c.draw_line(m, m + Vector2(tip - d * 10.0, 0), Color(col, a), 4.0)
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(tip + d * 6.0, 0), m + Vector2(tip - d * 12.0, -9), m + Vector2(tip - d * 12.0, 9)]), Color(col, a))
	c.draw_circle(m, 3.5, Color(PALE, a))
	var left: float = game.wind_left()
	var word := "风停" if calm else ("顺风" if game.wind > 0.0 else "逆风")
	if left > 900.0:
		word = "风止" if calm else word
	var size := 30
	var y := m.y + 42
	_text(c, brush, word, Vector2(m.x - 150, y), size, Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, 300)
	if left < 900.0:
		_text(c, game.font_ui, "%d" % ceili(left), Vector2(m.x + 44, y - 2), 20, Color(PALE, 0.9 * a))
		var nx: float = game.wind_next()
		var nc := PALE if absf(nx) < 5.0 else (FWD if nx > 0.0 else BACK)
		var q := Vector2(m.x + 92, y - 9)
		_text(c, game.font_ui, "接着", q + Vector2(-18, 7), 14, Color(PALE, 0.6 * a))
		if absf(nx) < 5.0:
			c.draw_circle(q + Vector2(26, 2), 4.0, Color(nc, 0.9 * a))
		else:
			var s := signf(nx)
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(26 + s * 10, 2), q + Vector2(26 - s * 6, -5), q + Vector2(26 - s * 6, 9)]), Color(nc, 0.9 * a))
		if left < 1.5:          # about to turn: the line blinks
			c.draw_line(m - Vector2(half, 0), m + Vector2(half, 0), Color(nc, (0.5 + 0.5 * sin(left * 18.0)) * a), 2.0, true)

## The live camera picture, top left under the wind gauge. Only with the real slingshot or the hand.
const CAM := Rect2(58, 112, 220, 165)

func _camera(c: CanvasItem, a: float) -> void:
	var sling: bool = game.opt.control == "sling"
	if sling and game.setup.pid <= 0 or not sling and not (game.opt.control == "hand" and game.hand.on):
		return                              # mouse, or the camera program has its own window
	var tex: Texture2D
	var info: Dictionary
	if sling:
		tex = game.setup.mini if game.setup.t - game.setup.mini_t < 2.0 else null
		info = game.setup.info
	else:
		tex = game.hand.tex if game.hand.alive() else null
		info = game.hand.info
	var sees: bool = tex != null and info.get("ok", false) and info.get("sees" if sling else "hand", false)
	var col := Color("8fe08a") if sees else Color("ff9a7a")
	c.draw_rect(CAM.grow(3), Color(0.02, 0.03, 0.04, 0.85 * a))
	var word := ""
	if tex == null:
		word = "摄像头连接中……"
	else:
		c.draw_texture_rect(tex, CAM, false, Color(1, 1, 1, 0.94 * a))
		if not info.get("ok", false):
			word = "摄像头没有画面"
		elif sling and int(info.get("step", 0)) != 4:
			word = "还没设定好弹弓"
		elif not sees:
			word = "看不到弹弓" if sling else ("请用%s" if info.get("other", false) else "看不到%s") % game.opt.hand_word()
	if word != "":
		c.draw_rect(Rect2(CAM.position.x, CAM.end.y - 28, CAM.size.x, 28), Color(INK, 0.72 * a))
		c.draw_string(game.font_ui, Vector2(CAM.position.x, CAM.end.y - 8), word, HORIZONTAL_ALIGNMENT_CENTER, CAM.size.x, 16, Color(PALE, a))
	c.draw_rect(CAM.grow(3), Color(col, 0.8 * a), false, 1.6)

# ------------------------------------------------------------------ chapter card, results, end

func _ease(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))

func draw_intro(c: CanvasItem) -> void:
	var L: Dictionary = game.LEVELS[game.level]
	var t: float = game.shown_t
	var W: float = game.W
	var H: float = game.H
	var black := 1.0 - _ease((t - 0.1) / 1.1)
	_fade(c, Rect2(0, 0, 860, H), 0.9, 0.0, true)
	_fade(c, Rect2(0, H - 240, W, 240), 0.0, 0.75)
	c.draw_rect(Rect2(0, 0, W, H), Color(INK, black))
	game.home._column(c, brush, L["title"].get_slice(" · ", 1), 150, 190, 104, 112, PALE, t - 0.25, 0.14, 12)
	game.home._column(c, game.font_title, L["title"].get_slice(" · ", 0), 246, 130, 26, 34, GOLD, t - 0.1, 0.08)
	var la := _ease((t - 0.8) / 0.8)
	c.draw_line(Vector2(290, 104), Vector2(290, 104 + 440 * la), Color(GOLD, 0.5 * la), 1.2)
	# the story in columns, read from right to left like an old book
	var story: String = L["story"]
	var cols := []
	var line := ""
	for ch in story:
		if "，。！？；、".contains(ch):
			cols.append(line)
			line = ""
		else:
			line += ch
	if line != "":
		cols.append(line)
	for i in cols.size():
		game.home._column(c, game.font_title, cols[i], 340 + (cols.size() - 1 - i) * 44, 130, 25, 33, Color(PALE, 0.92), t - 0.8 - i * 0.22, 0.03)
	var ta := _ease((t - 1.5) / 0.7)
	var tip: String = L["tip"]
	var lines: Array = game._wrap(tip, 760.0, 24)
	for i in lines.size():
		_mid(c, game.font_ui, lines[i], H - 138 + i * 32 - (lines.size() - 1) * 16, 24, Color(PALE, ta))
	_mid(c, game.font_title, "拉满弹弓再放手，开始" if game.sling_words() else "点击开始", H - 76, 25, Color("f3cf8a", ta * (0.8 + 0.2 * sin(t * 3.0))))

## The PT mascot, bottom right: the little 3D picture from mascot.gd, with a soft shadow under it.
func draw_mascot(c: CanvasItem) -> void:
	if mascot_a < 0.01 or game.mascot3d == null:
		return
	var k := _ease(mascot_a)
	var tex: Texture2D = game.mascot3d.texture()
	var h := 252.0
	var w := h * tex.get_width() / tex.get_height()
	var foot := Vector2(game.W - 150, game.H - 50)
	c.draw_set_transform(foot + Vector2(0, -4), 0.0, Vector2(1.0, 0.2))
	for i in 4:
		c.draw_circle(Vector2.ZERO, 62.0 - i * 13.0, Color(0, 0, 0, 0.12 * k))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the model stands at about 13% from the bottom of its picture
	c.draw_texture_rect(tex, Rect2(foot.x - w / 2, foot.y - h * 0.865, w, h), false, Color(1, 1, 1, k))
	var talk: float = game.talk
	if talk > 0.05:
		var t := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var r := 12.0 + i * 9.0 + fmod(t * 26.0, 9.0)
			c.draw_arc(foot + Vector2(-w * 0.3, -h * 0.5), r, PI * 0.78, PI * 1.22, 10, Color(GOLD, talk * k * (0.9 - i * 0.25)), 2.0, true)

func _stars(c: CanvasItem, m: Vector2, n: int, t: float, r := 26.0) -> void:
	for i in 3:
		var k := _ease((t - 0.45 - i * 0.38) / 0.22)
		var p := m + Vector2((i - 1) * r * 3.0, 0)
		var on := i < n
		var pts := PackedVector2Array()
		for q in 10:
			pts.append(p + Vector2.from_angle(-PI / 2 + q * PI / 5) * (r if q % 2 == 0 else r * 0.42) * (1.0 + (1.0 - k) * 0.8 if on else 1.0))
		if on:
			c.draw_circle(p, r * 1.7, Color(GOLD, 0.10 * k))
			c.draw_colored_polygon(pts, Color(GOLD, k))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(GOLD, 0.8), 1.6, true)

func draw_result(c: CanvasItem) -> void:
	var t: float = game.shown_t
	var H: float = game.H
	var a := _ease(t / 0.5)
	c.draw_rect(Rect2(0, 0, game.W, H), Color(INK, 0.25 * a))
	var y := 250.0
	_fade(c, Rect2(0, y - 50, game.W, 110), 0.0, 0.85 * a)
	c.draw_rect(Rect2(0, y + 60, game.W, 90), Color(INK, 0.85 * a))
	_fade(c, Rect2(0, y + 150, game.W, 190), 0.85 * a, 0.0)
	var win: bool = game.result_win
	_mid(c, brush, "铃 声 已 响" if win else "余 音 未 尽", y + 130 - 10.0 * (1.0 - a), 104, Color(GOLD if win else Color("b9c3cc"), a))
	if win:
		_stars(c, Vector2(game.W / 2, y + 196), game.stars[game.level], t)
	else:
		_mid(c, game.font_title, "还有 %d 个风铃没响" % game.bells_left(), y + 206, 28, Color(PALE, a))
	_mid(c, game.font_title, "拉满弹弓再放手，继续" if game.sling_words() else "点击继续", H - 86, 25, Color("f3cf8a", a * (0.8 + 0.2 * sin(t * 3.0))))

func draw_end(c: CanvasItem) -> void:
	var t: float = game.shown_t
	var W: float = game.W
	var H: float = game.H
	_fade(c, Rect2(W * 0.28, 0, W * 0.3, H), 0.0, 0.88, true)
	c.draw_rect(Rect2(W * 0.58, 0, W * 0.42, H), Color(INK, 0.88))
	game.home._column(c, brush, "真相浮现", W - 130, 176, 96, 108, PALE, t - 0.2, 0.16, 12)
	game.home._column(c, game.font_title, "器语无声 却见人心", W - 232, 130, 27, 36, GOLD, t - 0.8, 0.05)
	game.home._column(c, game.font_title, "故事有尽 思考无终", W - 280, 130, 27, 36, GOLD, t - 1.2, 0.05)
	var a := _ease((t - 1.0) / 0.8)
	var x := W * 0.50
	_text(c, game.font_title, "集得", Vector2(x, 250), 24, Color(GOLD, a))
	_text(c, brush, "%d" % game.total_stars(), Vector2(x, 352), 112, Color(PALE, a))
	var w: float = brush.get_string_size("%d" % game.total_stars(), HORIZONTAL_ALIGNMENT_LEFT, -1, 112).x
	_text(c, game.font_title, "★ / %d" % (3 * game.LEVELS.size()), Vector2(x + w + 12, 350), 30, Color(GOLD, a))
	c.draw_line(Vector2(x, 384), Vector2(x + 260 * a, 384), Color(GOLD, 0.5 * a), 1.2)
	_text(c, game.font_title, "可领取", Vector2(x, 430), 24, Color(GOLD, a))
	_text(c, brush, game.prize(), Vector2(x, 494), 56, Color(PALE, a))
	_text(c, game.font_ui, "%d 秒后回到主页" % ceili(maxf(0.0, game.END_BACK_TO_TITLE - t)), Vector2(x, H - 84), 18, Color(PALE, 0.6 * a))
