extends Node2D
## 风铃弹珠 — single-player carnival game for the 《器语无声》 exhibition.
## Pull the slingshot back, let the bronze bead bounce, and ring the wind chime under the eave.
## Keys for booth staff: Esc = pause panel (back to title from there), 1-5 = go to that act, R = restart this round, F11 = fullscreen.

# ===================== Booth settings (edit freely) =====================
const GAME_TITLE := "风铃弹珠"
const GAME_SUBTITLE := "器语无声 · 听风"
const BALLS_PER_LEVEL := 3
## Prize by total stars, checked top to bottom: [minimum stars, prize]. Max = 3 x 5 rounds = 15.
const PRIZES := [[12, "大奖"], [8, "小礼物"], [1, "参与奖"], [0, "谢谢参与"]]
## true = all texts talk about the real slingshot. false = texts for mouse / touchscreen players.
## (The mouse always works as a spare, whatever the texts say.)
const SLINGSHOT_TEXT := true
## Nobody touches the game for this many seconds in the middle of a round: back to the home page.
const IDLE_BACK_TO_TITLE := 180.0
## The end screen (stars and gift) goes back to the home page by itself after this many seconds. A click goes back at once.
const END_BACK_TO_TITLE := 45.0
## Difficulty knobs. Bigger AIM_SECONDS = longer dotted aim line = easier (hard version: 0.36).
const AIM_SECONDS := 0.84
## Wind gusts: 0 = steady wind, 0.5 = wind strength swings +-50% over time.
const GUSTS := 0.25
## Size of the chime's hit zone in pixels (hard version: 96 x 72).
const CHIME_HIT := Vector2(140, 110)
## true = the camera flies behind the bead after a shot. false = always the side view. Press C in game to switch.
const FOLLOW_CAM := true
## true = aim from behind the slingshot (first person). false = aim from the side. Press V in game to switch.
const FIRST_PERSON := true
## Slow motion when the bead comes close to the chime (1.0 = off).
const SLOW_MO := 0.4
# ========================================================================

const Ball := preload("res://ball.gd")
const Chime := preload("res://chime.gd")
const View3D := preload("res://view3d.gd")
const Home := preload("res://home.gd")
const SlingSetup := preload("res://sling_setup.gd")
const Menu := preload("res://menu.gd")
const Options := preload("res://options.gd")
const Helper := preload("res://helper.gd")
## Volume of the background music in dB (0 = full, -10 = quieter). Press M in game to mute.
const MUSIC_DB := -9.0
## Own music: put music.mp3 or music.ogg in the game folder and it plays instead of the built-in music.

const W := 1280.0
const H := 720.0
const GROUND_Y := 700.0
const SLING := Vector2(190, 540)
const MAX_PULL := 150.0
## A pull shorter than this does not shoot: the bead goes back onto the slingshot and is not used up.
## (No shot under 60 can reach a chime.)
const FIRE_PULL := 52.0
## The real slingshot and the hand (both watched by the camera) must be pulled further, so small moves never shoot.
## 105 = 70 %. Every chime can be reached with 70 % and more. sling_camera.py has the same number (FIRE_MIN).
const CAM_FIRE_PULL := 105.0
const POWER := 9.5
const GRAVITY := 980.0

const C_BLUE := Color("25385a")
const C_BEIGE := Color("ead9bf")
const C_SMOKE := Color("374254")
const C_MIST := Color("586073")
const C_PAPER := Color("998471")
const C_WARM := Color("EFD8B8")
const C_XUAN := Color("B4A28A")
const C_WOOD := Color("89735C")
const C_DARK := Color("4a3d30")

var corner_mat: ShaderMaterial          # dark corners and speed lines
## The five acts. Every act is another place with another rule.
##   rule        short rule on the card in the level picker
##   scene       which place: 0 gate, 1 cave, 2 cliff, 3 snow temple, 4 street (LOOKS in view3d.gd, places.gd)
##   bells       at = hook, cord = length, move = slides this far to both sides, period = seconds for one round trip
##   order       true = only the shining bell counts, one after the other
##   wind_plan   [seconds, force] one after the other, then from the start. + = from behind, - = against you, 0 = calm
##   calm_after  after this many seconds the wind stops for good (0 = never)
## Beads in every act = number of bells + 2.
var LEVELS: Array = [
	{
		"title": "第一幕 · 雾隐山门", "scene": 0,
		"rule": "1 个风铃 · 顺风",
		"story": "微风拂过，檐下风铃轻轻摇曳，清脆的铃声打破了沉寂。",
		"tip": "往后拉弹弓，跟着光点瞄准。越过石柱，敲响山门下的风铃。",
		"wind_plan": [[60.0, 35.0]],
		"roof": Rect2(860, -1100, 460, 110),
		"bells": [{"at": Vector2(1040, 70), "cord": 140.0}],
		"walls": [Rect2(560, 620, 170, 80), Rect2(800, 350, 34, 350)],
		"coins": [], "movers": [], "blocks": [],
	},
	{
		"title": "第二幕 · 暮雨老街", "scene": 4,
		"rule": "3 个风铃 · 没有风\n大鼓可以把铜珠弹高",
		"story": "风铃随风摆动，铃声此起彼落。看似无关的线索，在一次次碰撞中慢慢交织。",
		"tip": "三个风铃，先敲哪个都行。招牌会挡路，大鼓可以把铜珠弹上去！",
		"wind_plan": [[60.0, 0.0]],
		"roof": Rect2(880, -40, 440, 130),
		"bells": [{"at": Vector2(440, 150), "cord": 60.0}, {"at": Vector2(1000, 90), "cord": 110.0}, {"at": Vector2(1170, 90), "cord": 300.0}],
		"walls": [], "coins": [], "movers": [], "blocks": [],
		"signs": [[Vector2(640, 130), 70.0, Vector2(24, 150), 32.0, 4.6, "茶"]],
		"drums": [Rect2(745, 570, 150, 130)],
	},
	{
		"title": "第三幕 · 悬崖栈道", "scene": 2,
		"rule": "2 个风铃\n每 4 秒换一次风向",
		"story": "风势渐强，铃声逐渐急促。隐藏的秘密，内心的欲望，无法释怀的执念，相继浮现。",
		"tip": "每 4 秒换一次风向，换两次就停 2 秒。金色光点是顺风，蓝色是逆风。",
		"wind_plan": [[4.0, 190.0], [4.0, -190.0], [2.0, 0.0]],
		"roof": Rect2(880, -40, 440, 110),
		"bells": [{"at": Vector2(600, 130), "cord": 90.0}, {"at": Vector2(1090, 70), "cord": 230.0}],
		"walls": [], "coins": [], "movers": [], "blocks": [],
		"signs": [[Vector2(840, 150), 60.0, Vector2(24, 130), 26.0, 5.2, "险"]],
	},
	{
		"title": "第四幕 · 地宫石窟", "scene": 1,
		"rule": "3 个风铃 · 没有风\n按顺序敲，第二个会移动",
		"story": "循着那声若有若无的铃响，众人走进山腹。石像低头不语，烛火照出旧日的秘密。",
		"tip": "地下没有风。要照一、二、三的顺序，敲响发光的那个。第二个会左右移动！",
		"wind_plan": [[60.0, 0.0]],
		"roof": Rect2(-40, -400, 1400, 330),
		"bells": [{"at": Vector2(480, 120), "cord": 110.0}, {"at": Vector2(850, 60), "cord": 130.0, "move": Vector2(130, 0), "period": 6.0}, {"at": Vector2(1140, 60), "cord": 330.0}],
		"order": true,
		"walls": [Rect2(700, 470, 60, 230)],
		"coins": [], "movers": [], "blocks": [],
	},
	{
		"title": "终幕 · 雪顶古寺", "scene": 3,
		"rule": "3 个风铃 · 狂风\n15 秒后风会停",
		"story": "直到最后，所有故事重新交汇，真相终于浮现。风渐渐停下，风铃不再摇晃。",
		"tip": "风最猛，每 3 秒换向。撑到第 15 秒，风就会完全停下。",
		"wind_plan": [[3.0, 230.0], [3.0, -230.0]], "calm_after": 15.0,
		"roof": Rect2(860, -40, 460, 110),
		"bells": [{"at": Vector2(420, 170), "cord": 60.0}, {"at": Vector2(760, 110), "cord": 80.0}, {"at": Vector2(1100, 70), "cord": 280.0}],
		"walls": [], "coins": [], "movers": [],
		"blocks": [
			Rect2(924, 625, 42, 75), Rect2(924, 550, 42, 75),
			Rect2(968, 625, 42, 75), Rect2(968, 550, 42, 75)],
	},
]

enum S { TITLE, INTRO, PLAY, RESULT, END }

class Painter extends Node2D:
	var fn: Callable
	func _init(f: Callable) -> void:
		fn = f
	func _draw() -> void:
		fn.call(self)

var state := S.TITLE
var level := 0
const Hud := preload("res://hud.gd")
var hud: Hud
var bells: Array = []         # every wind chime of this act. chime = the one the camera looks at
var rung_count := 0
var shot_rings := 0           # bells rung by the flying bead
var wind_time := 0.0
var aim_hit: Node2D          # the bell the aim line ends at, or null
var aim_off := 0.0
var aim_winds: Array = []     # wind at every dot of the aim line

## [force now, seconds until it changes, force after that]
func _wind_at(t: float) -> Array:
	var L: Dictionary = LEVELS[level]
	var plan: Array = L["wind_plan"]
	var stop: float = L.get("calm_after", 0.0)
	if stop > 0.0 and t >= stop:
		return [0.0, 999.0, 0.0]
	if plan.size() == 1:
		return [plan[0][1], 999.0, plan[0][1]]
	var total := 0.0
	for p in plan:
		total += p[0]
	var x := fposmod(t, total)
	for i in plan.size():
		if x < plan[i][0] or i == plan.size() - 1:
			var left: float = plan[i][0] - x
			var after: float = plan[(i + 1) % plan.size()][1]
			if stop > 0.0 and t + left >= stop - 0.01:
				left = stop - t
				after = 0.0
			return [plan[i][1], left, after]
		x -= plan[i][0]
	return [0.0, 999.0, 0.0]

