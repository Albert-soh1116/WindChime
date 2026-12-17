# 风铃弹珠 · 听风

拉弓，听风，敲响风铃。一个 3D 弹弓小游戏，用 Godot 做的，是互动展览《器语无声》的一部分。

![标题画面](docs/title.jpg)

## 直接玩（Windows）

1. 到 [Releases](../../releases/latest) 下载 `WindChime_Game.zip`
2. 先解压，再双击 `WindChime.exe`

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

## 真弹弓（可选）

可以用真的弹弓加一个摄像头来玩，做法在 [使用说明](camera_sling/使用说明.txt)。
画面只在自己的电脑里分析，不录影、不上传。这部分还在测试中。

## 修改游戏

用 Godot 4.7 打开这个文件夹，按 ▶ 运行。场景是运行时用代码搭出来的，所以编辑画面里看起来是空的。
关卡在 `main.gd` 的 `LEVELS`，场景在 `places.gd`，灯光在 `view3d.gd`。更多说明在 [README.txt](README.txt)。

## 素材来源

- 3D 模型和材质：[Poly Haven](https://polyhaven.com)（CC0）
- 老街、山门、背景和石像：AI 生成的图片
- 声音和音乐：`tools/gen_audio.py` 生成
- 游戏引擎：[Godot Engine](https://godotengine.org)（MIT）
