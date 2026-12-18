# 第 9 课：测试、导出、GitHub

**这一课学完：** 改完游戏后，知道怎么检查、怎么变成能双击的程序、怎么放上 GitHub。

```mermaid
flowchart LR
  A[在 Godot 改] --> B[按 ▶ 自己玩]
  B --> C[自动检查]
  C --> D[导出成 WindChime.exe]
  D --> E[上传 GitHub]
```

## 1. 三个自动检查工具

都在项目文件夹的终端里打（文件夹空白处按右键 →「在终端中打开」）。前面都是：
```
& "C:\Program Files\Godot\Godot.exe.exe" --path .
```
后面再接不同的尾巴：

| 尾巴 | 做什么 | 什么时候用 |
|---|---|---|
| `--headless --fixed-fps 120 -- --solve=0` | 第 1 关试射几百发，看打不打得到（`0`～`4` 是五关） | 改了风铃、墙、风 |
| `-- --shot=C:/temp/shots` | 每个画面自动截图，存到那个文件夹（文件夹要先建好） | 改了文字、按钮、画面 |
| `--headless -- --demo=none` | 电脑自己把五关打一遍，印出几颗星 | 上传前的总检查 |

完整例子：
```
& "C:\Program Files\Godot\Godot.exe.exe" --headless --path . -- --demo=none
```
看到五行 `DEMO act 1: won=true ... stars=3` 就是全部通关。最后一行如果是 `resources still in use at exit`，那是关闭时的小提示，不用理。

## 2. 导出成 Windows 程序

导出 = 把整个游戏打包成一个 `WindChime.exe`，别的电脑不用装 Godot 也能玩。

1. Godot 上方菜单：**项目 → 导出…**
2. 左边选 **Windows**（已经设定好了）。
3. 按下方的 **导出项目…**
4. 存档位置选 `WindChime_Game` 文件夹里的 `WindChime.exe`，盖掉旧的。
5. 把 **Export With Debug（带调试导出）** 的勾**取消**。
6. 按保存，等一两分钟。

`WindChime_Game` 里的 `camera_sling` 文件夹（打包好的摄像头程序）要和 `WindChime.exe` 放在一起，不用重做。

导出版一打开就是全屏。按 `F11` 变窗口，`Alt+F4` 关掉。

## 3. 放上 GitHub

GitHub 上有两样东西：
- **源文件**（项目主页）：想改游戏的人看的
- **下载包**（Releases）：`WindChime_Game.zip`，想玩的人下载的

你改完、试玩过，跟 Gaming 说 **「更新 GitHub」**，再说一句改了什么。Gaming 会：
1. 跑上面的自动检查
2. 重新导出、重新打包 zip
3. 用 Windows Defender 扫病毒
4. 检查有没有个人资料
5. 上传源文件，发一个新的下载版本

下载链接一直是同一个：https://github.com/Albert-soh1116/WindChime/releases/latest

GitHub 不会自动同步，你不说「更新 GitHub」，它就保持旧版。这样改到一半的东西别人看不到。

## 4. 换电脑去展览

1. 拷 `WindChime_Game.zip`（或从 GitHub 下载），**先解压**再双击。
2. 第一次打开可能跳出蓝色「已保护你的电脑」：按「更多信息」→「仍要运行」。
3. 到了现场：照第 8 课设定真弹弓，再完整玩一次。
4. 展出时把 Godot 和其他程序关掉，画面会比较顺。