func breeze(t: float) -> float:
	return _wind_at(t)[0]

func wind_left() -> float:
	return _wind_at(wind_time)[1]

func wind_next() -> float:
	return _wind_at(wind_time)[2]

func windy() -> bool:
	for p in LEVELS[level]["wind_plan"]:
		if absf(p[1]) > 1.0:
			return true
	return false

func beads_total() -> int:
	return BALLS_PER_LEVEL - 1 + LEVELS[level]["bells"].size()

func bells_left() -> int:
	return bells.filter(func(b) -> bool: return not b.done).size()

## The next bell to look at: the nearest one that may be hit.
func _pick_target() -> void:
	for b in bells:
		if b.lit and not b.done:
			chime = b
			return

var balls_left := 0
var stars: Array[int] = []
var won := false
var result_win := false
var wind := 0.0
var world: Node2D
var chime: Node2D
var ball: RigidBody2D
var movers: Array = []
var spinners: Array = []
var signs: Array = []
var aiming := false
var press_pos := Vector2.ZERO
var pull := Vector2.ZERO
var home: Home
var setup: SlingSetup
var menu: Menu
var best: Array[int] = []      # best stars of every act since the game was started (shown in the level picker)
var armed := false       # pulled far enough to shoot
var put_back := false    # pulled, then brought back to the start: letting go cancels
var level_t := 0.0
var ball_t := 0.0
var path: Array = []          # where the flying bead has been
var last_path: Array = []     # the shot before, shown in the side picture as a hint
var still_t := 0.0
var shown_t := 0.0
var idle_t := 0.0
var idle_mouse := Vector2.ZERO    # last place that counted as real movement
var idle_pull := Vector2.ZERO
var attract_t := 0.0
var last_bounce := 0.0
var last_ring := -10.0
var token := 0
var rings: Array = []
var streaks: Array = []

var font_ui := SystemFont.new()
var font_title := SystemFont.new()
var snd := {}
var view: Node3D
var fx: Painter
var ui: Painter

var motes: Array = []
var music: AudioStreamPlayer
var wind_player: AudioStreamPlayer
var muted := false

## 兔子讲解: the PT mascot reads the tip of each act aloud (audio/voice/tip_N.mp3).
var voice: AudioStreamPlayer
var voice_fx: AudioEffectSpectrumAnalyzerInstance
var talk := 0.0               # how loud the mascot speaks right now, 0..1 (makes it bounce)
var mascot_t := 9.0           # seconds since the mascot started speaking
var mascot3d: Node            # the little 3D rabbit (mascot.gd), only when the 3D view is on
var critters: Node            # crow, cat and rabbit to hit for fun (critters.gd)

var base_wind := 0.0
var gust_prev := 0.0
var bounces := 0
var drummed := false       # this bead jumped off the drum
var stretch_step := 0
var shake := 0.0
var win_t := 9.0
var popups: Array = []
var last_block_snd := 0.0

var solve_mode := -1
var solve_hits := {}
var shot_dir := ""
var demo_dir := ""
var thumb_dir := ""

## Real slingshot watched by a camera (optional, see camera_sling).
var sling_in := PacketPeerUDP.new()
var sling_seen := 99.0
var sling_aiming := false

## 游戏设置 and the two helper programs (hand tracker, RGB light), see options.gd and helper.gd.
var opt := Options.new()
var hand := Helper.new("hand_camera", 4768, 4769)
var rgb := Helper.new("rgb_light", 4770, 4771)
var test_pull := 0.0          # pull from the camera while the settings page is open (0..1)
var test_pull_t := 9.0
var light := Color.BLACK      # colour of the RGB light right now (also drawn on the screen)
var flash_col := Color.BLACK
var flash_t := 0.0
var light_sent := ""
var light_sent_t := 0.0
var lean := Vector2.ZERO      # where the mouse is, -1..1 from the middle of the screen
var mouse_last := Vector2.ZERO

# ------------------------------------------------------------------ setup

func _ready() -> void:
	randomize()
	font_ui.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei"])
	font_title.font_names = PackedStringArray(["KaiTi", "STKaiti", "Kaiti SC", "SimSun", "Microsoft YaHei"])
	stars.resize(LEVELS.size())
	stars.fill(0)
	best.resize(LEVELS.size())
	best.fill(0)
	# the pause panel stops the tree: the bead, the bells and the 3D view stand still, menus and sound go on
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_sounds()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solve="):
			solve_mode = int(a.get_slice("=", 1))
		elif a.begins_with("--shot="):
			shot_dir = a.get_slice("=", 1)
		elif a.begins_with("--demo="):
			demo_dir = a.get_slice("=", 1)
		elif a.begins_with("--thumbs="):
			thumb_dir = a.get_slice("=", 1)
		elif a.begins_with("--crowbox="):
			shot_dir = a.get_slice("=", 1)
			crowbox = true
		elif a.begins_with("--critters="):
			shot_dir = a.get_slice("=", 1)
			critter_shots = true
		elif a.begins_with("--critmove="):
			shot_dir = a.get_slice("=", 1)
			critter_move = true
		elif a.begins_with("--closeup="):
			shot_dir = a.get_slice("=", 1)
			closeup = true
	var testing := solve_mode >= 0 or shot_dir != "" or demo_dir != "" or thumb_dir != ""
	if not testing:
		opt.load_cfg()
	world = Node2D.new()
	world.visible = false        # flat physics, never drawn; view3d.gd shows it in 3D
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	if solve_mode < 0:
		view = View3D.new()
		view.follow = FOLLOW_CAM and opt.follow
		view.first_person = FIRST_PERSON and opt.first_person
		view.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(view)
		view.setup(self)
		mascot3d = preload("res://mascot.gd").new()
		add_child(mascot3d)
		mascot3d.setup(self)
		critters = preload("res://critters.gd").new()
		add_child(critters)
		critters.setup(self)
	if solve_mode < 0:
		var under := CanvasLayer.new()          # dark corners: above the 3D picture, below all text
		under.layer = 0
		add_child(under)
		var corners := ColorRect.new()
		corners.size = Vector2(W, H)
		corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cm := ShaderMaterial.new()
		cm.shader = load("res://vignette.gdshader")
		corner_mat = cm
		corners.material = cm
		under.add_child(corners)
	var layer := CanvasLayer.new()
	add_child(layer)
	fx = Painter.new(_draw_fx)
	layer.add_child(fx)
	ui = Painter.new(_draw_ui)
	layer.add_child(ui)
	for i in 30:
		streaks.append(Vector2(randf() * W, randf() * (GROUND_Y - 40)))
	for i in 38:
		motes.append({"p": Vector2(randf() * W, randf() * H), "v": Vector2(randf_range(-8, 8), randf_range(-18, -6)),
			"r": randf_range(1.2, 3.2), "ph": randf() * TAU})
	home = Home.new(self)
	hud = Hud.new(self)
	setup = SlingSetup.new(self)
	menu = Menu.new(self)
	_build_level(0, solve_mode < 0)
	state = S.TITLE
	_start_ambience()
	_setup_voice()
	if solve_mode < 0 and shot_dir == "" and demo_dir == "" and thumb_dir == "":
		sling_in.bind(4765, "127.0.0.1")
		use_control(opt.control, false)
		if opt.rgb:
			rgb.start()
	if solve_mode >= 0:
		_run_solver.call_deferred()
	elif closeup:
		_run_closeup.call_deferred()
	elif critter_shots:
		_run_critter_shots.call_deferred()
	elif crowbox:
		_run_crowbox.call_deferred()
	elif critter_move:
		_run_critter_move.call_deferred()
	elif shot_dir != "":
		_run_shots.call_deferred()
	elif demo_dir != "":
		_run_demo.call_deferred()
	elif thumb_dir != "":
		_run_thumbs.call_deferred()

func _make_sounds() -> void:
	var bells := []
	for i in 5:
		bells.append(load("res://audio/bell_%d.wav" % i))
	snd["bells"] = bells
	for n in ["tok", "coin", "launch", "fail", "win", "stretch", "thud", "clack", "paper", "tile",
			"drum", "gong", "star", "click", "lose", "gust", "heartbeat", "sparkle", "thunder", "keychain"]:
		snd[n] = load("res://audio/%s.wav" % n)

func _looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	elif "loop" in stream:
		stream.set("loop", true)
	return stream

func _custom_music() -> AudioStream:
	for dir in [ProjectSettings.globalize_path("res://"), OS.get_executable_path().get_base_dir()]:
		if dir == "":
			continue
		for f in ["music.mp3", "music.ogg"]:
			var path: String = dir.path_join(f)
			if not FileAccess.file_exists(path):
				continue
			if f.ends_with(".mp3"):
				var mp3 := AudioStreamMP3.new()
				mp3.data = FileAccess.get_file_as_bytes(path)
				return mp3
			var ogg := AudioStreamOggVorbis.load_from_file(path)
			if ogg != null:
				return ogg
	return null

func _start_ambience() -> void:
	if solve_mode >= 0:
		return
	var m := _custom_music()
	if m == null:
		m = load("res://audio/bgm.wav")
	music = AudioStreamPlayer.new()
	music.stream = _looped(m)
	music.volume_db = MUSIC_DB
	add_child(music)
	music.play()
	wind_player = AudioStreamPlayer.new()
	wind_player.stream = _looped(load("res://audio/wind.wav"))
	wind_player.volume_db = -60.0
	add_child(wind_player)
	wind_player.play()
	_set_wind_volume()

