风铃弹珠 · 听风  (Wind Chime Slingshot, five-places version, 17 Dec)
===================================================================

Front page with pictures: README.md

START
- Double-click Play.bat. Needs Godot 4.7 and a graphics card with Vulkan support.
- Mouse, touchscreen or the camera slingshot.

THE FIVE ACTS (beads = number of bells + 2; LEVELS at the top of main.gd)
  第一幕 雾隐山门  mountain gate    1 bell, light steady wind, a post in the way
  第二幕 暮雨老街  old street       3 bells in any order, no wind, swinging shop sign, drum that throws the bead up
  第三幕 悬崖栈道  cliff path       2 bells, wind: 4 s from behind, 4 s against, 2 s calm, repeat; swinging sign
  第四幕 地宫石窟  cave             3 bells in order 1-2-3 (the shining one), no. 2 slides along a rail, no wind
  终幕   雪顶古寺  snow temple      3 bells, strongest wind, turns every 3 s, stops for good after 15 s
- One bead may ring several bells. 0/1/2 misses = 3/2/1 stars. Max 15 (12 = 大奖, 8 = 小礼物, see PRIZES).
- Aim dots show the real flight: gold = wind from behind there, blue = against, white = calm.
- Gauge at the top left: wind now, seconds until it turns, what comes next.

REAL SLINGSHOT WITH A CAMERA (optional)
- Home page, button 弹弓设定: live camera picture and the four setup steps inside the game (sling_setup.gd).
  Green lamp on the button = connected. Full guide in Chinese: camera_sling/使用说明.txt
- Spare way with its own window: Play_with_camera.bat. Use only one of the two at a time.
- The normal Play.bat with the mouse works as before.

LEVEL PICKER
- Home page button 选择关卡: five cards, start any act. Card pictures: art/levels (made with --thumbs=DIR).

COURSE (Chinese, for beginners)
- docs/教程/00_从这里开始.md

STAFF KEYS
- 1-5  jump to an act (testing)
- Esc  pause panel (continue / restart / choose act / home page); the 退出 button at the top right does the same
- R    restart the current round
- F11  switch fullscreen / window
- V    first-person aiming on / off
- C    follow camera on / off
- M    mute / unmute all sound

CHANGE SETTINGS (main.gd)
- LEVELS: "bells" (at, cord, move, period), "order", "wind_plan" [[seconds, force], ...], "calm_after" (seconds), story, tip
- AIM_SECONDS  length of the aim line.  CHIME_HIT  size of the hit zone.  SLOW_MO  slow motion near a bell.
- FOLLOW_CAM, FIRST_PERSON, MUSIC_DB, GAME_TITLE, PRIZES
- SLINGSHOT_TEXT false = texts for mouse or touchscreen.
- Light and fog of every place: LOOKS at the top of view3d.gd. The places themselves: places.gd. Texts on screen: hud.gd, home.gd.
- Slow computer: the game switches fog and mirror off by itself after some seconds.

TEST TOOLS
- godot --headless --fixed-fps 120 --path . -- --solve=0   (0-4) checks that a round can be won
- godot --path . -- --shot=C:/some/folder                  saves screenshots of every screen
- godot --path . --write-movie out.avi --fixed-fps 60 -- --demo=C:/some/folder   records a self-playing video

PHOTO BUILDINGS
- The old street and the mountain gate are pictures pressed into real depth: art/street_a, street_b, gate (.jpg = picture,
  _h.png = red: how far it stands out, green: what is cut away). Placed with facade() in places.gd, look in facade.gdshader
  (base = own light, lit = light of the lamps, bump = roughness of the surface).

EXPORT AGAIN (Windows program)
In Godot: Project > Export > Windows > Export Project, turn "Export With Debug" off, save as ../WindChime_Game/WindChime.exe.
The folder WindChime_Game/camera_sling holds the packed camera program. It only has to be made again when sling_camera.py changes:
  pyinstaller --noconsole --onedir --name sling_camera sling_camera.py

CREDITS
- Street and gate pictures: made with ChatGPT for this project. Height maps: Depth Anything V2 Small (Apache 2.0), not part of the game.
- 3D rocks, trees, furniture, ground and wood photos: Poly Haven (polyhaven.com), CC0: free for any use.
- Backgrounds, stone guardian: AI-made pictures of this project. No material from any existing game.
- Sounds and music: made by tools/gen_audio.py. Own music: put music.mp3 or music.ogg in this folder.
