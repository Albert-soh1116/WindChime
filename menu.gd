extends RefCounted
## The "退出" button in every act, the pause panel behind it, and the level picker.
## The picker opens from the home page ("选择关卡") or from the pause panel.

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
var panel := ""             # "" = nothing open, "pause" = pause panel, "pick" = level picker
var from_title := false     # the picker was opened from the home page
var t := 0.0                # seconds since the panel opened
var hover := ""
var hover_t := 0.0          # how long the mouse has stayed on the same card
var lift := {}              # button id -> 0..1, grows while the mouse is on it
var thumbs: Array = []      # one picture per act, made with --thumbs (see main.gd)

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
	if panel == "pick" and not from_title:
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
			out.append(["resume", Rect2(x, 300, 320, 58), "继续游戏"])
			out.append(["restart", Rect2(x, 372, 320, 52), "重新这一关"])
			out.append(["pick", Rect2(x, 436, 320, 52), "选择关卡"])
			out.append(["home", Rect2(x, 500, 320, 52), "回到主页"])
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

func _draw_pause(c: CanvasItem) -> void:
	var home = game.home
	var W: float = game.W
	var a := _ease(t / 0.25)
	c.draw_rect(Rect2(0, 0, W, game.H), Color(INK, 0.62 * a))
	var r := Rect2(W / 2 - 220, 130 + (1.0 - a) * 16.0, 440, 456)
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