## The mascot's voice goes through its own sound bus, so the game can hear how loud it is.
func _setup_voice() -> void:
	if solve_mode >= 0:
		return
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Voice")
	AudioServer.set_bus_send(bus, "Master")
	AudioServer.add_bus_effect(bus, AudioEffectSpectrumAnalyzer.new())
	voice_fx = AudioServer.get_bus_effect_instance(bus, 0)
	voice = AudioStreamPlayer.new()
	voice.bus = "Voice"
	voice.volume_db = 2.0
	add_child(voice)

## Act i: the mascot says the tip, a moment after the words appear.
func _say_tip(i: int) -> void:
	stop_voice()
	if voice == null or not opt.voice:
		return
	var path := "res://audio/voice/tip_%d.mp3" % (i + 1)
	if not ResourceLoader.exists(path):
		return
	var my := token
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if my == token and state in [S.INTRO, S.PLAY]:
			voice.stream = load(path)
			voice.play()
			mascot_t = 0.0)

func stop_voice() -> void:
	if voice != null and voice.playing:
		voice.stop()

func speaking() -> bool:
	return voice != null and voice.playing

func _update_voice(dt: float) -> void:
	mascot_t += dt
	var loud := 0.0
	if speaking() and voice_fx != null:
		var m := voice_fx.get_magnitude_for_frequency_range(150.0, 4000.0)
		loud = clampf((linear_to_db(maxf(m.length(), 0.00001)) + 48.0) / 36.0, 0.0, 1.0)
	talk = lerpf(talk, loud, 1.0 - exp(-18.0 * dt))
	if music != null:     # the music steps back while the mascot talks
		music.volume_db = lerpf(music.volume_db, MUSIC_DB - (7.0 if speaking() else 0.0), 1.0 - exp(-4.0 * dt))

func _set_wind_volume() -> void:
	if wind_player == null:
		return
	var db := -26.0
	if state != S.TITLE:
		db = -40.0 if absf(wind) < 1.0 else (-20.0 if absf(wind) < 60.0 else -8.0)
	create_tween().tween_property(wind_player, "volume_db", db, 1.5)

func _play(stream: AudioStream, db := 0.0, pitch := 1.0) -> void:
	if solve_mode >= 0:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func thunder() -> void:
	var my := token
	get_tree().create_timer(randf_range(0.5, 1.3)).timeout.connect(func() -> void:
		if my == token:
			_play(snd["thunder"], -15.0 if state == S.TITLE else -7.0, randf_range(0.85, 1.1)))

func _ring(quiet := false) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_ring < 0.25:
		return
	last_ring = now
	rings.append({"p": chime.bell_center(), "t": 0.0})
	shake = maxf(shake, 0.3)
	var bells: Array = snd["bells"]
	_play(bells[randi() % bells.size()], -16.0 if quiet else -3.0, randf_range(0.98, 1.02))
	_jingle(quiet)

## The PT UM keychain under the chime clinks on its ring a moment after the bells.
func _jingle(quiet := false) -> void:
	var my := token
	get_tree().create_timer(randf_range(0.04, 0.12)).timeout.connect(func() -> void:
		if my == token:
			_play(snd["keychain"], -22.0 if quiet else -11.0, randf_range(0.92, 1.1)))

# ------------------------------------------------------------------ level building

func _mat(bounce: float, friction: float) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.bounce = bounce
	m.friction = friction
	return m

func _rect_shape(size: Vector2) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	return cs

func _add_static(r: Rect2, bounce := 0.15, group := "wood") -> StaticBody2D:
	var body := StaticBody2D.new()
	body.add_to_group(group)
	body.position = r.get_center()
	body.physics_material_override = _mat(bounce, 0.6)
	body.add_child(_rect_shape(r.size))
	world.add_child(body)
	return body

func _add_coin(pos: Vector2, r: float) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	body.add_to_group("coin")
	body.physics_material_override = _mat(0.4, 0.2)
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = r
	cs.shape = sh
	body.add_child(cs)
	world.add_child(body)
	if view != null:
		view.add_coin(body, r)

func _add_mover(r: Rect2, travel: Vector2, period: float) -> void:
	var body := AnimatableBody2D.new()
	body.add_to_group("screen")
	body.position = r.get_center()
	body.physics_material_override = _mat(0.2, 0.5)
	body.add_child(_rect_shape(r.size))
	world.add_child(body)
	if view != null:
		view.add_mover(body, r.size, travel)
	movers.append({"body": body, "base": body.position, "travel": travel, "period": period})

## A windmill: two crossed planks that keep turning. period = seconds for one full turn.
func _add_spinner(pos: Vector2, r: float, period: float) -> void:
	var body := AnimatableBody2D.new()
	body.add_to_group("wood")
	body.position = pos
	body.physics_material_override = _mat(0.25, 0.4)
	body.add_child(_rect_shape(Vector2(r * 2.0, 18)))
	body.add_child(_rect_shape(Vector2(18, r * 2.0)))
	world.add_child(body)
	if view != null:
		view.add_spinner(body, r)
	spinners.append({"body": body, "period": period})

## A shop sign on ropes that swings to and fro. rope = pivot to the top of the board, swing = degrees to each side.
func _add_sign(pos: Vector2, rope: float, size: Vector2, swing: float, period: float, word: String) -> void:
	var body := AnimatableBody2D.new()
	body.add_to_group("wood")
	body.position = pos
	body.physics_material_override = _mat(0.2, 0.5)
	var cs := _rect_shape(size)
	cs.position = Vector2(0, rope + size.y * 0.5)
	body.add_child(cs)
	world.add_child(body)
	if view != null:
		view.add_sign(body, rope, size, word)
	signs.append({"body": body, "swing": deg_to_rad(swing), "period": period})

## A big drum. The bead jumps off its skin always at the same speed (DRUM_JUMP), so players can learn the shot.
const DRUM_JUMP := 900.0
func _add_drum(r: Rect2) -> void:
	var body := _add_static(r, 0.3, "drum")
	body.physics_material_override = _mat(0.3, 0.0)
	body.set_meta("top", r.position.y)
	if view != null:
		view.add_drum(body, r)

func _add_block(r: Rect2) -> void:
	var body := RigidBody2D.new()
	body.position = r.get_center()
	body.mass = 0.5
	body.physics_material_override = _mat(0.0, 0.8)
	body.collision_layer = 1
	body.collision_mask = 3
	body.add_to_group("block")
	body.contact_monitor = true
	body.max_contacts_reported = 2
	body.body_entered.connect(_on_block_hit.bind(body))
	body.add_child(_rect_shape(r.size))
	world.add_child(body)
	if view != null:
		view.add_block(body, r.size)

## bare = only the scenery and the chime, without obstacles (for the home page).
func _build_level(i: int, bare := false) -> void:
	token += 1
	stop_voice()
	for c in world.get_children():
		c.queue_free()
	movers.clear()
	spinners.clear()
	signs.clear()
	ball = null
	aiming = false
	pull = Vector2.ZERO
	var L: Dictionary = LEVELS[i].duplicate()
	if bare:
		for k in ["walls", "coins", "movers", "spinners", "signs", "drums", "blocks"]:
			L[k] = []
	level = i
	rung_count = 0
	wind_time = 0.0
	base_wind = breeze(0.0)
	wind = base_wind
	gust_prev = 0.0
	bounces = 0
	popups.clear()
	path = []
	last_path = []
	balls_left = beads_total()
	won = false
	level_t = 0.0
	Engine.time_scale = 1.0
	if view != null:
		view.begin_level(L, L.get("scene", i), bare)
		if critters != null:
			critters.begin(i, bare)
	_set_wind_volume()
	_add_static(Rect2(-300, GROUND_Y, W + 600, 200), 0.05, "ground")
	# no walls you cannot see: a bead that flies past the edge or over the roof is simply gone
	var top := roof_body(L)
	if top.has_area():
		_add_static(top, 0.15, "roof")
	if L.get("scene", i) == 4:                  # the old street ends in a real wall with a round window
		_add_static(Rect2(W, top.end.y, 80, GROUND_Y - top.end.y + 200), 0.15, "wall")
	for r in L["walls"]:
		_add_static(r)
	for c in L["coins"]:
		_add_coin(c[0], c[1])
	for m in L["movers"]:
		_add_mover(m[0], m[1], m[2])
	for sp in L.get("spinners", []):
		_add_spinner(sp[0], sp[1], sp[2])
	for s in L.get("signs", []):
		_add_sign(s[0], s[1], s[2], s[3], s[4], s[5])
	for d in L.get("drums", []):
		_add_drum(d)
	for b in L["blocks"]:
		_add_block(b)
	bells.clear()
	var order: bool = L.get("order", false)
	for k in L["bells"].size():
		var B: Dictionary = L["bells"][k]
		if bare and k < L["bells"].size() - 1:      # the home page shows only the last one
			continue
		var c := Chime.new()
		c.cord = B["cord"]
		c.hit_size = CHIME_HIT
		c.quiet_test = solve_mode >= 0
		c.position = B["at"]
		c.home_pos = B["at"]
		c.travel = B.get("move", Vector2.ZERO)
		c.period = B.get("period", 6.0)
		c.lit = bare or not order or k == 0
		c.wind = wind
		if L.get("scene", i) == 4:              # the bells must not swing into the end wall
			var reach: float = c.cord + 90.0
			c.swing_right = asin(clampf((W - 70.0 - c.position.x) / reach, 0.05, 0.68))
		world.add_child(c)
		c.rung.connect(_on_chime_rung.bind(c))
		bells.append(c)
		if view != null:
			view.add_chime(c)
	chime = bells[0]

# ------------------------------------------------------------------ game flow

func _enter_intro() -> void:
	state = S.INTRO
	shown_t = 0.0
	_play(snd["drum"], -2.0)
	_say_tip(level)
	if mascot3d != null:
		mascot3d.begin(view.round_idx)

