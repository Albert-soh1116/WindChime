# 风铃弹珠 · 听风

拉弓，听风，敲响风铃。一个 3D 弹弓小游戏，用 Godot 做的，是互动展览《器语无声》的一部分。

![标题画面](docs/title.jpg)

## 直接玩（Windows）

**[点这里下载游戏 WindChime_Game.zip](../../releases/latest/download/WindChime_Game.zip)**，先解压，再双击 `WindChime.exe`。

> 绿色按钮 Code → Download ZIP 下载的是源文件，给想修改游戏的人用。只想玩，请用上面的链接。

不用安装别的东西。需要 64 位 Windows，最好有独立显卡。
程序没有付费签名，第一次打开时 Windows 可能会显示「已保护你的电脑」。请只从这个页面下载。

按住鼠标往后拉，松手发射。F11 切换全屏，Alt + F4 关掉。

## 五关

| 关卡 | 风铃 | 玩法 |
|---|---|---|
| 雾隐山门 | 1 | 微风，先练手 |
| 暮雨老街 | 3 | 招牌会挡路，大鼓能把珠子弹上去 |
| 悬崖栈道 | 2 | 顺风、逆风、停风，一直循环 |
| 地宫石窟 | 3 | 照顺序敲，第二个会移动 |
| 雪顶古寺 | 3 | 风最强，最后会完全停 |

![五关画面](docs/screens.jpg)

## 游戏设置

主页按「游戏设置」，或游戏里按 退出 → 游戏设置：

- **操作方式**：鼠标、真弹弓、手势（用摄像头认你的手，捏住手指拉弓、张开发射，可以选左手或右手、调灵敏度，还在测试中。下载版 v1.3 的手势还是旧的，新的要从源文件运行）
- **画面**：第一视角或侧面，镜头跟着珠子飞，画面和风铃跟着鼠标动
- **RGB 灯**：接上 Arduino 灯，颜色跟着拉弓的力度，青 → 黄 → 橙 → 红。[Arduino 程序和接线图](camera_sling/WindChime_RGB)（还没用真的灯测过）

## 真弹弓（可选）

可以用真的弹弓加一个摄像头来玩，做法在 [使用说明](camera_sling/使用说明.txt)。
画面只在自己的电脑里分析，不录影、不上传。这部分还在测试中。

## 修改游戏

用 Godot 4.7 打开（导入）这个文件夹，等它把图片和声音准备好，再按 ▶ 运行。也可以双击 `Play.bat`，第一次会先准备几分钟。
手势、真弹弓和 RGB 灯要先装 Python，再运行：`pip install mediapipe opencv-contrib-python pillow numpy pyserial`
场景是运行时用代码搭出来的，所以编辑画面里看起来是空的。
关卡在 `main.gd` 的 `LEVELS`，场景在 `places.gd`，灯光在 `view3d.gd`。更多说明在 [README.txt](README.txt)。

## 素材来源

- 3D 模型和材质：[Poly Haven](https://polyhaven.com)（CC0）
- 老街、山门、背景和石像：AI 生成的图片
- 声音和音乐：`tools/gen_audio.py` 生成
- 乌鸦叫、拍翅膀、猫哈气：[BigSoundBank](https://bigsoundbank.com)（Joseph Sardin，CC0），#3463、#0840、#1881，用 `tools/critters_sounds.py` 剪成游戏音效
- 乌鸦和橘猫：AI 生成的写实图片
- 兔子吉祥物和 PT UM 钥匙扣：用 Blender 为这个项目制作（`tools/mascot_blender.py`、`tools/keychain_blender.py`）
- 兔子讲解声音：微软 Edge 朗读（晓伊 Xiaoyi）生成
- 认手的模型：[Google MediaPipe](https://github.com/google-ai-edge/mediapipe)（Apache 2.0）
- 游戏引擎：[Godot Engine](https://godotengine.org)（MIT）
