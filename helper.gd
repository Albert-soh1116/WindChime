extends RefCounted
## One small program that runs unseen next to the game: camera_sling/<name>.py (or .exe in the exported game).
## Used for the hand tracker (hand_camera) and the RGB light (rgb_light). Starts it, keeps it alive, reads its state.
## Everything stays on this computer (127.0.0.1). When the game closes, the program stops by itself.

var name := ""
var cmd_port := 0
var state_port := 0
var on := false            # wanted by the settings
var pid := -1
var out := PacketPeerUDP.new()
var inp := PacketPeerUDP.new()
var info := {}             # last state sent by the program
var last_info := -99.0
var t := 0.0
var beat := 0.0
var started := 0.0
var tex: ImageTexture      # small live picture (hand tracker, only while the settings page is open)
var problem := ""
var also := ""             # one more line sent with every sign of life, such as "sens high"
var extra: Array = []      # more words for the program (tests use other ports)

func _init(n: String, cmd: int, st: int) -> void:
	name = n
	cmd_port = cmd
	state_port = st

## The program answers: it runs and talks to the game.
func alive() -> bool:
	return on and t - last_info < 2.5 and str(info.get("error", "")) == ""

func start() -> void:
	on = true
	problem = ""
	if not inp.is_bound() and inp.bind(state_port, "127.0.0.1", 1 << 20) != OK:
		problem = "另一个风铃弹珠游戏还开着，请先关掉它"
		return
	if not out.is_socket_connected():
		out.connect_to_host("127.0.0.1", cmd_port)
	send("alive 0")
	if pid > 0 and OS.is_process_running(pid):
		return
	started = t
	info = {}
	var packed := OS.get_executable_path().get_base_dir().path_join("camera_sling/%s.exe" % name)
	if FileAccess.file_exists(packed):
		pid = OS.create_process(packed, ["--game"] + extra)
	elif OS.has_feature("template"):
		pid = -1
	else:
		pid = OS.create_process("python", [ProjectSettings.globalize_path("res://camera_sling/%s.py" % name), "--game"] + extra)
	if pid <= 0:
		problem = "找不到 camera_sling 文件夹里的 %s" % name if OS.has_feature("template") else "打不开 %s：这台电脑还没有安装 Python" % name

func stop() -> void:
	if on or pid > 0:
		send("quit")
	on = false
	pid = -1
	info = {}
	tex = null
	last_info = -99.0

func send(s: String) -> void:
	if out.is_socket_connected():
		out.put_packet(s.to_utf8_buffer())

## watching = the settings page is open and wants the live picture.
func update(delta: float, watching := false) -> void:
	t += delta
	if not on or not inp.is_bound():
		return
	beat += delta
	if beat > 0.5:
		beat = 0.0
		send("alive 1" if watching else "alive 0")
		if also != "":
			send(also)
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
				if str(d.get("error", "")) != "":
					problem = str(d["error"]).left(110)
	if watching and jpg.size() > 0:
		var img := Image.new()
		if img.load_jpg_from_buffer(jpg) == OK:
			if tex == null or Vector2i(tex.get_size()) != img.get_size():
				tex = ImageTexture.create_from_image(img)
			else:
				tex.update(img)
	# the program closed by itself (camera unplugged, crash): try again now and then
	if pid > 0 and t - last_info > 4.0 and t - started > 6.0 and not OS.is_process_running(pid):
		pid = -1
	if pid <= 0 and t - started > 8.0:
		var why := problem
		start()
		if problem == "":
			problem = why