func _show_result(win: bool) -> void:
	state = S.RESULT
	shown_t = 0.0
	result_win = win
	if not win:
		_play(snd["fail"], -4.0)
		return
	var my := token
	for k in stars[level]:
		get_tree().create_timer(0.45 + k * 0.38, false).timeout.connect(func() -> void:
			if my == token and state == S.RESULT:
				_play(snd["star"], -5.0, 1.0 + k * 0.12)
				shake = maxf(shake, 0.15))

func _advance() -> void:
	if state == S.TITLE and home.help:
		home.help = false
		_play(snd["click"], -8.0)
		return
	_play(snd["click"], -8.0)
	match state:
		S.TITLE:
			stars.fill(0)
			_build_level(0)
			_enter_intro()
		S.INTRO:
			state = S.PLAY
		S.RESULT:
			if level + 1 < LEVELS.size():
				_build_level(level + 1)
				_enter_intro()
			else:
				state = S.END
				shown_t = 0.0
				_play(snd["gong"], -2.0)
				_play(snd["win"], -5.0)
				shake = 0.6
		S.END:
			_to_title()

## Starts act i (0 = first) from the level picker or the keys 1-5. Stars count from here on.
func play_level(i: int) -> void:
	menu.close()
	stars.fill(0)
	_build_level(i)
	_enter_intro()

func restart_level() -> void:
	menu.close()
	stars[level] = 0
	_build_level(level)
	_enter_intro()

func _to_title() -> void:
	menu.close()
	_build_level(0, true)
	state = S.TITLE
	shown_t = 0.0
	idle_t = 0.0
	home.reset()
	if view != null:
		view.snap_camera()
	_set_wind_volume()

func total_stars() -> int:
	var n := 0
	for s in stars:
		n += s
	return n

func prize() -> String:
	var n := total_stars()
	for p in PRIZES:
		if n >= p[0]:
			return p[1]
	return ""

func _fire() -> void:
	ball = Ball.new()
	ball.position = SLING - pull
	world.add_child(ball)
	ball.linear_velocity = pull * POWER
	ball.constant_force = Vector2(wind, 0)
	ball.bumped.connect(_on_ball_bumped.bind(ball))
	balls_left -= 1
	path = []
	ball_t = 0.0
	still_t = 0.0
	bounces = 0
	drummed = false
	shot_rings = 0
	stretch_step = 0
	_play(snd["launch"], -8.0, clampf(pull.length() / MAX_PULL, 0.6, 1.0) + 0.2)
	flash_light(power_colour(pull.length() / MAX_PULL), 0.7)

func _ball_done() -> void:
	if is_instance_valid(ball):
		ball.queue_free()
	ball = null
	if won or state != S.PLAY:
		return
	last_path = path
	_pick_target()
	if balls_left <= 0:
		_show_result(false)
		return
	_play(snd["lose"], -9.0)
	if balls_left == 1:
		var my := token
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if my == token and state == S.PLAY and not won:
				_play(snd["heartbeat"], -4.0))

func _on_chime_rung(body: Node, c: Node2D) -> void:
	if solve_mode >= 0:
		if body.has_meta("shot"):
			solve_hits["%s bell%d" % [body.get_meta("shot"), bells.find(c) + 1]] = body.has_meta("drum")
		return
	var at: Vector2 = c.bell_center()
	var now := Time.get_ticks_msec() / 1000.0
	if body != ball or ball == null or state != S.PLAY or won or c.done:
		if now - last_ring > 0.25:
			last_ring = now
			_play(snd["bells"][randi() % 5], -14.0)
		return
	if not c.lit:
		_play(snd["thud"], -4.0)
		popups.append({"p": at + Vector2(-70, 60), "t": 0.0, "s": "还没轮到它"})
		return
	c.done = true
	c.lit = false
	flash_light(Color(1.0, 0.78, 0.3), 0.9)
	last_ring = now
	rung_count += 1
	shot_rings += 1
	rings.append({"p": at, "t": 0.0})
	shake = 0.4
	var word := ""
	if drummed:
		word = "借鼓传声！"
	elif shot_rings >= 2:
		word = "一珠双响！"
	elif bounces >= 3:
		word = "妙！反弹 %d 次" % bounces
	if word != "":
		_play(snd["sparkle"], -4.0)
		popups.append({"p": at + Vector2(-60, 60), "t": 0.0, "s": word})
	if bells_left() > 0:
		_play(snd["bells"][mini(rung_count, 4)], 0.0)
		_play(snd["coin"], -10.0, 0.8 + rung_count * 0.15)
		if view != null:
			view.burst(at, 60, 3.2)
		if LEVELS[level].get("order", false):
			bells[rung_count].lit = true
		last_path = []
		return                                        # the bead flies on and may ring another one
	chime = c
	_play(snd["win"], -1.0)
	shake = 0.5
	won = true
	win_t = 0.0
	if view != null:
		view.burst(at, 90, 4.2)
	stars[level] = clampi(balls_left + 1, 1, 3)
	best[level] = maxi(best[level], stars[level])
	var my := token
	get_tree().create_timer(2.2, false).timeout.connect(func() -> void:
		if my == token and state == S.PLAY:
			_show_result(true))

func _on_ball_bumped(body: Node, b: RigidBody2D) -> void:
	if not is_instance_valid(b):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var speed := b.linear_velocity.length()
	var vol := linear_to_db(clampf(speed / 900.0, 0.12, 0.8))
	if body.is_in_group("coin"):
		var dir: Vector2 = (b.global_position - body.global_position).normalized()
		b.linear_velocity = dir * maxf(speed * 1.05, 720.0)
		_play(snd["coin"], -6.0, randf_range(0.97, 1.03) + bounces * 0.04)
		bounces += 1
		shake = maxf(shake, 0.12)
		if view != null:
			view.coin_hit(body)
			view.burst(b.position, 26, 2.6)
	elif body.is_in_group("drum") and b.global_position.y < body.get_meta("top"):
		b.linear_velocity = Vector2(b.linear_velocity.x, -DRUM_JUMP)
		b.set_meta("drum", true)
		_play(snd["drum"], -3.0, 1.25)
		bounces += 1
		drummed = true
		shake = maxf(shake, 0.2)
		if view != null:
			view.drum_hit(body)
			view.burst(b.position, 22, 2.4)
	elif now - last_bounce > 0.06:
		if body.is_in_group("ground"):
			_play(snd["thud"], vol - 2.0, randf_range(0.9, 1.1))
		elif body.is_in_group("roof"):
			_play(snd["tile"], vol - 3.0, randf_range(0.92, 1.08))
		elif body.is_in_group("screen"):
			_play(snd["paper"], vol, randf_range(0.9, 1.1))
		elif body.is_in_group("block"):
			_play(snd["clack"], vol, randf_range(0.9, 1.1))
			shake = maxf(shake, 0.15)
		else:
			_play(snd["tok"], vol, minf(1.6, randf_range(0.95, 1.05) + bounces * 0.06))
		if speed > 120.0:
			bounces += 1
			if view != null:
				view.burst(b.position, 9, 1.5, Color("cdb994"))
	last_bounce = now

func _on_block_hit(other: Node, blk: RigidBody2D) -> void:
	if other.is_in_group("bead") or not is_instance_valid(blk):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var speed := blk.linear_velocity.length()
	if speed > 110.0 and now - last_block_snd > 0.09:
		last_block_snd = now
		_play(snd["clack"], linear_to_db(clampf(speed / 700.0, 0.15, 0.7)), randf_range(0.75, 0.95))

# ------------------------------------------------------------------ input & update

## Only pulling back counts. Pushing the bead forward past the slingshot is the same as putting it back.
func _clean_pull(v: Vector2) -> Vector2:
	v.x = maxf(v.x, 0.0)
	v.y = minf(v.y, v.x * 0.6)
	return v.limit_length(MAX_PULL)

## How far a pull must go to shoot: mouse or camera.
func fire_min() -> float:
	return CAM_FIRE_PULL if sling_aiming or menu.panel == "set" and opt.control != "mouse" else FIRE_PULL

## Pulled far enough: letting go now shoots.
func strong() -> bool:
	return aiming and pull.length() >= fire_min()

func _start_aim() -> void:
	aiming = true
	armed = false
	put_back = false
	stretch_step = 0

func _update_pull(v: Vector2) -> void:
	v = _clean_pull(v)
	if v.length() >= FIRE_PULL + (10.0 if put_back else 0.0):
		armed = true
		put_back = false
	elif armed and v.length() < FIRE_PULL:
		armed = false
		put_back = true
	pull = Vector2.ZERO if put_back else v
	var step := int(pull.length() / 30.0)
	if step > stretch_step:
		_play(snd["stretch"], -12.0, 0.8 + step * 0.1)
	stretch_step = step

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and setup != null:
		setup.stop()             # camera off together with the game
		hand.stop()
		if rgb.on:
			rgb.send("rgb 0 0 0")
		rgb.stop()

## A round is on: the small camera picture is shown (hud.gd).
func playing() -> bool:
	return state == S.PLAY and not setup.open

## 游戏设置 → 操作方式. The real slingshot and the hand tracker both need the camera, so only one runs.
## The mouse always works as well.
func use_control(c: String, save := true) -> void:
	opt.control = c
	if save:
		opt.save()
	if c == "hand":
		setup.stop()
		hand.start()
	else:
		hand.stop()
		if c == "sling" and setup.has_config():
			setup.start_quiet()
		elif c == "mouse":
			setup.stop()

func use_rgb(on: bool) -> void:
	opt.rgb = on
	opt.save()
	if on:
		rgb.start()
	else:
		rgb.send("rgb 0 0 0")
		rgb.stop()

