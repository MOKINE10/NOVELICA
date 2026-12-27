# 見た目の専用Inspectorの設計案

- 日付：2026-12-27
- 状態：承認済み（2026-12-27）。[実装の記録](2026-12-27-look-inspector.md)
- 位置づけ：[NovelicaPlayerと画面の設計案](2026-12-27-novelica-player-design.md#5進め方)の2段目「部品のInspectorで見た目を直す」の具体案

## 1　困っていること

シークバーを直すとき、設定が3か所に分かれている。

| 変えたいもの | 今の場所 |
| --- | --- |
| バーの画像、色、太さ、ノブの上下のずれ | `Bar` の **Theme Overrides** |
| ノブの画像、大きさ、色 | デザイン用シーンの一番上のノード |
| 線の縦の位置、つまんだときの倍率 | `A01.tscn` の `UI` |

- Theme OverridesはGodotの標準の欄で、色、数値、画像という種類で分かれる。太さが **Content Margins** にあるなど、名前から想像しにくい。
- 影や傾きなど、`Style.json` に保存できない項目も並ぶ。
- 「このノードだけの例外」のための欄を、共通の見た目の編集に使っている。

## 2　決めたこと

利用者との相談で、次の方針になった。

- UIエレメンツ専用のInspectorを作る。内容はTheme Overridesとほぼ同じにする。
- 部品の見たままの部分で分ける。
- 保存できる項目だけを出す。

## 3　画面（提案）

名前は **Look**。シークバーでは次のように出す。

```text
Look ─ SeekBar 1
  Applies to  Only A01                    [Use Shared Design]

  ▾ Bar
      Fill With     ( Color | Image )     UI/block_bar.png
      Thickness     14 px
  ▾ Played
      Fill With     ( Color | Image )     #1a757772
      ▸ Hover       Same as normal
  ▾ Knob
      Fill With     ( Color | Image )     UI/SeekHandle.png
      Size          0 px   (0 = 9×21 of the image)
      Offset        6 px
      ▸ Hover       Same as normal
      ▸ Disabled    Same as normal
  ▸ Preview
  ▸ Center Number
```

- 一番上に、効く範囲を必ず出す。共通のデザインなら `All Books and screens`、Book専用なら `Only <Book名>`。
- **Color** と **Image** は切り替え式にし、選んだほうの項目だけを出す。
- **Hover** などは、はじめは `Same as normal`。オンにした状態だけ、別の値を持つ。
- 数値を変えると、その場で見本に反映する。取り消しとやり直しに対応する。
- 部品を選ばなくても、一番上のノードで全部の部分を編集できる。`Bar` などを選んだときは、その部分だけを出す。

### 今の欄の扱い

- Theme Overridesは残す。どちらで変えても同じ値になり、保存も今と同じ仕組みを通る。
- 一番上のノードに今ある **Knob** や **Gap** などの欄は、Lookへ移して二重に出さない。

## 4　項目の名前（提案）

### 背景を持つ部分

ボタン、トグル、入力欄、窓、文字の背景、バー、ノブに共通。使えない項目は出さない。

| Look | 今の場所 | `Style.json` |
| --- | --- | --- |
| **Fill With: Color** | StyleBoxFlatの **BG Color** | `color` |
| **Border**、**Border Color** | **Border Width**、**Border Color** | `border`、`border_color` |
| **Corners** | **Corner Radius** | `radius` |
| **Fill With: Image** | StyleBoxTextureの **Texture** | `image` |
| **Slice**（伸ばさない端の幅。Unityの9-sliceと同じ） | **Texture Margins** | `slice` |
| **Tint** | **Modulate** | `tint` |
| **Padding**（中身までの余白） | **Content Margins** | `padding` |

### 文字

| Look | 今の場所 | `Style.json` |
| --- | --- | --- |
| **Font**、**Font Size** | **Fonts**、**Font Sizes** | `font`、`font_size` |
| **Text Color** | **Colors** | `text_color` |
| **Outline**、**Outline Color** | **Outline Size**（4で1px）、**Font Outline Color** | `outline`、`outline_color` |
| **Align** | ノードの **Alignment** | `text_align` |
| **Placeholder Color**、**Placeholder Italic** | **Colors** と一番上のノード | `placeholder_color`、`placeholder_italic` |
| **Caret Color**、**Caret Width**、**Selection Color** | **Colors**、**Constants** | `caret_color`、`caret_width`、`selection_color` |

**Outline** は画面のpxで入れる。4倍の換算はLookが行う。

### 部分と状態

| 描くもの | Lookの見出し | 状態 |
| --- | --- | --- |
| ボタン、一覧の枠 | **Button**、**Card** | Normal、Hover、Pressed、Focus、Disabled |
| トグル | **Option** など | Normal、Hover、On、On Hover、Focus、Disabled |
| 入力欄 | **Field** | Normal、Focus |
| スライダー、シークバー | **Bar**（`track`）、**Played**（`fill`）、**Knob** | PlayedにHover、KnobにHoverとDisabled |
| ゲージ、残り時間 | **Bar**（`track`）、**Filled**（`fill`） | なし |
| 窓、文字 | 部分の名前 | なし |

スライダーの **Played** は、シークバー以外では **Filled** と出す。

### スライダーとシークバー

| Look | 今の場所 | `Style.json` |
| --- | --- | --- |
| **Bar → Thickness** | `Bar` の **Content Margins** の上下の合計 | `padding` の上下 |
| **Knob → Size** | **Knob → Size**、画像なら **Image Size** | `knob` の `size`、`knob_image_size` |
| **Knob → Offset** | **Grabber Offset** | `knob_offset` |
| **Knob → Zoom While Held** | スライダーは一番上のノード | `knob_zoom` |

**Thickness** を変えると上下に半分ずつ分ける。上下が違う値の今のデザインは、変えるまでそのままにする。

### 並べ方と、部分だけの設定

見た目の下に **Layout** として分ける。項目は今と同じ。

| Look | `Style.json` |
| --- | --- |
| **Direction**、**Columns**、**Gap**、**Align**、**Order** | `direction`、`columns`、`gap`、`align`、`order` |
| **Size**、**Minimum Size** | `size`、`min_size` |
| **Button Design**、**Paused Design** など | `design`、`paused_design` |
| **Mark Off / On**、**Image Off / On**、**Mark Size** | `marks`、`mark_images`、`mark_size` |
| **Arrow**、**Arrow Size** | `arrow`、`arrow_size` |
| **Corner** | `corner` |
| **Press Sound** | `sound` |

`align_self`、`grow`、`hidden` と、並べるだけの部分の `padding` は、今もエディタにはなく、`Style.json` に直接書く。この案でも同じにする。`Style.json` に書いてある値は、これまでどおり消さない。

## 5　シークバーの置き方（提案）

線の位置と倍率は見た目ではなく `UI` が持つので、保存先は変えない。`UI` のInspectorの名前だけを直す。

| 今 | 変更後 | 内容 |
| --- | --- | --- |
| **Seek Bar Height** | **Line Above Window** | 本文ウィンドウの上の端から、線の中心までのpx。太さと間違えないようにする |
| **Seek Knob Zoom** | **Knob Zoom While Held** | つまんでいる間の倍率 |

`seek_bar_height` は部品の枠の高さなので、線の位置とは一致しない（A01では15で線が4.5px上、30で15px上）。保存する値と意味は変えず、Inspectorで換算する。

## 6　その場での編集（提案）

同じLookを、`SeekBar` やボタンを選んだInspectorにも出す。シーンを開かずに直せる。

- 1つのデザインを複数の部品が使うので、**Used by 12 elements** のように数を出す。直すとすべてに効く。
- 効く範囲は、Bookの中では「この作品だけ」を最初に選ぶ。Book専用のデザインがなければ、最初の変更のときに作る。
- その部品だけを変えることはできない。名前付きのスタイルを作る[3段目](2026-12-27-novelica-player-design.md#5進め方)で扱う。
- 保存の時期は、シーンの保存に合わせる。保存せずに閉じれば `Style.json` も変わらない。

シーンと `Style.json` の2つのファイルを一緒に扱うので、1段目より難しい。取り消しと、ほかのデザイン用シーンを同時に開いた場合を先に試す。

## 7　`Same as normal` の保存

`Style.json` では、状態に書いていない項目は `normal` の値になる（今の仕様）。

- 共通のデザインでは、`Same as normal` の状態を書かない。`Normal` を変えると一緒に変わる。
- Book専用のデザインは、共通との差だけを書くので「共通にある状態をなくす」と書けない。その場合は、今の `Normal` の値を書き出し、保存のたびに合わせる。
- 今のデザインで `Normal` と同じ値が書いてある状態は、開いたときに `Same as normal` と見なす。保存しても見た目は変わらない。

## 8　互換性

- `Style.json`、`UI.json`、シーンの形は変えない。ほかのランタイムの対応は要らない。
- 開いて保存しただけなら、ファイルは変わらない。[7](#7same-as-normal-の保存)の書き方に変わるのは、その状態を編集したときだけ。
- `addons/novelica_block/` だけの変更になる。

## 9　進め方（提案）

| 段 | 内容 | 終わりの基準 |
| --- | --- | --- |
| 1 | デザイン用シーンのLook。まずシークバーとスライダー、[5](#5シークバーの置き方提案)の名前 | A01のシークバーの画像、太さ、ノブを、Theme Overridesを開かずに直せる |
| 2 | 残りの全デザイン | 今のTheme Overridesで保存できる項目が、すべてLookにある |
| 3 | [その場での編集](#6その場での編集提案) | `SeekBar` を選んで3手でノブを直せる |

1段目の後で利用者が触り、名前と並びを直してから広げる。

## 10　確認してほしいこと

1. **Look** という名前と、**Bar**、**Played**、**Knob** の分け方。
2. **Hover** などを、はじめは `Same as normal` にして隠すこと。
3. 進め方の順番。
