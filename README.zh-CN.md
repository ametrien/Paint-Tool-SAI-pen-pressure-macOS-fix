# 在 Mac 上使用 PaintTool SAI 2：笔压与延时摄影

[English](README.md) · [Русский](README.ru.md) · **中文**

[![release](https://img.shields.io/github/v/release/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix?include_prereleases&sort=semver)](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)
[![license](https://img.shields.io/github/license/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix)](LICENSE)

**PaintTool SAI Ver.2** macOS 版：一款适用于连接数位板的 Mac 的应用，可将**真实的笔压**传递给 SAI，
并能在您绘画时录制**画布延时摄影**。免费、开源。

<p align="center">
  <img src="docs/assets/screenshots/sai-on-mac.png" alt="在 MacBook 上运行的 PaintTool SAI Ver.2，旁边是 SAI Pen Pressure，画布上有一笔带压感的笔触" width="88%">
</p>

> [!NOTE]
> 本页为中文简要版（译文）。包括常见问题在内的完整说明目前仅有英文版：[README](README.md)。
> 如有出入，请以英文版为准。应用界面暂时只有英文，因此下文中的按钮与标签页名称均保留英文原文。

在 Android 上使用 SAI v2？我也做了一个类似的项目：
**[SAI Pen Pressure for Android](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android)**。

> [!WARNING]
> **非官方项目，不作任何保证。** SAI Pen Pressure 与 SYSTEMAX（SAI 的开发商）无关联。这是一个人出于
> 对 SAI 的喜爱而制作的爱好者项目。Mac 机型、处理器和 macOS 版本众多，难免存在问题。使用风险需由您
> 自行承担。如 SYSTEMAX 提出要求，我会第一时间下架本项目。

## 所需条件

- **Apple Silicon 或 Intel 处理器的 Mac**，两者均可。
- **macOS 本身能够识别的数位板。** 本应用读取的是 macOS 向所有应用提供的标准数位板事件，因此不局限于
  某一款数位板。
- **PaintTool SAI Ver.2**（可免费下载）；如需保存文件，还需要 SYSTEMAX 的授权（详见下文）。

Wine 会在设置过程中自动安装。在 Apple Silicon 的 Mac 上，如果尚未安装 Rosetta，也会一并安装，因为
Wine 需要通过它运行。

## 快速上手

1. **[下载最新版本](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)**，
   并将应用拖入“应用程序”文件夹。
2. 首次打开时，请**右键点按应用 → Open**（由于应用未经 Apple 公证，macOS 只会询问这一次）。
3. 按照设置窗口的提示操作。它会安装 Wine、找到 SAI 所在的文件夹，并检查所需的唯一一项权限。

**一分钟检测：** **Pen** 标签页中的 **Test pen** 会显示应用发送的笔压，以及 SAI 一侧实际接收到的
笔压。如果一切正常，两条进度条都会随之变化。

→ **[完整安装指南](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/install)**（英文），
包括通过命令行手动安装的方法。

## SAI 与授权

**SAI Ver.2（免费下载）**

1. 打开官方页面：**[systemax.jp/en/sai/devdept.html](https://www.systemax.jp/en/sai/devdept.html)**
2. 下载 **SAI Ver.2 64bit** 的 ZIP 文件（文件名以 `64bit-en.zip` 结尾）。请勿选择 32bit 版本，也不是
   以 `.exe` 安装的 *SAI Ver.1*。
3. 解压到任意位置（例如“文稿”文件夹），然后在应用的设置窗口中选择该文件夹。

**授权（付费，仅保存文件时需要）**

没有授权时，SAI 可以绘画，笔压也能正常使用，但无法保存。SYSTEMAX 只出售一种授权，名为
*SAI Ver.1*，它同样可以解锁 Ver.2 的保存功能。

1. **购买授权：** [systemax.jp/en/sai/purchase/purchase.php](https://www.systemax.jp/en/sai/purchase/purchase.php)
2. **等待邮件**，标题为 *"[SYSTEMAX] Information about Your Software License"*。邮件中包含您的
   **授权号**和**证书下载密码**。
3. **在通过本应用启动的 SAI 中查看 System ID：** *Others → System ID*。证书与该 ID 绑定，而在 Wine
   中运行的 SAI 拥有独立的 ID，因此 Windows 电脑上的 ID 在此无法使用。
4. **下载证书。** 在 **[systemax.jp/en/license.html](https://www.systemax.jp/en/license.html)** 输入
   授权号、密码和 System ID，即可获得名为 `sai-….slc` 的文件。
5. **通过本应用安装证书：** *Setup → Show all steps → SAI license → Install…*，然后选择该文件。

如果找不到邮件，可以请 SYSTEMAX 重新发送：[systemax.jp/en/sai/reissue.php](https://www.systemax.jp/en/sai/reissue.php)。
本项目与 SYSTEMAX 无关联，无法出售、生成或解锁授权。

## 主要功能

- 在 SAI 中使用**真实笔压**：最高 8192 级，提供多种笔感预设，也可保存自己的配置。
- **操作习惯与 Mac 应用一致：** 支持 ⌘ 快捷键（⌘Z、⌘S 等）、触控板双指捏合缩放与双指滚动，在 Retina
  屏幕上显示清晰的 SAI。
- **鼠标和触控板照常可用**，无需断开任何设备。数位板通过 USB 或蓝牙连接均可，也支持多台显示器。
- **画布延时摄影**，在您绘画时同步生成：只录制画作本身，不含面板和光标，缩放时画面也不会跳动。视频保存在
  `~/Movies/SAI Timelapses`。
- **绘画统计：** 按日、按小时、按星期及全年日历查看用时和笔画数，并可导出 CSV。
- **中文、日文和韩文文字正常显示**，不再是方框，使用的是 Mac 自带的字体；SAI 的菜单也可切换为日文。
- **一个应用，无需终端：** Wine 自动安装，SAI 和本应用都可以直接原地更新。

## 不包含的内容

- **不包含 SAI 及其授权**，需要您自备。
- **不会修改 SAI。** 本项目不改动 `sai2.exe`：笔压通过 SAI 借助自身 WinTab 支持加载的 `wintab32.dll`，
  以及一个在 macOS 中运行的辅助程序来传递。
- **仅支持笔压。** 倾斜、旋转和笔尾橡皮擦不会传递。
- **数位笔无法点按 SAI 顶部的菜单栏**（File、Edit 等）：请使用触控板或鼠标操作菜单。

## 遇到问题

1. 请先查阅 [FAQ](README.md#faq) 和 **[Troubleshooting](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/troubleshooting)**
   （英文）。
2. 如果是笔压问题，请在 **Pen** 标签页中点按 **Test pen**：它会显示应用发送的内容和 Wine 实际接收到的
   内容。如果上方的进度条在动而下方的不动，应用会提示您该点按哪个按钮。
3. 仍未解决？欢迎在
   **[Reddit 帖子](https://www.reddit.com/r/PaintToolSAI/comments/1usoz18/i_built_a_tool_that_makes_pen_pressure_work_for/)**
   下留言（GitHub issues 暂时关闭），并粘贴 Setup 标签页中 **Copy problem report** 生成的内容。

**烦请使用英文反馈。** 使用机器翻译（DeepL、Google 翻译、ChatGPT 等）完全没有问题，也欢迎在下方附上
您的原文。

## 许可

GPL-3.0，并附有关于署名的附加条款：详见 [LICENSE](LICENSE)、[NOTICE](NOTICE) 与
[License & attribution](README.md#license--attribution)。PaintTool SAI 是 SYSTEMAX 的商业软件，不包含在
本项目中。