## Pull strength 0..1 -> colour of the light: cyan, yellow, orange, red.
static func power_colour(s: float) -> Color:
	var stops := [[0.0, Color(0.0, 1.0, 1.0)], [0.4, Color(1.0, 1.0, 0.0)], [0.7, Color(1.0, 0.55, 0.0)], [1.0, Color(1.0, 0.0, 0.0)]]
	s = clampf(s, 0.0, 1.0)
	for i in 3:
		if s <= stops[i + 1][0]:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], (s - stops[i][0]) / (stops[i + 1][0] - stops[i][0]))
	return Color(1, 0, 0)

## How strong the pull is right now, 0..1 (mouse, slingshot or hand), or -1 when nobody pulls.
func pull_power() -> float:
	if menu.panel == "set" and menu.light_test > 0.0:       # 试灯: from cyan to red
		return clampf(1.0 - (menu.light_test - 0.4) / 2.0, 0.0, 1.0)
	if menu.panel == "set" and test_pull_t < 0.3:
		return test_pull
	if aiming and state == S.PLAY:
		return pull.length() / MAX_PULL
	return -1.0

func flash_light(col: Color, secs := 0.6) -> void:
	flash_col = col
	flash_t = secs

## The RGB light follows the pull; a shot and a ringing bell flash it. Also drawn on the screen.
func _update_light(dt: float) -> void:
	flash_t = maxf(0.0, flash_t - dt)
	var s := pull_power()
	var want: Color
	if s >= 0.0:
		want = power_colour(s)
	elif flash_t > 0.0:
		want = flash_col * minf(1.0, flash_t / 0.3)
	elif state == S.PLAY:
		want = Color(0.0, 0.22, 0.25)          # waiting for a shot: a soft cyan glow
	else:
		want = Color(0.16, 0.09, 0.02)         # menus and pictures: a warm ember
	light = light.lerp(want, 1.0 - exp(-(30.0 if s >= 0.0 else 6.0) * dt))
	if not rgb.on:
		return
	light_sent_t += dt
	var msg := "rgb %d %d %d" % [roundi(light.r * 255), roundi(light.g * 255), roundi(light.b * 255)]
	if msg != light_sent or light_sent_t > 0.5:
		rgb.send(msg)
		light_sent = msg
		light_sent_t = 0.0

## The mouse brushes through a bell: it swings and tinkles softly.
func _stir_bells(p: Vector2, move: Vector2) -> void:
	if view == null or not opt.parallax or aiming or menu.is_open() or setup.open or move.length() < 3.0:
		return
	for b in bells:
		var at: Vector3 = view.bell_spot(b)
		if view.cam.is_position_behind(at):
			continue
		var q: Vector2 = view.cam.unproject_position(at)
		var r := absf(view.cam.unproject_position(at + view.cam.global_transform.basis.y * 0.6).y - q.y)
		if p.distance_to(q) < clampf(r, 24.0, 140.0) and b.stir(signf(move.x) if absf(move.x) > 0.5 else 1.0):
			_play(snd["bells"][randi() % 5], -20.0, randf_range(1.0, 1.08))
			_jingle(true)

func _toggle_sound() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)

func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _input(event: InputEvent) -> void:
	if solve_mode >= 0 or shot_dir != "" or demo_dir != "" or thumb_dir != "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		idle_t = 0.0
		match event.keycode:
			KEY_ESCAPE:
				if setup.open:
					setup.close_page()
				elif menu.is_open():
					menu.back()
				elif state in [S.INTRO, S.PLAY, S.RESULT]:
					menu.open_pause()
				else:
					_to_title()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if not setup.open:
					play_level(event.keycode - KEY_1)
			KEY_R:
				if state in [S.INTRO, S.PLAY, S.RESULT]:
					restart_level()
			KEY_C:
				if view != null:
					view.follow = not view.follow
					opt.follow = view.follow
					opt.save()
			KEY_V:
				if view != null:
					view.first_person = not view.first_person
					opt.first_person = view.first_person
					opt.save()
			KEY_M:
				_toggle_sound()
			KEY_F11:
				_toggle_fullscreen()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if state == S.TITLE and not setup.open and not menu.is_open():
					_advance()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		idle_t = 0.0
		if event.pressed:
			if menu.pressed(event.position):          # the 退出 button, the pause panel and the level picker
				return
			if state == S.TITLE:
				home.pressed(event.position)
			elif state == S.PLAY:
				if ball == null and balls_left > 0 and not won:
					_start_aim()
					press_pos = event.position
					pull = Vector2.ZERO
			elif shown_t > 0.5:
				_advance()
		elif aiming:
			aiming = false
			if pull.length() >= FIRE_PULL and state == S.PLAY and ball == null:
				_fire()
			pull = Vector2.ZERO
	elif event is InputEventMouseMotion:
		if event.position.distance_to(idle_mouse) > 8.0:      # a shaking table is not a player
			idle_mouse = event.position
			idle_t = 0.0
		menu.mouse_moved(event.position)
		if menu.is_open():
			return
		_stir_bells(event.position, event.position - mouse_last)
		mouse_last = event.position
		if state == S.TITLE:
			home.mouse_moved(event.position)
		if aiming:
			_update_pull(press_pos - event.position)

## Messages from camera_sling/sling_camera.py: "pull x y", "fire x y", "idle 0 0", "hi 0 0".
## x and y go from -1 to 1 (1 = fully pulled).
func _read_camera_sling(delta: float) -> void:
	sling_seen += delta
	while sling_in.get_available_packet_count() > 0:
		var part := sling_in.get_packet().get_string_from_utf8().split(" ")
		if part.size() != 3:
			continue
		sling_seen = 0.0
		if part[0] == "fire" and Vector2(part[1].to_float(), part[2].to_float()).length() < CAM_FIRE_PULL / MAX_PULL:
			part[0] = "idle"        # let go too early: the bead stays on the slingshot
		if setup.open:              # trying the slingshot on the setup page, not playing
			continue
		if menu.panel == "set":     # trying the slingshot or the hand on the settings page
			if part[0] == "pull":
				test_pull = Vector2(part[1].to_float(), part[2].to_float()).length()
				test_pull_t = 0.0
			elif part[0] == "fire":
				flash_light(power_colour(test_pull))
				test_pull_t = 9.0
			continue
		if menu.is_open():          # a shot closes the menu: back to the game or to the home page
			if part[0] == "fire":
				menu.close()
			continue
		var v := Vector2(part[1].to_float(), part[2].to_float()).limit_length(1.0) * MAX_PULL
		if part[0] == "hi":
			continue
		# a slingshot left lying with the pouch out of place is not a player either
		if part[0] == "fire" or v.distance_to(idle_pull) > 15.0:
			idle_pull = v
			idle_t = 0.0
		var can_shoot := state == S.PLAY and ball == null and balls_left > 0 and not won
		match part[0]:
			"pull":
				if can_shoot:
					if not aiming:
						_start_aim()
					sling_aiming = true
					_update_pull(v)
			"fire":
				if can_shoot:
					aiming = false
					sling_aiming = false
					pull = _clean_pull(v)
					if pull.length() >= CAM_FIRE_PULL - 0.5:      # the same 70 % as on the power bar (a pull to the wrong side does not count)
						_fire()
					pull = Vector2.ZERO
				elif state != S.PLAY and shown_t > 1.2:
					_advance()
			"idle":
				_drop_sling()
	if sling_seen > 1.5:
		_drop_sling()

func _drop_sling() -> void:
	if sling_aiming:
		sling_aiming = false
		aiming = false
		pull = Vector2.ZERO

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	level_t += delta
	if state == S.PLAY and not won:
		wind_time += delta
		var now := breeze(wind_time)
		if now != wind:
			wind = now
			_set_wind_volume()
			if wind != 0:
				_play(snd["gust"], -9.0)
		for c in bells:
			c.wind = wind
		for b in get_tree().get_nodes_in_group("bead"):
			b.constant_force = Vector2(wind, 0)
	for c in bells:
		if c.travel != Vector2.ZERO:
			c.position = c.home_pos + c.travel * sin(level_t * TAU / c.period)
	for m in movers:
		var body: AnimatableBody2D = m["body"]
		body.position = m["base"] + m["travel"] * sin(level_t * TAU / m["period"])
	for sp in spinners:
		sp["body"].rotation = level_t * TAU / sp["period"]
	for s in signs:
		s["body"].rotation = s["swing"] * sin(level_t * TAU / s["period"])
	if solve_mode >= 0:
		for b in get_tree().get_nodes_in_group("bead"):
			if b.came_back(SLING):
				b.queue_free()
	if ball != null and is_instance_valid(ball):
		ball_t += delta
		still_t = still_t + delta if ball.linear_velocity.length() < 25.0 else 0.0
		var p := ball.global_position
		if path.size() < 60 and (path.is_empty() or p.distance_to(path[-1]) > 34.0):
			path.append(p)
		if p.x < -150 or p.x > W + 150 or p.y > H + 150 or still_t > 0.8 or ball_t > 9.0 or ball.came_back(SLING):
			_ball_done()

## Time slows down while the bead flies close to the chime, and for a moment after it rings.
func _update_slow_mo(delta: float) -> void:
	if solve_mode >= 0:
		return
	var want := 1.0
	if state == S.PLAY and is_instance_valid(ball) and view.follow and not won:
		for c in bells:
			var to: Vector2 = c.bell_center() - ball.position
			if c.lit and to.length() < 190.0 and ball.linear_velocity.dot(to) > 0.0:
				want = SLOW_MO
	elif state == S.PLAY and won and win_t < 0.5:
		want = SLOW_MO
	win_t += delta
	var real := delta / maxf(Engine.time_scale, 0.05)
	Engine.time_scale = lerpf(Engine.time_scale, want, 1.0 - exp(-9.0 * real))

## What the bead can hit up top: a roof you can see, the rock of the cave, or nothing at all.
func roof_body(L: Dictionary) -> Rect2:
	match int(L.get("scene", 0)):
		0:
			return Rect2()                       # open sky above the mountain gate
		1:
			return Rect2(-400, -500, W + 800, 300)   # the rock of the cave, about 9 m up
	return L["roof"]

