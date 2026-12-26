# Pen for macOS：Mac で PaintTool SAI 2 を筆圧とタイムラプス付きで動かす、Wine ベースのアプリ（SAI のファイルは含まれていません）

[English](README.md) · [Русский](README.ru.md) · [中文](README.zh-CN.md) · **日本語**

[![release](https://img.shields.io/github/v/release/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix?include_prereleases&sort=semver)](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)
[![license](https://img.shields.io/github/license/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-FF5E5B?logo=kofi&logoColor=white)](https://ko-fi.com/ametrien)

> [!NOTE]
> <details>
> <summary><b>SYSTEMAX様へ、心からの敬意と感謝を込めて。</b></summary>
>
> 本プロジェクトは、約15年にわたりPaintTool SAIを愛用させていただいている一ファンが、SAIへの深い愛情から個人的に制作いたしました、非公式のファンプロジェクトでございます。SAIをmacOSやAndroidでも使わせていただけたら、というのが長年の夢であり、本プロジェクトはその夢を形にしようとした、ささやかな試みにすぎません。
>
> 本プロジェクトは、ご利用の皆様がお持ちのWindows版PaintTool SAIを、macOSやAndroid上で動かすための、ささやかな非公式アプリでございます。PaintTool SAI本体やそのファイル、ライセンスは一切含まれておりません。ご利用の皆様には、SAIをSYSTEMAX様の公式サイトから入手し、正規のライセンスをご購入いただくようお願いしております。
>
> このような素晴らしいソフトウェアを生み出し、長年にわたり大切に開発を続けてくださっているSYSTEMAX様に、心より御礼申し上げます。
>
> 万が一、本プロジェクトがご迷惑となる場合や、SYSTEMAX様より公開停止のご要望をいただいた場合には、直ちに公開を取り下げさせていただきます。何卒よろしくお願い申し上げます。
>
> </details>

> [!IMPORTANT]
> **Pen（旧称 SAI Pen）は、Windows 版の PaintTool SAI を macOS で動かす、ささやかな非公式アプリです。
> PaintTool SAI 本体も SAI のライセンスも含まれていません**。ライセンスなしで SAI のロックを解除することも
> できません。ご自身の SAI と、SYSTEMAX で購入したライセンスをご用意ください。SAI は必ず [SYSTEMAX の公式サイト](https://www.systemax.jp/ja/sai/devdept.html)から
> ダウンロードしてください。ライセンスをまだお持ちでない方は、ぜひ[正規のライセンスをご購入](https://www.systemax.jp/ja/sai/purchase/purchase.php)いただき、
> SYSTEMAX を応援してください。

**PaintTool SAI Ver.2** を macOS で：ペンタブレットをつないだ Mac で、SAI に**本物の筆圧**を伝えるアプリです。
描いている間に**キャンバスのタイムラプス**も録画でき、Finder では **`.sai2` の作品が絵で表示されます**。無料・オープンソースです。

<p align="center">
  <img src="docs/assets/screenshots/sai-on-mac.png" alt="MacBook で動く PaintTool SAI Ver.2 と Pen。キャンバスには筆圧のついたストローク" width="88%">
</p>

> [!NOTE]
> このページは日本語の簡易版（翻訳）です。よくある質問を含む詳しい説明は、今のところ英語版の
> [README](README.md) にしかありません。内容が異なる場合は、英語版が正しいものとしてお読みください。
> アプリの画面は今のところ英語のみのため、ボタンやタブの名前は画面に表示される英語のまま記載しています。

Android で SAI Ver.2 を使いたい方へ：同じく私が作った
**[Pen for Android](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-Android/blob/main/README.ja.md)** もあります。

> [!WARNING]
> **非公式で、動作保証はありません。** Pen は SYSTEMAX（SAI の開発元）とは関係ありません。
> SAI が好きな一人のファンが作ったファンプロジェクトです。Mac の機種、プロセッサ、macOS のバージョンは
> とても多いので、不具合はあります。ご利用は自己責任でお願いします。SYSTEMAX 様からご要望があれば、
> すぐに公開を取り下げます。

## 必要なもの

- **Apple Silicon または Intel の Mac**（どちらでも動きます）。
- **macOS が認識するペンタブレット。** macOS がすべてのアプリに渡す標準のタブレットイベントを読むので、
  特定のメーカーや機種に限りません。
- **PaintTool SAI Ver.2**（無料でダウンロードできます）。ファイルを保存するには SYSTEMAX のライセンスも
  必要です（下記参照）。

Wine はセットアップの途中で自動的にインストールされます。Apple Silicon の Mac では、Wine の実行に
Rosetta が必要なため、まだ入っていなければ一緒にインストールされます。

## はじめかた

▶ **[動画チュートリアル](https://www.youtube.com/watch?v=EZ8P5fz_gmY)**（YouTube）。セットアップの流れを動画で見られます。

1. **[最新版をダウンロード](https://github.com/ametrien/Paint-Tool-SAI-pen-pressure-macOS-fix/releases/latest)**
   して、アプリを「アプリケーション」フォルダにドラッグします。
2. 初めて開くときは、**アプリを右クリック → 開く（Open）** を選んでください（Apple の公証を受けていない
   ため、macOS が一度だけ確認します）。
3. セットアップ画面の案内に従ってください。Wine のインストール、SAI のフォルダの指定、必要な許可
   （1つだけ）の確認を行います。

**「入力監視」（Input Monitoring）が必要な理由：** SAI が前面にあるあいだも Pen がタブレットを読み取り、
筆圧を SAI に渡すためです。ほかのアプリ向けの入力を読むのがこの許可の役割なので、macOS の確認画面では
キー入力の受信として表示されます。Pen が使うのは、ペン、ピンチでのズーム、SAI を呼び戻す操作（SAI のクリックと ⌃⌥⌘Space）だけです。
キー入力は Keys タブの設定も含めてこの許可なしで SAI に届き、入力した内容を Pen が保存したり送信したりする
ことはありません。

**1分でできる確認：** **Pen** タブの **ペンをテスト**（Test pen）で、アプリが送った筆圧と、SAI 側で実際に受け取った筆圧が
表示されます。正しく動いていれば、両方のバーがペンに合わせて動きます。

→ **[詳しいインストール手順](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/install)**（英語）。
ターミナルからの手動インストールの方法も載っています。

## SAI とライセンス

**SAI Ver.2（無料ダウンロード）**

1. 公式ページを開きます：**[systemax.jp/ja/sai/devdept.html](https://www.systemax.jp/ja/sai/devdept.html)**
2. **SAI Ver.2 64bit** の ZIP ファイル（ファイル名が `64bit-ja.zip` で終わるもの）をダウンロードします。
   32bit 版や、`.exe` でインストールする *SAI Ver.1* ではありません。
3. 好きな場所（例えば「書類」フォルダ）に展開し、アプリのセットアップ画面でそのフォルダを選びます。

**ライセンス（有料、保存するときだけ必要）**

ライセンスがなくても、SAI で絵を描くことはでき、筆圧も使えますが、保存はできません。SYSTEMAX が
販売しているライセンスは *SAI Ver.1* の1種類だけで、これで Ver.2 の保存もできるようになります。

1. **ライセンスを購入します：** [systemax.jp/ja/sai/purchase/purchase.php](https://www.systemax.jp/ja/sai/purchase/purchase.php)
2. **SYSTEMAX からのメールを待ちます。** ライセンス情報のメールに、**ライセンス番号**と
   **証明書のダウンロード用パスワード**が書かれています。
3. **このアプリから起動した SAI で System ID を確認します：** *Others → System ID*（SAI のメニューが
   日本語の場合は「その他」メニュー）。証明書はこの ID に結びついています。Wine で動く SAI は別の ID を
   持つので、Windows パソコンでの ID はここでは使えません。
4. **証明書をダウンロードします。** **[systemax.jp/ja/license.html](https://www.systemax.jp/ja/license.html)**
   でライセンス番号、パスワード、System ID を入力すると、`sai-….slc` というファイルがもらえます。
5. **アプリから証明書をインストールします：** *セットアップ → すべての手順を表示 → SAI ライセンス（任意） → インストール…*
   （英語表示では *Setup → Show all steps → SAI license → Install…*）で、
   そのファイルを選びます。

メールが見つからない場合は、SYSTEMAX に再送を依頼できます：[systemax.jp/ja/sai/reissue.php](https://www.systemax.jp/ja/sai/reissue.php)。
このプロジェクトは SYSTEMAX とは関係がないため、ライセンスの販売、発行、解除はできません。

## おもな機能

- SAI で**本物の筆圧**：最大 8192 段階。描き心地のプリセットがいくつかあり、自分の設定も保存できます。
- **Mac のアプリと同じ操作感：** ⌘ のショートカット（⌘Z、⌘S など）、トラックパッドのピンチでズームと
  2本指スクロール、Retina ディスプレイでくっきり表示される SAI。
- **マウスとトラックパッドもいつもどおり使えます。** 何かを外す必要はありません。タブレットは USB でも
  Bluetooth でもよく、複数のディスプレイにも対応しています。
- **キャンバスのタイムラプス**を、描きながら作成：パネルやカーソルは映らず、絵だけを録画します。
  ズームしても画面は飛びません。動画は `~/Movies/SAI Timelapses` に保存されます。
- **Finder で作品が見えます：** `.sai2` ファイルのアイコンに絵そのものが表示され、スペースキーを押すと
  SAI を開かずに大きく確認できます。追加のインストールは不要で、Pen を一度開けば使えます。
  表示されない場合は **セットアップ › Finder のプレビュー › 修復**（Setup › Finder previews › Repair）を押してください。
- **お絵描きの記録：** 日別・時間帯別・曜日別、1年分のカレンダーで、描いた時間とストローク数を表示。
  CSV にも書き出せます。
- **日本語・中国語・韓国語の文字が四角（□）にならず**、Mac に入っているフォントで正しく表示されます。
  SAI のメニューを日本語にすることもできます。
- **アプリ1つで、ターミナル不要：** Wine は自動でインストールされ、SAI もこのアプリもその場で
  アップデートできます。
- **Pen も日本語で表示されます：** Mac の言語の一覧で日本語が英語より上にあれば、自動で日本語になります。
  **詳細設定 › 一般 › Pen の言語** で英語と日本語を選ぶこともでき、Pen の再起動後に反映されます。

## 含まれないもの

- **SAI とそのライセンスは含まれません。** ご自身でご用意ください。
- **SAI は改変しません。** `sai2.exe` には手を加えません。筆圧は、SAI が自身の WinTab 対応のために
  読み込む `wintab32.dll` と、macOS 側で動く補助プログラムを通して伝えています。
- **対応しているのは筆圧だけです。** 傾き、回転、テールスイッチの消しゴムは伝わりません。
- **SAI の上部のメニューバー**（File、Edit など）は**ペンではクリックできません。** メニューは
  トラックパッドかマウスで操作してください。

## うまくいかないとき

1. まず [FAQ](README.md#faq) と **[Troubleshooting](https://ametrien.github.io/Paint-Tool-SAI-pen-pressure-macOS-fix/troubleshooting)**
   （英語）をご覧ください。
2. 筆圧の問題なら、**Pen** タブの **ペンをテスト**（Test pen）を押してください。アプリが送った内容と、Wine が実際に
   受け取った内容が表示されます。上のバーは動くのに下のバーが動かない場合は、どのボタンを押せばよいか
   アプリが教えてくれます。
3. それでも解決しない場合は、
   **[Reddit のスレッド](https://www.reddit.com/r/PaintToolSAI/comments/1usoz18/i_built_a_tool_that_makes_pen_pressure_work_for/)**
   にコメントしてください（GitHub の issues は現在オフにしています）。セットアップ タブの
   **問題レポートをコピー**（Copy problem report）でコピーした内容も貼り付けてください。

**できれば英語でお願いします。** 機械翻訳（DeepL、Google 翻訳、ChatGPT など）で大丈夫です。
その下に日本語の原文も添えていただけると助かります。

## ライセンス

GPL-3.0 に、クレジット表記についての追加条件がついています：[LICENSE](LICENSE)、[NOTICE](NOTICE)、
[License & attribution](README.md#license--attribution) をご覧ください。PaintTool SAI は SYSTEMAX の
商用ソフトウェアで、このプロジェクトには含まれていません。

### このプロジェクトのコードを使う場合のクレジット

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

> [!TIP]
> ☕ **Pen を気に入っていただけたら、[Ko-fi](https://ko-fi.com/ametrien) で応援していただけるとうれしいです。**
> 無料で、一人で空いた時間に作っています。コーヒー一杯でも大きな励みになります。ありがとうございます！
>
> [![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/ametrien)
