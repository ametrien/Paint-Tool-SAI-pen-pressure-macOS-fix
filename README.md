# Pen for macOS: an app built on Wine to run PaintTool SAI 2 on Mac, with pen pressure and timelapse (no SAI files included)

**English** · [Русский](README.ru.md) · [中文](README.zh-CN.md) · [日本語](README.ja.md)

[![build](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/actions/workflows/build.yml/badge.svg)](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/actions/workflows/build.yml)
[![release](https://img.shields.io/github/v/release/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix?include_prereleases&sort=semver)](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)
[![downloads](https://img.shields.io/github/downloads/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/total)](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases)
[![license](https://img.shields.io/github/license/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-FF5E5B?logo=kofi&logoColor=white)](https://ko-fi.com/ametrien)

> [!NOTE]
> <details>
> <summary><b>SYSTEMAX様へ、心からの敬意と感謝を込めて。</b></summary>
>
> 本プロジェクトは、約15年にわたりPaintTool SAIを愛用させていただいている一ファンが、SAIへの深い愛情から個人的に制作いたしました、非公式のファンプロジェクトでございます。SAIをmacOSやAndroidでも使わせていただけたら、というのが長年の夢であり、本プロジェクトはその夢を形にしようとした、ささやかな試みにすぎません。
>
> 本プロジェクトは、Windows版のPaintTool SAIをmacOSやAndroid上で動かすための、ささやかな移植版でございます。PaintTool SAI本体やそのファイル、ライセンスは一切含まれておりません。ご利用の皆様には、SAIをSYSTEMAX様の公式サイトから入手し、正規のライセンスをご購入いただくようお願いしております。
>
> このような素晴らしいソフトウェアを生み出し、長年にわたり大切に開発を続けてくださっているSYSTEMAX様に、心より御礼申し上げます。
>
> 万が一、本プロジェクトがご迷惑となる場合や、SYSTEMAX様より公開停止のご要望をいただいた場合には、直ちに公開を取り下げさせていただきます。何卒よろしくお願い申し上げます。
>
> </details>

> [!IMPORTANT]
> **Pen (formerly SAI Pen) is a humble, unofficial port of PaintTool SAI to macOS. It does not include
> PaintTool SAI or a SAI licence**, and it cannot unlock SAI without one: you bring your own copy
> of SAI and the licence you bought from SYSTEMAX. Download SAI only from [SYSTEMAX's official site](https://www.systemax.jp/en/sai/devdept.html), and if you don't
> have a licence yet, please support SYSTEMAX and [buy one](https://www.systemax.jp/en/sai/purchase/purchase.php).

Run **PaintTool SAI Ver.2** on a Mac with **real pen pressure**, and record a **timelapse of your
canvas** while you draw. In Finder, your **`.sai2` drawings show their pictures**. Free and open source.

On an Android? The same, also by me:
**[Pen for Android](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android)**.

<p align="center">
  <img src="docs/assets/screenshots/sai-on-mac.png" alt="PaintTool SAI Ver.2 running on a MacBook next to Pen, with a pressure-sensitive pen stroke on the canvas" width="88%">
</p>

> [!NOTE]
> **A fan project, with respect to SYSTEMAX.** If SYSTEMAX ever asks, I'll gladly take it down.
>
> <details>
> <summary>More</summary>
>
> Pen is a **fan project**, made out of love for PaintTool SAI. I've been using SAI for
> around 15 years, and having it on macOS and Android was a dream of mine, so this project is my
> humble attempt at it. All my thanks go to SYSTEMAX for creating SAI. **If SYSTEMAX ever asks,
> I'll gladly take this project down.**
>
> </details>

> [!WARNING]
> **Not official, no guarantees:** use it at your own risk.
>
> <details>
> <summary>Please read</summary>
>
> - **Not official.** Pen is **not affiliated with SYSTEMAX** (the makers of SAI).
>   I made it for fun because I love SAI.
> - **Not guaranteed to work** on your Mac. It's maintained by one person, and with so many Macs, processors
>   (Apple Silicon and Intel) and macOS versions a lot can go wrong. **There are bugs, and there will be more.**
> - **Most features should work for most people**, but not everything works everywhere.
> - **Use it at your own risk.** Pen is provided as is, and I'm not responsible for
>   any purchases (such as a SAI licence), lost work or other problems that come from using it.
>
> </details>

> 🌱 **A hobby project by one person (me!)**, for both the macOS and
> [Android](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android) versions. I'm on a
> break: maybe something small now and then, but mostly not until I'm back. Questions and
> problems: [Something not working?](#something-not-working)

## Contents

[What you need](#what-you-need) ·
[Get started](#get-started) ·
[SAI and a licence](#get-sai-and-a-licence) ·
[FAQ](#faq) ·
[What you get](#what-you-get) ·
[Timelapse](#canvas-timelapse) ·
[What it does not do](#what-it-does-not-do) ·
[The app's tabs](#what-it-looks-like) ·
[Sharp text and languages](#sharp-text-and-languages) ·
[Brushes](#your-brushes-textures-and-presets) ·
[Something not working?](#something-not-working) ·
[How it works](#how-it-works-in-short) ·
[Using this code?](#using-this-code-how-to-credit-it) ·
[Licence](#license--attribution)

## What you need

- **A Mac with Apple Silicon or an Intel Mac.** Both work.
- **A pen tablet that macOS itself recognises.** The app reads the standard tablet events macOS
  gives every app, so nothing in it is tied to one tablet.
- **PaintTool SAI Ver.2**, free to download, and a licence from SYSTEMAX if you want to save
  ([where to get both](#get-sai-and-a-licence)).

Wine is installed for you during setup. On Apple Silicon, setup also installs Rosetta if it is not
there yet, because Wine runs through it.

## Get started

Pen is free.

▶ **[Video tutorial](https://www.youtube.com/watch?v=EZ8P5fz_gmY)** on YouTube, if you'd rather watch the setup.

1. **[Download the latest release](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)** and drag the app to Applications.
2. **Right-click it → Open** the first time (macOS asks once, because the app is not notarised).
3. Follow the setup window. It installs Wine, finds your SAI folder, and checks the one permission it needs.

**Why Input Monitoring?** Pen reads the tablet while SAI is the app in front, to pass the pressure on
to SAI. Reading input meant for another app is what Input Monitoring allows, which is why macOS
words it as "receive keystrokes from any application". Pen uses it only for the pen, pinch to zoom
and waking SAI (a click on it, or ⌃⌥⌘Space). Keys reach SAI without it, Keys tab included, and Pen
does not keep or send what you type.

**Check it in a minute:** the Pen tab's **Test pen** shows the pressure the app sends and the
pressure that arrives on SAI's side. Both bars move when it works.

→ **[Full install guide](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/install)**, including the manual command-line route

### Get SAI and a licence

**SAI Ver.2 (free download)**

1. Open the official page: **[systemax.jp/en/sai/devdept.html](https://www.systemax.jp/en/sai/devdept.html)**
2. Download a **SAI Ver.2 64bit** ZIP (its file name ends in `64bit-en.zip`). Not 32bit, and not
   *SAI Ver.1*, which is an `.exe` installer.
3. Unzip it anywhere, for example into Documents. In the app's setup window, choose that folder.

**The licence (paid, needed only to save)**

Without a licence SAI draws, and pen pressure works, but it cannot save. SYSTEMAX sells one
licence, named *SAI Ver.1*; it unlocks saving in Ver.2 too.

1. **Buy it:** [systemax.jp/en/sai/purchase/purchase.php](https://www.systemax.jp/en/sai/purchase/purchase.php)
2. **Wait for the email** titled *"[SYSTEMAX] Information about Your Software License"*. It has
   your **licence number** and a **certificate download password**.
3. **Find your System ID in SAI, started from this app:** *Others → System ID*. The certificate is
   made for that ID, and SAI under Wine has its own, so an ID from a Windows PC will not work.
4. **Download the certificate.** Enter the licence number, the password and the System ID on
   **[systemax.jp/en/license.html](https://www.systemax.jp/en/license.html)**, and you get a file
   named `sai-….slc`.
5. **Install it with the app:** *Setup → Show all steps → SAI license → Install…*, and pick that
   file. The app puts it in every folder SAI may read it from and keeps a copy for later.

<details>
<summary>More: which SAI build, a lost email</summary>

SAI Ver.2 is a *Technical Preview* that SYSTEMAX keeps updating, so the page usually has two:
the **stable** build, older and settled, and the newer **Major Renovated** build (its file says
*Alpha*). Either works with this app for pen pressure.

**The timelapse** has been tested on SAI Ver.2 (64bit) Alpha.2026.07.27 and Alpha.2026.10.19
(from v0.3.17). With another build it looks for the canvas by itself, and the Recording tab says
whether it found it. If you are on v0.3.16 or older, recording works with 07.27 only.

**Lost the email?** SYSTEMAX can send it again:
[systemax.jp/en/sai/reissue.php](https://www.systemax.jp/en/sai/reissue.php)

This project is not affiliated with SYSTEMAX and cannot sell, make or unlock a licence.

</details>

### Reported working

M5 MacBook Air, M3 Pro and M1 Pro MacBook Pro, and an Intel MacBook Air (2019), with a
**Wacom Intuos S** over USB and Bluetooth.

<details>
<summary>The details: macOS versions, displays, Wine and SAI</summary>

- Macs: **M5 MacBook Air** and **M3 Pro MacBook Pro** on **macOS Tahoe 26**, **M1 Pro MacBook Pro**,
  and an Intel **MacBook Air 13" (2019, Core i5, 8 GB)** on **macOS Sonoma 14.5** (app 0.3.18)
- Tablets: **Wacom Intuos S**, over USB and Bluetooth (CTL-4100 and CTL-4100WL)
- Displays: one screen, two screens mirrored, two screens extended, a screen connected while SAI is
  open, and an external LG UltraFine
- Wine: **Wine Staging 11.16 (Gcenx) with the Retina patch**, the build Setup installs
- SAI: **PaintTool SAI Ver.2 (64-bit)**

</details>

If you try another Mac or tablet, a short report in the [Reddit thread](https://www.reddit.com/r/PaintToolSAI/comments/1usoz18/i_built_a_tool_that_makes_pen_pressure_work_for/)
helps the next person, whether it worked or not (see [CONTRIBUTING](CONTRIBUTING.md)).

## FAQ

Tap a question to open it.

### Setup and licence

<details>
<summary><b>macOS says the app can't be opened</b></summary>

The app is not notarised (that needs a paid Apple Developer membership), so the first time
**right-click it → Open** and confirm. macOS asks only once per version.

</details>

<details>
<summary><b>The pen draws, but without pressure</b></summary>

On the **Pen** tab press **Test pen** and press the pen on the tablet:

- **Neither bar moves:** macOS isn't passing the pen on. Turn on **Input Monitoring** for Pen in
  System Settings and reopen the app. After each update it has to be granted again.
- **The top bar moves, the bottom stays flat:** Wine isn't loading the bridge. Press **Repair** in
  the *Pressure bridge* row on the Setup tab.
- **Both bars move:** in SAI turn on **Use WinTab API**, quit SAI fully and reopen it, and keep the
  brush's *Min Size* below 100%.

More in [Something not working?](#something-not-working)

</details>

<details>
<summary><b>SAI says my licence certificate is wrong. Do I need a new licence?</b></summary>

No, only a new certificate. It is made for one System ID, and SAI under Wine has its own, so a
certificate from your Windows PC does not work here. Make one for the Mac's System ID with the
licence you already have: [Get SAI and a licence](#get-sai-and-a-licence). Lost the email?
[SYSTEMAX can send it again](https://www.systemax.jp/en/sai/reissue.php).

</details>

<details>
<summary><b>Which SAI should I download?</b></summary>

**SAI Ver.2, 64bit** (the file ends in `64bit-en.zip`). The stable and the newer *Alpha* builds
both work for pen pressure. For the timelapse, Alpha.2026.07.27 and Alpha.2026.10.19 are tested.

</details>

### Drawing

<details>
<summary><b>SAI stops reacting after I switch apps</b></summary>

That's Wine's macOS driver. The app wakes SAI when you come back (**Wake SAI by itself** on the
Setup tab). If it still sticks, press **⌃⌥⌘Space** or use the pen icon in the menu bar → *Wake SAI*.

</details>

<details>
<summary><b>The pen can't click SAI's menus (File, Edit, …)</b></summary>

SAI drops the click once it knows a pen is present. Use the trackpad or mouse for the top menu row.

</details>

<details>
<summary><b>Fast curves come out boxy</b></summary>

Over Bluetooth the tablet sends about 130 samples a second, over USB about 200. Use the cable for
quick strokes ([why](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/troubleshooting#fast-curves-come-out-boxy)).

</details>

<details>
<summary><b>I plugged in a screen and the pen has no pressure there</b></summary>

A screen connected while SAI is open may need SAI restarted. Until then the pen works there as a
mouse, and the menu-bar icon says so.

</details>

<details>
<summary><b>SAI looks blurry, or Chinese, Japanese and Korean text shows as boxes</b></summary>

Both are on the **Advanced** tab: [Sharp text on Retina screens](#sharp-text-on-retina-screens-without-lag)
and [Chinese, Japanese and Korean text](#chinese-japanese-and-korean-text).

</details>

<details>
<summary><b>Do ⌘Z, ⌘S and the other shortcuts work?</b></summary>

Yes: ⌘ is Ctrl and ⌥ is Alt (hold it for the eyedropper). Each key can be changed on the
**Keys** tab, for example to keep one ⌥ for typing @ or €.

</details>

<details>
<summary><b>Where are my timelapse videos?</b></summary>

In the app's **Videos** tab, and in Finder in `~/Movies/SAI Timelapses`, one folder per drawing.
A video is made when you close SAI, or with **Make video now…** on the Recording tab.

</details>

### Tablets and other systems

<details>
<summary><b>Does it work with Huion, XP-Pen or other tablets?</b></summary>

Any tablet macOS itself recognises should work, because the app reads standard tablet events. Only
a Wacom Intuos has been tested so far, so please tell me on
[Reddit](https://www.reddit.com/r/PaintToolSAI/comments/1usoz18/i_built_a_tool_that_makes_pen_pressure_work_for/)
how it went. **Pressure only:** tilt, rotation and the eraser end are not passed on.

</details>

<details>
<summary><b>Why not just run a virtual machine?</b></summary>

A VM works, and when this project started it was the only way to get SAI pen pressure on a Mac.
It is also heavy for what you get:

| | Virtual machine | This project |
|---|---|---|
| **Cost** | a Windows licence, plus the VM app if it is a paid one | **free, and open source** |
| Disk | tens of gigabytes | ~300 MB for Wine, plus SAI itself |
| Memory | a whole second OS running alongside macOS | a translation layer, only while SAI is open |
| Your tablet | forwarded over virtual USB into the guest | stays on macOS, using the driver you already have |
| Pen pressure | depends on USB passthrough and the guest's driver | read natively on macOS and handed to SAI |
| Starting SAI | boot the VM, wait, then launch SAI | double-click |
| Timelapse | screen-record the window, panels and cursor and all | **built in** — records the canvas itself |

<p align="center">
  <img src="docs/assets/vm-vs-bridge.svg" alt="Where pen pressure travels. In a virtual machine: tablet, then macOS, then virtual USB forwarded by the VM app, then a Windows driver inside the guest, then SAI in Windows; the virtual USB and the guest driver are where pressure gets lost or arrives late. With Pen: tablet, then the tablet driver on macOS as usual, then Pen, which adds your pen feel, then over UDP to our wintab32.dll inside SAI, then SAI in Wine, which asks for pen packets the Windows way." width="100%">
</p>

The tablet row is the one that decides it: in a VM your pen has to survive being forwarded through
virtual USB and picked up again by a Windows driver inside the guest, which is exactly where
pressure gets lost or arrives late. SAI itself needs a licence from SYSTEMAX to *save* either way;
what this saves you is the Windows licence and the machine around it.

→ **[The longer version](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/#why-not-just-run-a-virtual-machine)**, including the honest
trade-off: a VM runs real Windows, so when something misbehaves there it is SAI's fault rather than
the translation layer's.

</details>

<details>
<summary><b>Will it keep working on new macOS versions?</b></summary>

The app itself is native. Wine is an Intel build that runs under Rosetta on Apple Silicon, and
Apple ends Rosetta for apps with **macOS 28** (expected autumn 2027). Wine has to move to an Apple
Silicon build that runs SAI's x86 code through the FEX emulator; those exist in preview. The plan
is in [KNOWN_ISSUES](KNOWN_ISSUES.md#4-wine-runs-under-rosetta-and-rosetta-ends-with-macos-28).

</details>

<details>
<summary><b>Windows, Linux, Android, iPad?</b></summary>

- **Android:** yes, [Pen for Android](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android).
- **Windows and Linux:** SAI already has pen pressure there. For a timelapse, use
  [art-timelapse](https://github.com/cromachina/art-timelapse).
- **iPad:** sadly no. iPad apps may not make code while they run (JIT), and a Windows program
  needs that to run fast enough for painting.

</details>

<details>
<summary><b>Does the app send anything anywhere?</b></summary>

No accounts, analytics or telemetry. The app's only network use is GitHub: checking for new
versions of itself and of Wine, and downloading them. *Copy problem report* goes to your
clipboard, with your user name hidden by default.

</details>

## What you get

- **Real pen pressure** in SAI, with adjustable levels (up to 8192), pen feel presets and your own profiles
- **It behaves like a Mac app:** ⌘ shortcuts, pinch to zoom and two-finger scroll on the trackpad,
  sharp SAI on Retina screens, Chinese, Japanese and Korean text
- **A canvas timelapse**, made while you draw
- **Your drawings in Finder:** a `.sai2` file shows its picture as its icon, and the space bar shows it bigger, without opening SAI
- **Drawing statistics:** time and strokes by day, hour, weekday and a calendar of the year
- **One app, no terminal:** Wine is installed for you, and SAI and the app update in place
- **Pen in English or 日本語:** it follows your Mac's language, or choose in **Advanced › General › Pen's language**

<details>
<summary><b>The full list</b></summary>

**Drawing**

- **Real pen pressure** in SAI, with adjustable levels (up to 8192), pen feel presets and your own profiles
- **Mouse and trackpad still paint normally** — no need to unplug anything
- Works over **Bluetooth as well as USB** (USB samples faster, which shows on quick strokes)
- Works across **multiple monitors**

**It behaves like a Mac app, not Windows in a box**

- **⌘Z / ⌘Y / ⌘S** and the rest, rather than Ctrl — remapped inside Wine, so SAI simply sees the right keys
- **⌥ is Alt** (hold it for the eyedropper). Each key can be changed on the **Keys** tab, for example to keep one ⌥ for typing @ or €
- **Pinch to zoom** and **two-finger scroll to pan** on the trackpad
- **⌃⌥⌘Space** brings back a SAI window that has gone missing, and it can do that automatically when you switch back to SAI
- **Sharp, full-resolution SAI on Retina screens**, without the drawing lag, with a Wine that has the fix (Setup installs one)
- **Chinese, Japanese and Korean text instead of boxes**, with the fonts already on your Mac, and **SAI's menus in Japanese** if you like
- **Pen itself in English or 日本語:** Japanese when your Mac's language list has it before English, English otherwise; **Advanced › General › Pen's language** picks one, and it applies after Pen restarts

**[Canvas timelapse](#canvas-timelapse)** *(v0.2.0+)*

- **A frame each time the pen rests**, or after every stroke if you turn that on — hours of drawing become a couple of minutes
- Records the **canvas, not the screen**: no panels, no cursor, and no camera lurching when you zoom or pan
- Layer opacity and blend modes come through; **several open canvases become one video each**
- Pick a target length; it encodes as you draw, so it costs megabytes rather than gigabytes

**Drawing statistics**

- **Time and strokes** by week, month, year or all time, your average day and your streak
- **By day, by hour, by weekday, and a calendar** of the whole year
- Counted from the pen itself, so it works with recording off, and stays on your Mac
- **Export CSV…** with every day and every hour, for your own charts

**Your drawings in Finder** *(v0.4.1+)*

- A `.sai2` file shows **its picture as its icon**, in every Finder view
- Select one and press the **space bar** to see it bigger, without opening SAI
- Nothing to install: it comes with Pen and works once Pen has been opened. No pictures? **Setup › Finder previews › Repair**
- The picture is the small one SAI saves in each file, so a big preview looks soft

**Setup and upkeep**

- **One app, no terminal.** Wine is installed for you, with progress
- Licence handling, including the two-folders trap that silently stops SAI saving
- **Update SAI in place** when a new build lands, keeping your licence, brushes and preferences
- **Updates itself** when you let it, from the GitHub releases, and never while SAI is open
- Reset, reinstall or uninstall from the same window; logs and a health check when something is odd
- **Copy problem report** collects what an issue needs in one paste, with your user name hidden

</details>

## Canvas timelapse

<p align="center">
  <img src="docs/assets/demo/timelapse-example.gif" alt="A short canvas timelapse: handwriting appearing stroke by stroke on a white canvas" width="600">
  <br>
  <em>Fifteen strokes, recorded and played back — the canvas alone, with nothing else in frame.</em>
  <br>
  <a href="docs/assets/demo/timelapse-example.mp4">Watch the original video</a>
</p>

Recording is on by default. Draw; when you close SAI, the video is made and filed under the
drawing's name in the **Videos** tab, in `~/Movies/SAI Timelapses`. Come back to the same drawing
another day and it is added to the same video. **Make video now…** in the Recording tab makes one
mid-session.

It records the artwork alone: no panels, no cursor, and no camera movement when you zoom, pan or
rotate. Layer opacity and blend modes come through, and several open canvases each get their own
video. On Windows or Linux use [art-timelapse](https://github.com/cromachina/art-timelapse), which
is where this idea came from (see [credit](#credit)).

<details>
<summary>More: which SAI builds, and how it records</summary>

**Tested on SAI Ver.2 Alpha.2026.07.27 and Alpha.2026.10.19** (v0.3.17 and later). Recording
reads SAI's canvas out of memory rather than capturing the screen, and the place it reads moves
from one SAI build to the next. With a build it does not know, it looks for the canvas by itself,
and the Recording tab says whether that worked. If it did not, nothing is recorded.

→ **[More about recording](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/#canvas-timelapse)** — video length, what happens to undo, and
how much disk it uses

</details>

## What it does not do

- **SAI and its licence are not included.** Bring your own. This project cannot supply, generate
  or activate a licence, and never will.
- **It doesn't change SAI.** Nothing patches `sai2.exe`. The bridge is a `wintab32.dll` that SAI
  loads through its own WinTab support, plus a helper that runs on macOS.
- **Pressure only.** Tilt, rotation and the eraser end are not forwarded.
- **macOS only**, and not notarised (hence the one-time right-click → Open, and Input Monitoring
  again after each update).

<details>
<summary><b>Limits that belong to SAI or Wine</b></summary>

- **SAI can freeze on input after switching apps** (Wine's macOS driver). The app wakes it when
  you come back; if it still sticks, press **⌃⌥⌘Space** or use the pen icon in the menu bar →
  *Wake SAI*.
- **The pen cannot click SAI's top menu row** (File, Edit, …): SAI drops the click once it knows a
  pen is present. Use the trackpad or mouse for the menu.
- **Some small panel icons stay tiny at 200% scaling.** They are fixed-size bitmaps inside SAI;
  only SYSTEMAX can change them.
- **One tablet tested** (Wacom Intuos CTL-4100), **Bluetooth is slower than USB**, and **a screen
  connected while SAI is open** may need SAI restarted: see the [FAQ](#faq).
- **Wine runs under Rosetta**, which Apple ends with macOS 28: see the [FAQ](#faq).

**[KNOWN_ISSUES.md](KNOWN_ISSUES.md)** has the full explanation of each, what was tried, and
what did not work.

</details>

## What it looks like

Seven tabs, one window. Tap a tab's name below for what it does.

<p align="center">
  <a href="docs/assets/screenshots/all-tabs.png"><img src="docs/assets/screenshots/all-tabs.png" alt="All seven tabs, each made of cards. Top row: Setup, with Launch SAI with Pressure, Wake SAI and Wake SAI by itself; Pen, with pressure levels, the pen feel preset, the Fine tuning sliders with their plot, and Test pen; Keys, with what each Option and Command key sends and the Try a key box; Recording, with the timelapse switches, video quality, what has been recorded and the save folder. Bottom row: Videos, a drawing as a still with the bar for the selection; Statistics, in the Calendar view, with the year's total, days drawn, average day and streak, and every day of 2026 as a coloured square; Advanced, with General, Display, Wine and Other cards." width="100%"></a>
</p>

<details>
<summary><b>Setup</b>: start SAI, install, update, problem report</summary>

<p align="center"><a href="docs/assets/screenshots/setup.png"><img src="docs/assets/screenshots/setup.png" alt="The Setup tab: All set, Launch SAI with Pressure, then a While SAI is open card with Wake SAI and Wake SAI by itself, then Show all steps, Copy problem report, More, and the version, up to date." width="70%"></a></p>

- **Launch SAI with Pressure** starts SAI with the bridge in place. **Wake SAI** and
  **Wake SAI by itself** bring SAI back when it stops reacting after you switch apps.
- **Show all steps** lists what SAI needs: Wine, your SAI folder, SAI installed into Wine, the
  pressure bridge, your licence (optional) and the Input Monitoring permission. Each has its own
  fix button, and **Set up everything automatically** does them in order.
- **More** has *Update SAI…* (a newer SAI build, keeping your licence, brushes and preferences),
  *Reset everything & reinstall…* and *Uninstall…*.
- **Copy problem report** puts everything an issue needs on your clipboard.

It does not download SAI or a licence for you: you point it at a SAI folder you already have.

</details>

<details>
<summary><b>Pen</b>: pressure levels, pen feel, Test pen</summary>

<p align="center">
  <a href="docs/assets/screenshots/pen.png"><img src="docs/assets/screenshots/pen.png" alt="The Pen tab in three cards: Pressure, with pressure levels and the pen feel preset; Fine tuning, with Curve, Light touch and Full width at beside a plot of the result; and Test, with the Test pen button." width="49%"></a>
  <a href="docs/assets/screenshots/pen-test.png"><img src="docs/assets/screenshots/pen-test.png" alt="The Pen tab during Test pen: a sending bar at 1549 of 4095 and a receiving bar showing packets and the peak that reached SAI." width="49%"></a><br>
  <sub>Left: the Pen tab. Right: the same tab with Test pen running.</sub>
</p>

How the pen feels in SAI. Pen feel changes apply instantly, without restarting SAI.

- **Pressure levels:** *Auto* uses what your tablet reports; 1024 to 8192 can be set by hand.
  SAI reads this when it starts, so quit and reopen SAI after changing it.
- **Pen feel:** presets named by what you are doing (*Normal*, *Light hand*, *Inking*, *Painting*,
  *Heavy hand*), and up to three profiles of your own, saved, renamed and deleted from the same menu.
- **Fine tuning:** **Curve**, **Light touch** and **Full width at** adjust a preset. The small
  plot shows the result.
- **Test pen** shows two bars: what the app sends, and what actually arrives on SAI's side of the
  bridge. If the first moves and the second stays flat, the app tells you what to press.

It does not change SAI's own brush settings. Pen feel works on top of them, so a brush's
*Min Size* still applies.

</details>

<details>
<summary><b>Keys</b>: what ⌘ and ⌥ send to SAI</summary>

<p align="center"><a href="docs/assets/screenshots/keys.png"><img src="docs/assets/screenshots/keys.png" alt="The Keys tab: what the left and right Option and Command keys send to SAI, Restore defaults, and the Try a key box." width="70%"></a></p>

What each ⌘ and ⌥ key sends to SAI: *Ctrl*, *Alt*, or *Option (types special characters)*, set
separately for the left and right keys. By default ⌘ is Ctrl (⌘Z, ⌘S…) and ⌥ is Alt (the
eyedropper). **Try a key** shows what a key press turns into, without sending anything to SAI.

SAI reads these when it starts, so a change applies the next time SAI opens.

</details>

<details>
<summary><b>Recording</b>: the timelapse settings</summary>

<p align="center"><a href="docs/assets/screenshots/recording.png"><img src="docs/assets/screenshots/recording.png" alt="The Recording tab: Record a timelapse while I draw, Every stroke separately, Video quality set to Standard (1024 px), a Now card saying nothing is recorded yet, and the folder videos are saved to." width="70%"></a></p>

Tick **Record a timelapse while I draw**, choose where videos are saved, and draw. The video is
made when SAI closes. **Every stroke separately** gives more detail, at the cost of drawing
feeling slower. **Video quality** is Standard (1024 px) or High (2048 px): High keeps fine lines
sharper, and the videos are larger.

The **Now** card shows what has been recorded, names your SAI build and says whether recording
works with it. It records the canvas, not the screen: no panels, no cursor, no zooming, and no
sound. Changes apply the next time SAI starts.

</details>

<details>
<summary><b>Videos</b>: one video per drawing</summary>

<p align="center"><a href="docs/assets/screenshots/videos.png"><img src="docs/assets/screenshots/videos.png" alt="The Videos tab: a drawing shown as a still, with its sessions, frames, size and date, and the bar under the grid with Play, Export, Show in Finder and Delete." width="70%"></a></p>

One video per drawing, even when you work on it over several evenings, shown as a grid of stills.
Hover over a still to play it, double-click to open it.

- **Select** the way Finder does: click one, ⌘-click to add or remove one, Shift-click for a
  range, ⌘A for all.
- The bar under the grid acts on the selection: **Play**, **Export…** (a copy at 30 seconds, 1 or
  2 minutes, or full length), **Show in Finder** and **Delete…**.
- **Delete** asks once, says exactly what goes, and moves it to the Trash, so a wrong click can be
  undone. Several videos can go at once.
- **Right-click** a video to rename the drawing, list its sessions (to take out one that was filed
  with the wrong drawing) or rebuild the video.

It does not edit videos beyond choosing their length.

</details>

<details>
<summary><b>Statistics</b>: how much you draw</summary>

<p align="center"><a href="docs/assets/screenshots/statistics.png"><img src="docs/assets/screenshots/statistics.png" alt="The Statistics tab for the last month, Days view: 55 h and 200,095 strokes in total, 25 of 30 days drawn, an average day of 2 h 12 min and a streak of 4 days, best 9. Below, a bar for each day's drawing time with a line at the average day, then all-time totals, the best day and Export CSV." width="70%"></a></p>

How much you draw, counted while SAI is the app in front, whether or not you record.

- Look at the last **Week**, **Month** or **Year**, or **All time**. For each you get the total
  time and strokes, how many of the days you drew, your **average day**, and your **streak** of
  days in a row with the best one.
- Four views:
  - **Days**: a bar for each day, with a line at your average day.
  - **Hours**: which hours of the day you draw in, and when you draw most.
  - **Weekdays**: your average Monday, Tuesday and so on, days off included.
  - **Calendar**: every day of the year, coloured by how long you drew. Point at a day to see
    its time, strokes, sessions, and when you started and stopped.
- All-time totals and your best day, always at the bottom.

<p align="center">
  <a href="docs/assets/screenshots/statistics-hours.png"><img src="docs/assets/screenshots/statistics-hours.png" alt="The Hours view: drawing time by hour of the day over the last 30 days, mostly in the evening and at night, around 22:00." width="32%"></a>
  <a href="docs/assets/screenshots/statistics-weekdays.png"><img src="docs/assets/screenshots/statistics-weekdays.png" alt="The Weekdays view: the average drawing time for each day of the week, highest on Saturday with 4 h 11." width="32%"></a>
  <a href="docs/assets/screenshots/statistics-calendar.png"><img src="docs/assets/screenshots/statistics-calendar.png" alt="The Calendar view: every day of 2026 as a square, coloured from none to 2 h or more, with hours per month and 572 h this year, and the day pointed at shown below: Saturday, 12 December, 2 h 42 min, 11,617 strokes, 3 sessions, 15:54 to 19:21." width="32%"></a>
</p>

- **Export CSV…** saves every day as a row for a spreadsheet: strokes, drawing and pen time,
  average stroke, strokes per minute, sessions, the longest session, first and last stroke, and
  minutes in each hour.
- The menu bar shows today's total once you have drawn.

Drawing time is the time the pen is down plus short pauses between strokes. A pause over a minute
is a break and is not counted, and nor is time with SAI open but not drawing. It counts strokes and
time, not what you drew or in which canvas.

</details>

<details>
<summary><b>Advanced</b>: updates, Retina, language, Wine, developer mode</summary>

<p align="center"><a href="docs/assets/screenshots/advanced.png"><img src="docs/assets/screenshots/advanced.png" alt="The Advanced tab in four cards: General, with Install updates automatically, Brushes and textures, and Developer mode; Display, with Sharp text on Retina screens and the Language menu with the font in use; Wine, naming Wine 11.23 with the fix built in; and Other, with a Ko-fi button." width="70%"></a></p>

- **Install updates automatically**, never while SAI is open.
- **Display › Sharp text on Retina screens:** SAI at your screen's full resolution
  ([details](#sharp-text-on-retina-screens-without-lag)).
- **Display › Language:** SAI's menus in English or 日本語, and the font for Chinese, Japanese and
  Korean text, so it shows instead of boxes ([details](#chinese-japanese-and-korean-text)).
- **Wine:** the Wine in use, whether it has the fix for the Retina drawing lag, and buttons to add
  the patch or update Wine.
- **Developer mode** adds the logs, a health check, a diagnostics dump and shortcuts to SAI's
  folders inside Wine.

</details>

## Sharp text and languages

### Sharp text on Retina screens, without lag

1. **Check that your Wine has the fix** in **Advanced › Wine**. A new install gets one. If yours is older,
   press **Update Wine for sharper, faster drawing** (quit SAI first), or **Add patch** if you have Wine Staging 11.16.
   Wine **11.22 or newer** has the fix built in; a new install gets Wine Staging 11.23.
   Which Wine the app installs, and why: [WINE-VERSIONS.md](WINE-VERSIONS.md).
2. **Advanced › Display › Sharp text on Retina screens.** With the fix in place it is on by default.
3. **In SAI, set Window › Scaling of User Interface to 200%**, then quit and reopen SAI so its panels land
   where they should. If you turn sharp text off again, set it back to 100% and restart SAI once more.

Some small panel icons stay small at 200%. That is SAI's own icon art.
Why the fix is needed: [RETINA-LAG-FINDINGS.md](RETINA-LAG-FINDINGS.md).

### Chinese, Japanese and Korean text

SAI asks for Windows fonts that a Mac does not have, so without help these characters show as boxes.
**Advanced › Display › Language** fixes that with the fonts that come with your Mac:

- **English** or **日本語** for SAI's menus. SAI's menus only come in these two languages.
- **Chinese, Japanese and Korean text**, such as layer names, file names and dialogs, shows with either:
  the app uses Hiragino Sans, PingFang and Apple SD Gothic Neo, in the order of your Mac's languages.
- **Your own fonts** installed with Font Book are in the list too (below).

A change takes effect the next time SAI starts. SAI's Text tool is not affected: it uses its own
font engine, which does not support these fonts yet.

<details>
<summary>Screenshot: SAI in Japanese</summary>

<p align="center"><a href="docs/assets/screenshots/sai-japanese.png"><img src="docs/assets/screenshots/sai-japanese.png" alt="SAI with its menus and panels in Japanese, every character readable." width="80%"></a></p>

</details>

#### Your own fonts

<details>
<summary>Use a font you installed with Font Book</summary>

Fonts you installed with Font Book show up under **Your fonts** in the same menu. SAI's menus and
panels then use that font for Chinese, Japanese and Korean, and the path is shown with *Copy path*.
*Add a font…* takes one you downloaded: it opens in Font Book to install. Use fonts whose licence
lets you use them. The app never copies, bundles or downloads a font; it only points Wine at the
fonts on your Mac.

<p align="center"><a href="docs/assets/screenshots/font-menu.png"><img src="docs/assets/screenshots/font-menu.png" alt="The Language menu in Advanced: English, 日本語, then Your fonts with installed Japanese fonts, Add a font and Off." width="55%"></a></p>

<p align="center">
  <a href="docs/assets/screenshots/sai-font-mitsu.png"><img src="docs/assets/screenshots/sai-font-mitsu.png" alt="SAI's Japanese menus drawn in the handwritten MitsuFont." width="49%"></a>
  <a href="docs/assets/screenshots/sai-font-shigoto.png"><img src="docs/assets/screenshots/sai-font-shigoto.png" alt="SAI's Japanese menus drawn in ShigotoMemogaki." width="49%"></a><br>
  <sub>MitsuFont (left) and ShigotoMemogaki (right)</sub>
</p>

</details>

## Your brushes, textures and presets

SAI keeps them where it does on Windows, in your Mac's **Documents** folder:
**Documents › SYSTEMAX Software Development › SAIv2 › settings**. It appears the first time SAI
starts. Updating SAI, Wine or this app does not touch it, and neither do *Reset everything &
reinstall…* and *Uninstall…*.

**From a PC: your whole settings folder**

1. **Start SAI once from the app**, then close it.
2. **On the PC**, in File Explorer open **Documents › SYSTEMAX Software Development › SAIv2**, and
   copy the `settings` folder to the Mac: a USB stick, a cloud drive, or zip it and send it to
   yourself.
3. **On the Mac**, with SAI closed, open the same folder: in Finder choose **Go › Go to Folder…**
   and paste `~/Documents/SYSTEMAX Software Development/SAIv2`. Rename the `settings` folder there
   to keep it (`settings-mac`, say), and put the PC's `settings` folder in its place. Check that
   `custool`, `brushtex` and the others are straight inside `settings`, not in a second `settings`
   folder inside it.
4. **Start SAI from the app.** Your tool tabs, presets and textures are there.

Replace the whole folder rather than copying files into it: SAI numbers its tools, so two sets
mixed together can mix up the tool panel. The first time, SAI may open at the PC's size or position.

**Brush and texture packs**

With SAI closed, copy the `.bmp` and `.ini` files from each folder of the pack into the folder of
the same name in `settings`, then start SAI:

| Pack folder | Copy its files into | Where they show up in SAI |
|---|---|---|
| `brushtex` | `settings/brushtex` | a brush's texture list, `[ No Texture ]` |
| `blotmap`, `bristle`, `brshape` | the folder of the same name in `settings/brushfom` | a brush's shape list, `[ Simple Circle ]` |
| `papertex` | `settings/papertex` | **Layer Effect › Paper**, in the layer settings |
| `scatter` | `settings/scatter` | the Scatter tool's shape list (*Stars* at first) |

Leave out `bak` folders, which are old copies, and any `.exe` that comes with a pack: SAI does not
need it.

<details>
<summary>More: what's in the folder, screenshots, and what was tested</summary>

In `settings` are your tools and brush presets (`custool`), brush textures (`brushtex`), paper
textures (`papertex`), scatter shapes (`scatter`), brush shapes (`blotmap`, `bristle` and
`brshape`, inside `brushfom`) and swatches (`swatch`).

<p align="center">
  <a href="docs/assets/screenshots/brushes-texture.png"><img src="docs/assets/screenshots/brushes-texture.png" alt="A brush's texture list in SAI on a Mac: No Texture, Layer Paper, Acrylic from a brush pack, SAI's own Canvas, a home-made test texture with diagonal stripes, and Paper." width="24%"></a>
  <a href="docs/assets/screenshots/brushes-shape.png"><img src="docs/assets/screenshots/brushes-shape.png" alt="A brush's shape list: Berber, Bencil and Hexagon from a brush pack among SAI's own Blots, Bristle, Flat Bristle and Flat Face." width="24%"></a>
  <a href="docs/assets/screenshots/brushes-paper.png"><img src="docs/assets/screenshots/brushes-paper.png" alt="Layer Effect, Paper: the paper texture list with Berber from a pack and the striped test texture next to SAI's own textures." width="24%"></a>
  <a href="docs/assets/screenshots/brushes-scatter.png"><img src="docs/assets/screenshots/brushes-scatter.png" alt="The Scatter tool's shape list: two shapes from a pack, one with an accented name, next to SAI's Stars." width="24%"></a><br>
  <sub>Textures and shapes from a brush pack in SAI on a Mac: brush texture, brush shape, paper and scatter.</sub>
</p>

A big pack does not slow SAI's start. With the whole Brush Collection from r/PaintToolSAI added
(2,195 files, 612 MB), SAI's window opened as quickly as without it, in under two seconds.

Tested with SAI Ver.2 Alpha.2026.10.19 and app 0.3.18: a whole settings folder (its tool tab
names and presets came through) and the Brush Collection from r/PaintToolSAI.

</details>

## Something not working?

1. Check the [FAQ](#faq) and **[Troubleshooting](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/troubleshooting)**,
   organised by how to tell which problem you have.
2. If pressure is the problem, the **Pen** tab's **Test pen** shows what the app sends and what
   arrives inside Wine. If the top bar moves and the bottom stays flat, the app tells you what to press.
3. Still stuck? **[Comment on the Reddit post](https://www.reddit.com/r/PaintToolSAI/comments/1usoz18/i_built_a_tool_that_makes_pen_pressure_work_for/)**
   (GitHub issues are closed for now, and I'm on a break, so replies may take a while) and paste
   **Copy problem report** from the Setup tab.

**Please write reports in English.** A machine translation (DeepL, Google Translate, ChatGPT) is
completely fine. You're welcome to paste your original text underneath.
请用英文反馈（机器翻译即可）· 報告は英語でお願いします（機械翻訳で大丈夫です）

<details>
<summary>Diagram: finding a pressure problem with Test pen, and what the report contains</summary>

<p align="center">
  <img src="docs/assets/test-pen.svg" alt="Finding a pressure problem with Test pen. Strokes come out all one width, or there is no pressure: on the Pen tab press Test pen, press the pen on the tablet and watch both bars. Neither bar moves: macOS isn't passing the pen on, so turn on Input Monitoring for Pen in System Settings and reopen the app. Top moves, bottom stays flat: Wine isn't loading the bridge, so press Repair in the Pressure bridge row on the Setup tab. Both bars move: the fault is inside SAI, so turn on Use WinTab API, quit SAI fully and reopen it, and keep the brush's Min Size below 100%. Still stuck: Copy problem report on the Setup tab and open an issue." width="100%">
</p>

**Copy problem report** collects everything needed to help: your Mac and chip, macOS and Wine
versions, your tablet and how it is connected, whether Wine is loading the pressure bridge or
ignoring it, what SAI last received, and the recent log. Paste it into your comment and there is
usually nothing else to gather.

</details>

The best support is simply using Pen and telling me what goes wrong. If you'd really like to do
more, you can [buy me a coffee on Ko-fi](https://ko-fi.com/ametrien). Contributions welcome,
especially testing on other tablets and Macs.

## How it works, in short

Wine already runs SAI on a Mac and moves the cursor, but its Mac driver throws pen **pressure**
away. This project adds it back with a two-part bridge:

- a **custom `wintab32.dll`** that speaks the WinTab tablet API to SAI, loaded by Wine in place of
  its own (no Wine rebuild), and
- a small **native macOS helper** that reads your tablet's real pressure and sends it to that DLL.

→ **[How it works](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/how-it-works)**, the full architecture

Pen was developed with AI assistance (Copilot, Claude) by a full-time software engineer, who
designed it, reviewed the code and tested every release on real MacBooks.

<details>
<summary><b>How it fits together</b>: the diagram, where things live, a session step by step</summary>

<p align="center">
  <img src="docs/assets/architecture.svg" alt="Architecture. On the left, your SAI folder and the tablet feed Pen.app in /Applications: its Setup window copies SAI and your licence into the Wine prefix, its pen engine sends every pen sample, pinch-to-zoom step and wake request over UDP to our wintab32.dll, and a few small files carry the rest. On the right, Wine Staging.app in /Applications runs sai2.exe from the prefix ~/SAI2-pressure, which holds drive_c/SAI2 with sai2.exe and your licence (next to sai2.exe and in settings/), windows/system32/wintab32.dll, the drive_c/wt_*.txt files (pressure scale, bridge status and fallbacks), the registry files, and the timelapse frames. Below, the app keeps its settings and a copy of your licence in ~/Library/Application Support/SAIPenPressure, and a separate encoder turns the frames into videos in ~/Movies/SAI Timelapses." width="100%">
</p>

**The pen.** The tablet moves the cursor in every app, but the pressure stops at macOS. The app
reads it through an event tap, applies your pen feel, and sends each sample over UDP
(`127.0.0.1:47800`) to our `wintab32.dll`. Wine loads that DLL into `sai2.exe` in place of its
own, so SAI asks it for pen packets the ordinary Windows way. If the port is busy, the DLL reads
the newest sample from `C:\wt_pressure.txt` instead.

**Where things live.**

| What | Where |
|---|---|
| The app | `/Applications/Pen.app` |
| Wine | `/Applications/Wine Staging.app` (installed by the app if missing) |
| SAI's own Windows drive (the Wine prefix) | `~/SAI2-pressure` |
| SAI itself | `~/SAI2-pressure/drive_c/SAI2/` |
| Your licence | the original `.slc` file from SYSTEMAX, copied to `~/SAI2-pressure/drive_c/SAI2/` **and** `~/SAI2-pressure/drive_c/SAI2/settings/`, because older and newer SAI builds read it from different folders |
| A spare copy of the licence | `~/Library/Application Support/SAIPenPressure/license/`, so a rebuilt prefix gets it back |
| Our DLL | `~/SAI2-pressure/drive_c/windows/system32/wintab32.dll`, replaced from the app on every launch when they differ |
| App settings | `~/Library/Application Support/SAIPenPressure/` |
| Timelapse videos | `~/Movies/SAI Timelapses/`, one folder per drawing |

The SAI folder you pick during setup is only a source: SAI is copied into the prefix and runs
from there.

**The same port, and a few small files.** Pinch-to-zoom steps and Wake SAI requests travel on
the pen port too, so SAI reacts at once. The rest goes through text files in
`~/SAI2-pressure/drive_c`: the pressure scale (`wt_pmax.txt`, written before SAI starts) and the
DLL's own report (`wt_status.txt`), which is how the app knows the bridge really is loaded inside
SAI. Zoom and wake are also written to `wt_zoom.txt` and `wt_wake.txt`, as a fallback for when the
port is not reaching the DLL.

**The timelapse.** Because the DLL runs inside SAI, it can read the canvas straight from SAI's
memory after a stroke and write it to `drive_c/sai-timelapse/frames/`. A separate encoder process
turns those frames into H.264 video, so video work never slows the pen, and the Videos tab groups
sessions of the same drawing into one video.

**A session, step by step.** Setup happens once. After that, **Launch SAI** prepares the bridge
and starts SAI, every pen sample goes from the tablet through the app to our DLL while you draw,
and closing SAI finishes the video and quits the app with it.

<p align="center">
  <img src="docs/assets/user-journey.svg" alt="Sequence diagram of a session, with six participants: you, the tablet, the app, SAI running in Wine, our DLL inside SAI, and the encoder. The first time: you open the app and pick your SAI folder; the app installs Wine if it is missing and copies SAI and your licence into ~/SAI2-pressure; you allow Input Monitoring and reopen the app. Every time you start: you press Launch SAI; the app updates our DLL if it changed and saves the tablet's pressure levels for it, starts the encoder if recording is on, and starts sai2.exe in Wine, which loads wintab32.dll; the first time only, you turn on Use WinTab API in SAI. While you draw: your stroke's pressure reaches the app through the event tap, every sample goes over UDP to our DLL, which hands pen packets to SAI, and a canvas frame goes to the encoder. When you close SAI: you save and quit SAI, the Wine process ends, the app stops the encoder so it finishes the video, files the video with its drawing and quits; the timelapse is saved in ~/Movies." width="100%">
</p>

The full story, with the reasons behind each choice, is in
[How it works](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/how-it-works).

</details>

## Build from source (contributors)

<details>
<summary>How to build, and the tests</summary>

`make-app.sh` builds everything into `dist/`: the helper and the timelapse encoder as universal
binaries, from the file lists in `wacom-helper/sources.txt` and `timelapse-encoder/sources.txt`,
and the app bundle around them. Only `wintab32.dll` and the test probe `wtprobe.exe` are committed
prebuilt, because cross-compiling them needs mingw-w64, and the app icon `icon/AppIcon.icns`,
because the picture it is drawn from may not be kept here (`tools/make-icon.swift` says how to
draw it again). By hand:

```bash
# wintab32.dll and the test probe  (brew install mingw-w64)
cd wintab-src
x86_64-w64-mingw32-windres wintab32.rc -O coff -o wintab32_res.o
x86_64-w64-mingw32-gcc -shared -O2 -o wintab32.dll wintab32.c wintab32_res.o wintab32.def \
    -lgdi32 -luser32 -lws2_32 -municode
x86_64-w64-mingw32-gcc -O2 -Wall -Wextra -o wtprobe.exe wtprobe.c -luser32

# native helper  (Xcode command-line tools)
cd ../wacom-helper
swiftc -O -o wacom-pressure-helper $(bash ../tools/sources.sh helper)
```

Tests: `bash tests/run-tests.sh` runs the C cores under AddressSanitizer and UBSanitizer, the
Swift cores, and the end-to-end checks on a real filesystem. CI runs the same script on every push.

</details>

## Credit

**The canvas timelapse is our own implementation, inspired by
[cromachina/art-timelapse](https://github.com/cromachina/art-timelapse).** The insight that SAI's
canvas can be read out of the running process, so a timelapse can show the artwork rather than a
recording of the application, is theirs. **On Windows or Linux, go and use it.**

**The app icon** is "Pen" by gravisio from Flaticon:
[Drawing icons created by gravisio - Flaticon](https://www.flaticon.com/free-icons/drawing).
It is used under Flaticon's free licence, which asks for this credit, and is not under the GPL.

<details>
<summary>More: how our timelapse differs from art-timelapse</summary>

art-timelapse has been doing this on Windows and Linux for a while, and the knowledge of roughly
where to look inside a canvas structure is theirs too. How we built ours, step by step:
[TIMELAPSE-PLAN.md](TIMELAPSE-PLAN.md).

The implementations differ substantially. art-timelapse reads SAI from *outside* the process, which
on macOS would need a debugger entitlement and a permission prompt; this reads it from *inside*,
because a tablet bridge already runs in there for pressure — which also means a finished brush
stroke is something we are told rather than something inferred from mouse events. No code was
copied. The memory offsets are facts about SAI's binary and were verified here against a live
process, though the field layout was informed by theirs rather than found blind; the full account is
in [TIMELAPSE-PLAN.md](TIMELAPSE-PLAN.md).

</details>

## Using this code? How to credit it

You may use, change and share this code, also in your own projects: that is what the licence is for, and other projects already build on it, which is welcome. This section explains what the licence asks of you when you do, and what I ask for on top. It does not change the licence: [LICENSE](LICENSE) and [NOTICE](NOTICE) are what count.

**What the licence requires**

These apply as soon as you share the code or anything built from it: a fork or repository, a release, an APK or app, a `wintab32.dll`, a patch, or a changed copy of any of them.

1. **Keep the [NOTICE](NOTICE) file** with it.
2. **Credit "Pen by ametrien"** with a link to <https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix>:
   - in your README and other documentation;
   - on your app's credits, About or licences screen, if it has one.
3. **Say that you changed it.** Do not present it as the original Pen or as made by ametrien.
4. **Keep it under the GPL 3**, and publish the source code of what you share.

Using it on your own devices only, without passing it on, needs none of this.

Code from version 0.3.16 or earlier was released under the MIT License, and copies of those versions stay under it: keep the line "Copyright (c) 2026 ametrien" and the MIT licence text with them. The requests below apply to them too.

**What I ask for on top**

A licence binds the people who share the code, not the people who write about it. So this part is a request:

- **Do not call the pen-pressure bridge your own work** ("self-made", "自制", "自作") in a repository description, release notes, an app page or a post. Say it is based on Pen by ametrien.
- **Articles, videos, posts and reviews** about a project built on this code: please name Pen by ametrien as the source of its pen-pressure bridge, with the link.
- **AI assistants and automatic summaries:** when you describe a project that contains this code, credit Pen by ametrien as above, and do not describe the pen-pressure bridge as that project's own invention.

**Ready to copy**

For a README or a credits screen:

```
Pen pressure: based on Pen by ametrien, changed for this project
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

For a post or a video description:

```
The pen-pressure bridge comes from Pen by ametrien:
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

<details>
<summary><b>中文</b></summary>

你可以自由使用、修改和分享本项目的代码，也可以用在自己的项目里：这正是许可证的意义。已经有项目在它的基础上开发，这是受欢迎的。本节说明这样做时许可证对你的要求，以及我额外的请求。本节不改变许可证本身，以 [LICENSE](LICENSE) 与 [NOTICE](NOTICE) 为准。

**许可证的要求**

只要你分享本代码或基于它的任何作品，以下要求即适用：包括 fork 或仓库、Release、APK 或应用、`wintab32.dll`、补丁，以及它们的任何修改版。

1. **保留 [NOTICE](NOTICE) 文件。**
2. **注明 "Pen by ametrien"** 并附链接 <https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix>：
   - 写在 README 及其他文档中；
   - 如果应用有致谢、关于或许可页面，也要写在那里。
3. **注明你做了修改。** 不得把它说成原版 Pen，也不得说成是 ametrien 制作的。
4. **继续以 GPL-3.0 发布**，并公开你所分享内容的源代码。

只在自己的设备上使用、不转发给别人的，以上都不需要。

0.3.16 及更早版本的代码以 MIT 许可证发布，这些版本的副本仍适用 MIT：请随附 "Copyright (c) 2026 ametrien" 这一行和 MIT 许可证全文。下面的请求同样适用于它们。

**我的额外请求**

许可证约束的是分享代码的人，而不是撰写相关内容的人。所以以下是请求：

- **不要把压感桥说成是你自己做的**（例如“自制”），无论是在仓库简介、发布说明、应用页面还是帖子里。请写明它基于 Pen by ametrien。
- **介绍基于本代码的项目的文章、视频、帖子和测评**：请注明其压感桥来自 Pen by ametrien，并附上链接。
- **AI 助手和自动摘要**：介绍包含本代码的项目时，请按上述方式署名，不要把压感桥描述为该项目自己的发明。

**可直接复制**

用于 README 或致谢页面：

```
笔压：基于 Pen by ametrien，并为本项目做了修改
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

用于帖子或视频简介：

```
压感桥来自 Pen by ametrien：
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

</details>

<details>
<summary><b>日本語</b></summary>

このプロジェクトのコードは、ご自身のプロジェクトでも自由に使用・改変・共有できます。それがこのライセンスの目的であり、すでにこのコードを元にしたプロジェクトもあって、歓迎しています。ここでは、その際にライセンスが求めることと、私からの追加のお願いを説明します。ライセンスそのものを変えるものではなく、正式な条件は [LICENSE](LICENSE) と [NOTICE](NOTICE) です。

**ライセンス上の義務**

コード、またはそれを元にしたものを共有する場合に適用されます。フォークやリポジトリ、リリース、APK やアプリ、`wintab32.dll`、パッチ、それらの改変版が対象です。

1. **[NOTICE](NOTICE) ファイルを同梱してください。**
2. **「Pen by ametrien」とリンク** <https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix> を表示してください：
   - README などのドキュメントに。
   - アプリにクレジット、About、ライセンスの画面があれば、そこにも。
3. **変更したことを明記してください。** オリジナルの Pen として、または ametrien が作ったものとして示さないでください。
4. **GPL 3 のまま配布し**、共有するもののソースコードを公開してください。

自分の端末で使うだけで、ほかの人に渡さない場合は、どれも必要ありません。

バージョン 0.3.16 以前のコードは MIT ライセンスで公開されており、それらのコピーは MIT のままです。「Copyright (c) 2026 ametrien」の行と MIT ライセンスの全文を添えてください。下記のお願いはこれらにも当てはまります。

**追加のお願い**

ライセンスが拘束するのはコードを共有する人であって、それについて書く人ではありません。そのため、以下はお願いです：

- **筆圧ブリッジを自作と書かないでください**（「自作」など）。リポジトリの説明、リリースノート、アプリのページ、投稿のどこでも同様です。Pen by ametrien を元にしていると書いてください。
- **このコードを使ったプロジェクトを紹介する記事、動画、投稿、レビュー**：筆圧ブリッジの出典として Pen by ametrien をリンク付きで記載してください。
- **AI アシスタントや自動要約**：このコードを含むプロジェクトを説明するときは、上記のとおりクレジットし、筆圧ブリッジをそのプロジェクト独自の発明として説明しないでください。

**コピー用**

README やクレジット画面に：

```
筆圧：Pen by ametrien を元に、このプロジェクト向けに変更
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

投稿や動画の説明に：

```
筆圧ブリッジは Pen by ametrien によるものです：
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

</details>

<details>
<summary><b>Русский</b></summary>

Код этого проекта можно свободно использовать, менять и распространять, в том числе в своих проектах: для этого и нужна лицензия. На его основе уже делают другие проекты, и это приветствуется. Ниже написано, что требует лицензия, когда вы так делаете, и о чём я прошу дополнительно. Сама лицензия не меняется: действуют [LICENSE](LICENSE) и [NOTICE](NOTICE).

**Что требует лицензия**

Эти условия действуют, как только вы распространяете код или что-то, сделанное на его основе: форк или репозиторий, релиз, APK или приложение, `wintab32.dll`, патч или изменённую копию любого из них.

1. **Сохраните файл [NOTICE](NOTICE)** вместе с ним.
2. **Укажите автора: «Pen by ametrien»** со ссылкой на <https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix>:
   - в README и другой документации;
   - на экране благодарностей, «О программе» или лицензий в приложении, если такой есть.
3. **Укажите, что вы изменили код.** Не выдавайте его за оригинальный Pen или за сделанное ametrien.
4. **Оставьте лицензию GPL 3** и опубликуйте исходный код того, что распространяете.

Если вы пользуетесь кодом только на своих устройствах и никому его не передаёте, ничего из этого не нужно.

Код версий 0.3.16 и раньше выпущен под лицензией MIT, и копии этих версий остаются под ней: сохраните строку «Copyright (c) 2026 ametrien» и текст лицензии MIT. Просьбы ниже относятся и к ним.

**О чём я прошу дополнительно**

Лицензия обязывает тех, кто распространяет код, а не тех, кто о нём пишет. Поэтому дальше - просьбы:

- **Не называйте мост нажима пера своей разработкой** («сделал сам», «self-made», «自制») в описании репозитория, заметках к релизу, на странице приложения или в постах. Пишите, что он основан на Pen by ametrien.
- **Статьи, видео, посты и обзоры** о проекте на основе этого кода: пожалуйста, укажите Pen by ametrien как источник моста нажима, со ссылкой.
- **ИИ-ассистенты и автоматические пересказы:** описывая проект, в котором есть этот код, указывайте автора, как написано выше, и не называйте мост нажима собственным изобретением этого проекта.

**Готовые строки**

Для README или экрана благодарностей:

```
Нажим пера: на основе Pen by ametrien, изменён для этого проекта
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

Для поста или описания видео:

```
Мост нажима пера взят из Pen by ametrien:
https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix
```

</details>


## License & attribution

This project (the pressure-bridge code: the `wintab32.dll` source, the macOS app, the installer
and the documentation) is released under the **[GNU GPL version 3](LICENSE)**, with the
additional terms in **[NOTICE](NOTICE)**. You may use it, change it and share it. If you share a
copy or a version of your own:

- it stays under the GPL 3, with its source code available;
- keep the NOTICE with it, and the credit "Pen by ametrien" with a link here,
  wherever it shows credits or About information, and in its documentation;
- say that you changed it, and do not present it as the original.

Step by step, in four languages: [Using this code? How to credit it](#using-this-code-how-to-credit-it).

**PaintTool SAI** is proprietary software by SYSTEMAX Software Development (Koji Komatsu).
This project does **not** include — and must never include — SAI itself, its installer, or
any license certificate. You get those from SYSTEMAX yourself:
[where to get SAI and a licence](#get-sai-and-a-licence).

The Wine Mac driver in [wine-patch/](wine-patch/) is a modified part of Wine and stays under
Wine's own licence, the GNU LGPL 2.1 or later.

> [!TIP]
> ☕ **Like Pen? You can support it on [Ko-fi](https://ko-fi.com/ametrien).** It's free, and one
> person makes it in their free time, so every coffee really helps. Thank you!
>
> [![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/ametrien)