## The aim line shows the real flight: wind changes on the way and everything that stands in the way.
func aim_points() -> Array:
	return path_points(pull)

func path_points(pl: Vector2, every := 5) -> Array:
	var out := []
	aim_winds = []
	aim_hit = null
	var p := SLING - pl
	var v := pl * POWER
	var layout: Dictionary = LEVELS[level]
	var boxes := get_tree().get_nodes_in_group("block")
	var dt := 1.0 / 120.0
	for k in range(216):
		var w := breeze(wind_time + k * dt)
		v += Vector2(w, GRAVITY) * dt
		p += v * dt
		if p.y > GROUND_Y - Ball.R or p.x > W + 60.0 or p.x < -60.0:
			break
		if k % every == every - 1:
			out.append(p)
			aim_winds.append(w)
		if roof_body(layout).grow(Ball.R).has_point(p):
			break
		if layout.get("scene", level) == 4 and p.x > W - Ball.R and p.y > roof_body(layout).end.y:
			break
		var t := level_t + (k + 1) * dt
		for b in bells:                       # the line ends at the bell it will ring
			if not b.lit:
				continue
			var hook: Vector2 = b.home_pos + b.travel * sin(t * TAU / b.period)
			var q: Vector2 = (p - hook).rotated(-b.rotation) - Vector2(0, b.cord + 34)
			if absf(q.x) < CHIME_HIT.x * 0.5 + Ball.R - 3.0 and absf(q.y) < CHIME_HIT.y * 0.5 + Ball.R - 3.0:
				aim_hit = b
				aim_off = minf(CHIME_HIT.x * 0.5 - absf(q.x), CHIME_HIT.y * 0.5 - absf(q.y))
				out.append(p)
				aim_winds.append(w)
				return out
		for coin in layout["coins"]:
			if p.distance_to(coin[0]) < Ball.R + coin[1]:
				return out
		for drum in layout.get("drums",[]):
			if drum.grow(Ball.R).has_point(p):
				return out
		for m in layout["movers"]:
			if m[0].grow(Ball.R).has_point(p - m[1]*sin(t*TAU/m[2])):
				return out
		for sp in layout.get("spinners",[]):
			var local := (p - Vector2(sp[0])).rotated(-t*TAU/sp[2]).abs()
			if minf(local.x,local.y) <= 9+Ball.R and maxf(local.x,local.y) <= sp[1]+Ball.R:
				return out
		for sign_data in layout.get("signs",[]):
			var angle := deg_to_rad(sign_data[3])*sin(t*TAU/sign_data[4])
			var local := (p - Vector2(sign_data[0])).rotated(-angle)
			if Rect2(Vector2(-sign_data[2].x*0.5,sign_data[1]),sign_data[2]).grow(Ball.R).has_point(local):
				return out
		for box in boxes:
			if Rect2(-21,-37.5,42,75).grow(Ball.R).has_point(box.to_local(p)):
				return out
		for wall in layout["walls"]:
			if wall.grow(Ball.R).has_point(p):
				return out
	return out

func _process(delta: float) -> void:
	if sling_in.is_bound():
		_read_camera_sling(delta / maxf(Engine.time_scale, 0.05))
	setup.update(delta / maxf(Engine.time_scale, 0.05))
	var real := minf(0.05, delta / maxf(Engine.time_scale, 0.05))
	hand.also = "sens %s %s" % [opt.hand_sens, opt.hand_side]
	hand.update(real, menu.panel == "set" or playing())
	rgb.update(real)
	_update_voice(real)
	if critters != null:
		critters.update(real)
	if mascot3d != null:
		# it moves its mouth while its voice plays; with the voice off it still "reads" for a moment
		var reads := state == S.INTRO and shown_t > 1.5 and shown_t < 1.5 + str(LEVELS[level]["tip"]).length() * 0.17
		mascot3d.update(hud.mascot_a, speaking() or (reads and not opt.voice))
	test_pull_t += real
	_update_light(real)
	if view != null and shot_dir == "" and demo_dir == "" and thumb_dir == "":
		var m := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
		var calm_: bool = not opt.parallax or aiming or is_instance_valid(ball) or menu.is_open() or setup.open
		lean = lean.lerp(Vector2.ZERO if calm_ else m.clamp(-Vector2.ONE, Vector2.ONE), 1.0 - exp(-3.0 * real))
		view.lean = lean
	hud.update(minf(0.05, delta / maxf(Engine.time_scale, 0.05)))
	menu.update(minf(0.05, delta / maxf(Engine.time_scale, 0.05)))
	shown_t += delta
	idle_t += delta / maxf(Engine.time_scale, 0.05)
	for r in rings:
		r["t"] += delta
	rings = rings.filter(func(r) -> bool: return r["t"] < 1.4)
	shake = maxf(0.0, shake - delta * 1.6)
	_update_slow_mo(delta)
	for pp in popups:
		pp["t"] += delta
	popups = popups.filter(func(pp) -> bool: return pp["t"] < 1.8)
	for m in motes:
		var p: Vector2 = m["p"] + (m["v"] + Vector2(wind * 0.3, 0)) * delta
		if p.y < -10:
			p = Vector2(randf() * W, H + 10)
		if p.x < -10:
			p.x = W + 10
		elif p.x > W + 10:
			p.x = -10
		m["p"] = p
		m["ph"] += delta * 2.0
	var drift := wind * 2.2 if absf(base_wind) > 1.0 else 40.0
	for i in streaks.size():
		var s: Vector2 = streaks[i]
		s += Vector2(drift, sin(s.x * 0.01 + i) * 12.0) * delta
		if s.x > W + 60:
			s.x = -60
		elif s.x < -60:
			s.x = W + 60
		streaks[i] = s
	if state == S.TITLE:
		home.update(delta)
		attract_t += delta
		if attract_t > 5.0:
			attract_t = 0.0
			chime.hit(-1.0 if randf() < 0.5 else 1.0, 0.6)
	if state == S.END and shown_t > END_BACK_TO_TITLE:
		_to_title()
	elif state != S.TITLE and state != S.END and idle_t > IDLE_BACK_TO_TITLE:
		_to_title()
	fx.queue_redraw()
	ui.queue_redraw()

# ------------------------------------------------------------------ drawing: effects and text on top of the 3D view

func _draw_fx(c: CanvasItem) -> void:
	for m in motes:
		var a: float = 0.3 + 0.3 * sin(m["ph"])
		c.draw_circle(m["p"], m["r"] * 3.5, Color(C_WARM, a * 0.12))
		c.draw_circle(m["p"], m["r"], Color(C_WARM, a + 0.2))
	if absf(wind) > 50.0 and windy():
		var length := 18.0 + absf(wind) * 0.2
		for s in streaks:
			c.draw_line(s, s + Vector2(signf(wind) * length, 0), Color(C_WARM, 0.16), 1.5)
	for r in rings:
		var k: float = r["t"] / 1.4
		c.draw_arc(view.to_screen(r["p"]), 24.0 + k * 170.0, 0, TAU, 56, Color(C_WARM, (1.0 - k) * 0.85), 3.0)
		c.draw_arc(view.to_screen(r["p"]), 10.0 + k * 110.0, 0, TAU, 48, Color(C_WARM, (1.0 - k) * 0.5), 2.0)
	for pp in popups:
		var a: float = clampf(1.8 - pp["t"], 0.0, 1.0)
		var pos: Vector2 = view.to_screen(pp["p"]) + Vector2(0, -40.0 * pp["t"])
		c.draw_string(font_title, pos + Vector2(2, 2), pp["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.08, 0.11, 0.18, a * 0.7))
		c.draw_string(font_title, pos, pp["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(C_WARM, a))

func _wrap(s: String, width: float, size: int) -> Array:
	var out := []
	for para in s.split("\n"):
		var line := ""
		for ch in para:
			if "，。！？、；：）」…".contains(ch):      # never starts a line
				if line == "" and out.size() > 0:
					out[out.size() - 1] += ch
				else:
					line += ch
				continue
			if line != "" and font_ui.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				out.append(line)
				line = ""
			line += ch
		out.append(line)
	return out

func _center(c: CanvasItem, s: String, y: float, size: int, col: Color, f: Font = null) -> void:
	var font: Font = f if f != null else font_ui
	c.draw_string(font, Vector2(2, y + 2), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(0.08, 0.11, 0.18, col.a * 0.7))
	c.draw_string(font, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)

func sling_words() -> bool:
	return SLINGSHOT_TEXT or sling_seen < 1.5

func _star_text(n: int) -> String:
	var s := ""
	for i in BALLS_PER_LEVEL:
		s += "★" if i < n else "☆"
	return s

func _overlay(c: CanvasItem, alpha: float, title: String, lines: Array, hint: String, top := "") -> void:
	c.draw_rect(Rect2(0, 0, W, H), Color(C_BLUE, alpha))
	var y := 210.0
	if top != "":
		_center(c, top, y - 70, 24, C_XUAN)
	_center(c, title, y + 20, 64 if top == "" else 88, C_WARM, font_title)
	c.draw_line(Vector2(W / 2 - 160, y + 52), Vector2(W / 2 + 160, y + 52), Color(C_XUAN, 0.7), 1.5)
	c.draw_circle(Vector2(W / 2, y + 52), 4.0, C_XUAN)
	y += 110.0
	for line in lines:
		var size := 26
		var col := C_BEIGE
		var text: String = line
		if text.begins_with("#"):
			text = text.substr(1)
			size = 40
			col = C_WARM
		for l in _wrap(text, 820.0, size):
			_center(c, l, y, size, col)
			y += size + 16.0
	if sling_words():
		hint = hint.replace("点击任意处", "拉一下弹弓").replace("点击", "拉一下弹弓")
	if hint != "":
		var a := 0.55 + 0.45 * sin(shown_t * 3.0)
		_center(c, "— " + hint + " —", y + 34, 24, Color(C_WARM, a))

## Gold ring with four small points, round the wind chime.
func _target(c: CanvasItem, p: Vector2, r: float, size_: float) -> void:
	var beat := 0.5 + 0.5 * sin(shown_t * 3.2)
	var rr := r * (1.0 + 0.07 * beat)
	var gold := Color("ffd678", 0.65 + 0.35 * beat)
	c.draw_arc(p, rr, 0, TAU, 56, Color(0.05, 0.04, 0.06, 0.8), 5.5 * size_, true)
	c.draw_arc(p, rr, 0, TAU, 56, gold, 2.2 * size_, true)
	for a in 4:
		var d := Vector2.from_angle(a * PI / 2 + PI / 4)
		var s := Vector2(-d.y, d.x)
		c.draw_colored_polygon(PackedVector2Array([p + d * (rr - 2.0), p + d * (rr + 11.0 * size_) + s * 5.0 * size_, p + d * (rr + 11.0 * size_) - s * 5.0 * size_]), gold)

## The strength of the pull, in the colours of the RGB light.
func _power_bar(c: CanvasItem, mid: Vector2, s: float, wide := 300.0, word := true) -> void:
	var r := Rect2(mid.x - wide / 2, mid.y - 6, wide, 12)
	c.draw_rect(r.grow(3), Color(0.02, 0.03, 0.05, 0.7))
	var n := 30
	for i in n:
		var x := float(i) / n
		if x > s:
			break
		c.draw_rect(Rect2(r.position.x + r.size.x * x, r.position.y, r.size.x / n + 0.5, r.size.y), power_colour(x))
	c.draw_rect(Rect2(r.position.x + r.size.x * fire_min() / MAX_PULL - 1, r.position.y - 4, 2, r.size.y + 8), Color(1, 1, 1, 0.6))
	if word:
		c.draw_string(font_ui, Vector2(r.position.x - 64, r.position.y + 12), "力度", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(C_WARM, 0.9))
	c.draw_string(font_ui, Vector2(r.end.x + 12, r.position.y + 12), "%d%%" % roundi(clampf(s, 0.0, 1.0) * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, power_colour(s).lightened(0.2))

func _draw_ui(c: CanvasItem) -> void:
	if state == S.PLAY:
		hud.draw_play(c)
	if view != null and view.eye_mode:
		# a breathing gold ring shows where the chime hangs, also when something stands before it
		for b in bells:
			var at: Vector3 = view.bell_spot(b)
			if not b.lit or view.cam.is_position_behind(at):
				continue
			if strong() and b == aim_hit:
				c.draw_circle(view.cam.unproject_position(at), absf(view.cam.unproject_position(at + view.cam.global_transform.basis.y * 0.78).y - view.cam.unproject_position(at).y), Color(1.0, 0.8, 0.4, 0.28))
			_target(c, view.cam.unproject_position(at), absf(view.cam.unproject_position(at + view.cam.global_transform.basis.y * 0.78).y - view.cam.unproject_position(at).y), 1.0)
		# small side picture, so the distance can still be judged
		var r := Rect2(W - 438, H - 254, 416, 234)
		c.draw_rect(r.grow(3), Color(0.02, 0.03, 0.04, 0.9))
		c.draw_texture_rect(view.side_view.get_texture(), r, false)
		var k := r.size / Vector2(view.side_view.size)
		for b in bells:
			if b.lit:
				_target(c, r.position + view.side_cam.unproject_position(view.bell_spot(b)) * k, 22.0, 0.7)
				if strong() and b == aim_hit:       # this pull will ring it
					c.draw_circle(r.position + view.side_cam.unproject_position(view.bell_spot(b)) * k, 21.0, Color(1.0, 0.8, 0.4, 0.4))
		for p in last_path:
			var q: Vector2 = r.position + view.side_cam.unproject_position(view.p3(p)) * k
			if r.grow(-4).has_point(q):
				c.draw_circle(q, 4.0, Color(0.08, 0.11, 0.18, 0.6))
				c.draw_circle(q, 2.6, Color("ff8a3c", 0.9))
		if last_path.size() > 0:
			c.draw_rect(Rect2(r.position + Vector2(48, 0), Vector2(112, 26)), Color(C_BLUE, 0.6))
			c.draw_circle(r.position + Vector2(62, 13), 4.0, Color("ff8a3c"))
			c.draw_string(font_ui, r.position + Vector2(72, 19), "上一球路线", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(C_WARM, 0.95))
		if aiming and pull.length() >= FIRE_PULL:
			var weak := not strong()
			var pts := aim_points()
			for i in pts.size():
				var q: Vector2 = r.position + view.side_cam.unproject_position(view.p3(pts[i])) * k
				if not r.grow(-4).has_point(q):
					continue
				if weak:                          # not far enough yet: a faint line
					c.draw_circle(q, 1.8, Color(1, 1, 1, 0.5))
					continue
				c.draw_circle(q, 4.0, Color(0.03, 0.04, 0.06, 0.75))
				c.draw_circle(q, 2.6, Color.WHITE if absf(aim_winds[i]) < 15.0 else (Hud.FWD if aim_winds[i] > 0.0 else Hud.BACK))
		c.draw_rect(r.grow(3), Color(Hud.GOLD, 0.75), false, 1.2)
		c.draw_rect(Rect2(r.position, Vector2(44, 26)), Color(C_BLUE, 0.6))
		c.draw_string(font_ui, r.position + Vector2(7, 19), "侧面", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(C_WARM, 0.95))
	if state == S.PLAY and aiming and pull.length() > 4.0:
		_power_bar(c, Vector2(W / 2, H - 40), pull.length() / MAX_PULL)
	if state == S.PLAY and aiming and pull.length() >= FIRE_PULL and not strong():
		c.draw_string_outline(font_ui, Vector2(W / 2 - 200, H - 58), "再拉多一点，过了白线才会射", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, 5, Color(0.02, 0.03, 0.05, 0.8))
		c.draw_string(font_ui, Vector2(W / 2 - 200, H - 58), "再拉多一点，过了白线才会射", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(C_WARM, 0.95))
	if state == S.PLAY and aiming and put_back:
		var r := Rect2(W / 2 - 190, H - 92, 380, 50)
		c.draw_rect(r, Color(C_BEIGE, 0.88))
		c.draw_rect(r, C_WOOD, false, 1.5)
		c.draw_string(font_ui, r.position + Vector2(0, 33), "已放回原位，不会射出", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, C_BLUE)
	match state:
		S.TITLE:
			home.draw(c)
			if setup.open:
				setup.draw(c)
		S.INTRO:
			hud.draw_intro(c)
		S.RESULT:
			hud.draw_result(c)
		S.END:
			hud.draw_end(c)
	if state != S.TITLE:
		hud.draw_bars(c)
		hud.draw_mascot(c)
	menu.draw(c)
	var left := IDLE_BACK_TO_TITLE - idle_t
	if state in [S.INTRO, S.PLAY, S.RESULT] and left < 10.0:
		var r := Rect2(W / 2 - 250, 24, 500, 54)
		c.draw_rect(r, Color(C_BEIGE, 0.92))
		c.draw_rect(r, C_WOOD, false, 1.5)
		c.draw_string(font_ui, r.position + Vector2(0, 35), "还在玩吗？%d 秒后回到主页，%s就继续" % [ceili(maxf(0.0, left)), "拉一下弹弓" if sling_words() else "动一下"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, C_BLUE)

# ------------------------------------------------------------------ testing helpers

## godot --path . -- --solve=N : fires many beads at once in round N (0-4) and prints which shots ring the chime.
func _run_solver() -> void:
	_build_level(solve_mode)
	state = S.PLAY
	var n := 0
	var waves := 5
	for wave in waves:                     # different moments, so wind, signs and sliding bells are all tested
		if wave > 0:
			await get_tree().create_timer(2.1).timeout
		for ang in range(-85, 21, 3):
			for pw in range(40, 101, 6):
				var pl := Vector2.from_angle(deg_to_rad(ang)) * MAX_PULL * pw / 100.0
				var b := Ball.new()
				b.position = SLING - pl
				b.set_meta("shot", "w%d %d/%d" % [wave, -ang, pw])
				world.add_child(b)
				b.bumped.connect(_on_ball_bumped.bind(b))
				b.linear_velocity = pl * POWER
				b.constant_force = Vector2(wind, 0)
				n += 1
	await get_tree().create_timer(8.0).timeout
	for k in bells.size():
		var per := []
		for wave in waves:
			per.append(solve_hits.keys().filter(func(x) -> bool: return x.ends_with("bell%d" % (k + 1)) and x.begins_with("w%d " % wave)).size())
		print("SOLVE act %d bell %d: hits per moment %s of %d shots" % [solve_mode + 1, k + 1, str(per), n / waves])
	get_tree().quit()

## Looks for a pull that rings bell b when it is fired right now. Uses the same flight as the aim line.
func find_shot(b: Node2D) -> Vector2:
	# a good shot still rings the bell when it is pulled a little wrong, so count the neighbours too
	var good := {}
	for ang in range(-82, 14, 2):
		for pw in range(72, 101, 4):          # like the camera: 70 % and more
			path_points(Vector2.from_angle(deg_to_rad(ang)) * MAX_PULL * pw / 100.0)
			if aim_hit == b:
				good[Vector2i(ang, pw)] = true
	var best := Vector2.ZERO
	var most := -1
	for g in good:
		var n := 0
		for dx in [-4, -2, 0, 2, 4]:
			for dy in [-4, 0, 4]:
				if good.has(g + Vector2i(dx, dy)):
					n += 1
		if n > most:
			most = n
			best = Vector2.from_angle(deg_to_rad(g.x)) * MAX_PULL * g.y / 100.0
	return best

## godot --path . -- --shot=DIR : saves screenshots of every screen.
func _run_shots() -> void:
	var cam_was: bool = view.first_person
	for i in LEVELS.size():
		home.show_scene(i)
		home.scene_t = 0.0
		home.fade = 0.0
		await get_tree().create_timer(2.2).timeout
		await _shot("t%d.png" % (i + 1))
		_build_level(i)
		_enter_intro()
		await get_tree().create_timer(3.4).timeout
		await _shot("i%d.png" % (i + 1))
		state = S.PLAY
		view.first_person = false
		await get_tree().create_timer(2.6).timeout
		await _shot("s%d.png" % (i + 1))
		view.first_person = true
		aiming = true
		pull = find_shot(chime)
		if pull == Vector2.ZERO:
			pull = Vector2.from_angle(deg_to_rad(-38)) * 130.0
		await get_tree().create_timer(1.6).timeout
		await _shot("e%d.png" % (i + 1))
		pull = Vector2.ZERO
		aiming = false
		if i == 1:
			menu.open_pause()
			await get_tree().create_timer(0.8).timeout
			await _shot("pause.png")
			menu.panel = "pick"
			menu.from_title = false
			menu.t = 0.0
			await get_tree().create_timer(1.2).timeout
			await _shot("pick_game.png")
			menu.open_settings(false)
			await get_tree().create_timer(0.8).timeout
			await _shot("set_game.png")
			menu.close()
			# the long bell next to the end wall: hit it hard again and again, it must stay in front of the wall
			var far := 0.0
			var b3: Node2D = bells[2]
			for k in 40:
				if k % 4 == 0:
					b3.hit(1.0, 1.25)
				await get_tree().create_timer(0.08).timeout
				far = maxf(far, b3.bell_center().x)
			print("WALL act 2: bell 3 swings to x=%.0f at most (wall at %.0f), camera x=%.2f m (wall at 12.8)" % [far, W, view.cam.global_position.x])
			await _shot("wall.png")
		print("FPS act %d: %d" % [i + 1, Engine.get_frames_per_second()])
		state = S.TITLE
	view.first_person = cam_was
	idle_t = 0.0
	home.open_help()
	await get_tree().create_timer(1.0).timeout
	await _shot("help.png")
	home.help = false
	opt.rgb = true
	menu.open_settings(true)
	test_pull = 0.62
	test_pull_t = 0.0
	for k in 12:
		test_pull_t = 0.0
		await get_tree().create_timer(0.1).timeout
	await _shot("set.png")
	menu.close()
	opt.rgb = false
	best.assign([3, 2, 0, 1, 0])
	menu.open_picker(true)
	menu.hover = "L2"
	await get_tree().create_timer(1.6).timeout
	await _shot("pick.png")
	menu.close()
	stars.assign([3, 2, 3, 2, 1])
	state = S.PLAY
	_show_result(true)
	await get_tree().create_timer(2.0).timeout
	await _shot("result.png")
	state = S.END
	shown_t = 0.0
	await get_tree().create_timer(3.0).timeout
	await _shot("end.png")
	get_tree().quit()

## godot --path . -- --closeup=DIR : close pictures of the wind chime in every round, to check its details.
var closeup := false
var critter_shots := false
var crowbox := false
var critter_move := false

## godot --path . -- --critmove=DIR : the crow's wing beats picture by picture (gate act), and the cat bristling,
## then lying alert, then asleep again (old street act).
func _run_critter_move() -> void:
	_build_level(0)
	state = S.PLAY
	await get_tree().create_timer(1.5).timeout
	view.hold_cam = true
	var c: Dictionary = critters.list[0]
	var h: Vector3 = c["home"]
	view.cam.fov = 42.0
	view.cam.look_at_from_position(h + Vector3(-0.4, 0.5, 2.2), h + Vector3(0.1, 0.45, 0), Vector3.UP)
	critters._react(c, Vector2(300, -100))
	for k in 8:
		await get_tree().create_timer(0.07).timeout
		await _shot("m_crow_%d.png" % k)
		print("CROW frame ", k, " ", c["pic"], " t=", snappedf(c["mode_t"], 0.01))
	_build_level(1)
	state = S.PLAY
	await get_tree().create_timer(1.5).timeout
	c = critters.list[0]
	h = c["home"]
	view.cam.fov = 32.0
	view.cam.look_at_from_position(h + Vector3(-1.0, 0.45, 1.6), h + Vector3(0, 0.22, 0), Vector3.UP)
	critters._react(c, Vector2(300, -100))
	for k in 3:
		await get_tree().create_timer([0.45, 1.8, 3.2][k]).timeout
		await _shot("m_cat_%d.png" % k)
		print("CAT ", k, " ", c["mode"], " ", c["pic"])
	view.hold_cam = false
	get_tree().quit()

## godot --path . -- --crowbox=DIR : snow act, knock the boxes under the crow over; it must fly off and stay away.
func _run_crowbox() -> void:
	_build_level(4)
	state = S.PLAY
	await get_tree().create_timer(1.5).timeout
	view.hold_cam = true
	var h: Vector3 = critters.list[0]["home"]
	view.cam.fov = 40.0
	view.cam.look_at_from_position(h + Vector3(-1.4, 0.3, 2.6), h + Vector3(0, -0.4, 0), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("b0_before.png")
	for b in get_tree().get_nodes_in_group("block"):
		if (b as Node2D).position.y < 600:
			(b as RigidBody2D).apply_central_impulse(Vector2(260, -40))
	await get_tree().create_timer(0.5).timeout
	await _shot("b1_pushed.png")
	await get_tree().create_timer(1.5).timeout
	await _shot("b2_after.png")
	await get_tree().create_timer(8.0).timeout
	await _shot("b3_later.png")
	print("CROW gone=", critters.list[0]["gone"], " visible=", critters.list[0]["node"].visible)
	get_tree().quit()

## godot --path . -- --critters=DIR : each act, the normal view, then every animal before and just after a hit.
func _run_critter_shots() -> void:
	for i in LEVELS.size():
		_build_level(i)
		state = S.PLAY
		await get_tree().create_timer(1.5).timeout
		await _shot("k%d_view.png" % (i + 1))
		view.hold_cam = true
		var n := 0
		for c in critters.list:
			var h: Vector3 = c["home"]
			view.cam.fov = 32.0
			view.cam.look_at_from_position(h + Vector3(-1.0, 0.45, 1.6), h + Vector3(0, 0.22, 0), Vector3.UP)
			await get_tree().create_timer(0.4).timeout
			await _shot("k%d_%d_a.png" % [i + 1, n])
			critters._react(c, Vector2(300, -100))
			await get_tree().create_timer(0.4 if c["kind"] != "crow" else 0.6).timeout
			await _shot("k%d_%d_b.png" % [i + 1, n])
			n += 1
		view.hold_cam = false
	get_tree().quit()
func _run_closeup() -> void:
	for i in LEVELS.size():
		_build_level(i)
		state = S.PLAY
		await get_tree().create_timer(1.5).timeout
		view.hold_cam = true
		var b: Vector3 = view.bell_spot(chime)
		for k in 3:
			var from: Vector3 = b + [Vector3(0.25, 0.25, 2.1), Vector3(-0.9, -0.15, 1.0), Vector3(0.15, -0.5, 1.1)][k]
			view.cam.fov = 30.0
			view.cam.look_at_from_position(from, b + Vector3(0, float([-0.15, 0.0, -0.62][k]), 0), Vector3.UP)
			await get_tree().create_timer(0.6).timeout
			await _shot("c%d_%d.png" % [i + 1, k])
		view.hold_cam = false
		var f0 := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_msec()
		await get_tree().create_timer(4.0).timeout
		print("AVG FPS act %d: %.0f" % [i + 1, (Engine.get_frames_drawn() - f0) * 1000.0 / (Time.get_ticks_msec() - t0)])
	get_tree().quit()

func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join(file))

## godot --path . --write-movie out.avi --fixed-fps 60 -- --demo=DIR : plays every round by itself.
## With --demo=DIR it also saves a picture every 0.2 s of each flight into DIR.
func _run_demo() -> void:
	await get_tree().create_timer(4.0, true, false, true).timeout
	for i in LEVELS.size():
		_build_level(i)
		_enter_intro()
		await get_tree().create_timer(4.2, true, false, true).timeout
		state = S.PLAY
		await get_tree().create_timer(2.6, true, false, true).timeout
		while state == S.PLAY and not won and balls_left > 0:
			_pick_target()
			var full := Vector2.ZERO
			while full == Vector2.ZERO and state == S.PLAY:
				full = find_shot(chime)
				await get_tree().process_frame
			aiming = true
			for k in 70:
				pull = full * smoothstep(0.0, 1.0, k / 55.0)
				await get_tree().process_frame
			for k in 240:                      # the moment has moved on: aim again right before letting go
				var again := find_shot(chime)
				if again != Vector2.ZERO:
					full = again
					break
				await get_tree().physics_frame
			aiming = false
			pull = full
			_fire()
			pull = Vector2.ZERO
			while ball != null and state == S.PLAY and not won:
				await get_tree().process_frame
			await get_tree().create_timer(0.7, true, false, true).timeout
		print("DEMO act %d: won=%s bells=%d/%d beads left=%d stars=%d" % [i + 1, won, rung_count, bells.size(), balls_left, stars[i]])
		await get_tree().create_timer(5.0, true, false, true).timeout
	state = S.END
	shown_t = 0.0
	await get_tree().create_timer(4.0, true, false, true).timeout
	get_tree().quit()

## godot --path . -- --thumbs=DIR : saves one clean picture of every place for the level picker.
func _run_thumbs() -> void:
	ui.visible = false
	fx.visible = false
	for i in LEVELS.size():
		home.show_scene(i)
		home.fade = 0.0
		home.scene_t = 0.0
		await get_tree().create_timer(2.5).timeout
		await _shot_to(thumb_dir, "l%d.png" % (i + 1))
	get_tree().quit()

func _shot_to(dir: String, file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))
