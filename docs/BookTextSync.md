# 台本の書き方と保存

台詞と基本演出はSectionごとのTXTに、詳細設定はJSONに、UIはGodotのシーンに保存します。**編集はSectionごと、同期はBook全体**です。

[操作](#操作) · [保存一式](#保存一式) · [TXTの記法](#txtの記法) · [本文だけを追記](#読み込み時に本文だけを追記する) · [対応タグ](#対応タグ)

## 操作

Book、Section、Segment、Blockのどれを選んでも、Inspector上部から同じ操作ができます。Bookに属さない単体シーンでは、Godotのシーン保存を使います。

| 操作 | 使う場面 | 結果 |
| --- | --- | --- |
| **Save TXT** | Godotで編集した | Book全体の保存一式と編集中のシーンを更新 |
| **Reload TXT** | 外部エディタで台本を書き換えた | 検証と確認の後にBook全体を置き換え、同じIDのBlockがあれば再選択 |
| **Open TXT…** | 別の保存一式を開く | `Book.json` を含むフォルダを読み込み、Script Rootもその親に変更 |

読み込みはUndo／Redoに対応し、Open TXTのUndoではScript Rootも元に戻ります。**Sync Text On Save** は初期設定でオンです。通常のシーン保存でもTXTが更新されます。

**保存先** は **Project Settings → Novelica → Text → Script Root** で指定します。初期値は `res://Assets/Books` です。Inspectorの **Save Path** にはScript RootとBook Nameを合わせたパスが表示されます。

**後から操作した方が勝ちます。** 保存すればGodotの内容でTXTを書き換え、Reload TXTを押せばTXTの内容でBookを置き換えます。外で編集したTXTは、Godotで保存する前にReload TXTで読み戻してください。NOVELICAは、TXTが外で変わったかどうかを調べません。履歴が必要な作品は、Gitなどで管理してください。

保存でTXTが変わるときは、書き換える前の一式を1回分だけ `PreviousText/<Book Name>/` に残します。次に内容の違う保存をすると、置き換わります。Script Rootが `res://Assets/` の外なら、Script Rootの中に作ります。戻すには、必要なファイルを元のフォルダへ写してReload TXTを押します。

## Bookの名前を変える

作品の表示タイトルはBookの`Title`で変更する。TXT保存フォルダの名前を変えるには、Bookノードを選択し、Inspector上部の **Rename Book…** を押す。新しいBook Nameを入力し、変更前後のパスと操作内容を確認して **Rename Book** を押す。たとえばScript Rootが`res://Assets/Books`でBook Nameが`SuKawaii`なら、保存先は`res://Assets/Books/SuKawaii`になる。[UI.tscn](#uitscnの場所)のフォルダも一緒に改名する。

- 既存Bookは現在のフォルダ名を引き継ぐ。新規Bookの初期名にはシーンファイル名を使い、未保存ならノード名を使う。フォルダ名として使えない場合はBook IDを使う。初回保存後はシーン名を変更しても保存先は変わらない。
- 現在のScript Rootに紐づいたフォルダがあれば、中に置いたメモ等も含めてフォルダごと改名する。初回保存、保存フォルダの消失、Script Root変更後の未連携時は、現在のシーンから新しいフォルダに書き出す。以前のRootにあるフォルダは移動しない。
- 改名を確定するとBook全体のTXT一式とシーンを保存する。シーン未保存の場合は⌘Sでシーンも保存する。Book ID、Title、シーンファイル名、ノード名、Script Rootは変更しない。読み戻すときのBook Nameは開いたフォルダ名で決まる。
- 別のファイルやフォルダと名前がぶつかった場合は上書きしない。複数のシーンが同じフォルダを参照している場合、他のシーンのリンクは自動更新されない。

## 再生と保存

エディタでの再生は、保存していない変更も含めて、今のシーンの内容で始まります。TXTとの違いは再生に影響しません。

F5とF6の実行では、Godotが先にシーンを保存します（Editor Settingsの **Save Before Running**）。**Sync Text On Save** がオンなら、TXTも一緒に書き換わります。

## 保存一式

```text
Book.json                   Book設定、Section名・経路、Section/Segment設定、音声操作
<Section名>.txt             Segment、Block、本文、話者、Bg、基本演出
Functional/<名前>.txt        Functional Segment（使う作品だけ。ほかの設定はBook.jsonの functional）
Variables.yaml              変数の一覧（変数がある作品だけ）
Translations/<言語>.json    取り込んだ訳（翻訳がある作品だけ）
Direction/Blocks.json        Block詳細、obj詳細、UI Controls、Inspector表示順
Database/Windows.json       ウィンドウ名別の静的デフォルト
Database/Characters.json    キャラ名・素材一覧・条件・現行デフォルト
UI.json                     UIの部品、位置、設定（どのランタイムでも読める形）
Style.json                  作品だけのUIの見た目と並べ方（変える作品だけ）
UI.tscn                     GodotのUIツリーを保持するテキストシーン
```

本文TXTだけでは全設定を復元できないので、フォルダ一式を管理する。[音声](Audio.md)・画像・フォント・一般objの表示シーン等の外部アセットはコピーせず、`Bg/genkan.png`のような`Assets`から見た場所で参照する。`Assets`フォルダとNOVELICAランタイムがあれば復元できる。

### UI.tscnの場所

UIはGodotのシーンなので、`Assets`の外に置く。`Assets/Books/SuKawaii`のUIは`Books/SuKawaii/UI.tscn`になる。Script Rootが`res://Assets/`の外なら、これまでどおり他のファイルと同じフォルダに保存する。

[UI.json](UiSpec.md)とUI.tscnの両方に書けることは、Reload TXTではUI.jsonを優先する。UI.jsonで表せない設定は、UI.tscnから読む。`Style.json`は[デザインの編集](UI.md#スタイルを編集する)で保存するファイルで、Save TXTでは書き換えない。

`Assets`だけを別のプロジェクトへ移してUI.tscnがない場合は、UI.jsonからUIを作る。独自のノードは空の枠になる。どちらもなければ、シークバーだけの標準のUIで開く。そのときは、Reload TXTの確認の窓で知らせる。

`Translations/<言語>.csv` は[翻訳](Translation.md)の作業用で、Save TXTでは読み書きしない。

[Variables.yaml](Variables.md#variablesyaml)は手でも編集できる。TXTと同じく、外で変更した後はReload TXTで読み込む。最後の変数を消して保存すると、コメントのないファイルは削除する。

更新対象を全て検証・一時ファイルへ書き出してから置き換える。書き込み失敗時は置き換え済みファイルを元へ戻す。改名・削除・旧形式からの移行で不要になったTXT、言語、変数のファイルは、保存時に削除する。同じ名前のファイルがあれば、外で作ったものでも上書きする。どちらも書き換える前の一式に残る。保存一式に関係のないファイルには触らない。失敗時は削除したファイルも復元する。

保存先に、Book IDの違うBookの `Book.json` があれば、保存を中止する。

## Section名とファイル名

1つのSectionにつき1つのTXTを出力し、そのSection内の全Segment・全Blockをツリー順に連結する。ファイル名はシーンツリーの**Sectionノード名**を使う。たとえば`Bell` → `Bell.txt`、`放課後` → `放課後.txt`。Titleや内部IDはファイル名に使わない。

このTXTを外部エディタで編集し、任意のスコープの`Reload TXT`でBook全体へ反映する。本文変更のほか、Segment・Blockの追加や並べ替えも可能。全設定の復元には隣接するJSON・UIファイルも必要なので、TXTだけを別の場所へ取り出さず保存一式の中で編集する。

SectionをGodotで改名すると、次の保存でTXT名とBook.jsonの参照を一緒に更新する。Section IDと進行経路は変えない。外部でファイル名だけを変更する場合はBook.jsonの`scenario`参照も更新する必要があるため、改名はGodotから行うことを推奨する。

ファイル名に使用できない記号は置換し、末尾のドットや空白を除去する。日本語・内部の空白は保持する。Windowsの予約名には`_`を付ける。変換後の名前が重複する場合（大文字小文字だけの違いも含む）は、保存前にエラーで知らせる。Section名を変更して解消する。

従来の `Scenario/<Section名>.txt` と `Scenario/<Section ID>.txt` は、Book.jsonの参照から読み込める。次の保存でBook直下に移し、移行済みの管理対象TXTだけを旧フォルダから取り除く。移動先に未管理の同名ファイルがある場合は保存を中止する。TXT内のSegment・Block IDは、詳細設定との対応を維持するため引き続き保持する。

## 分岐とFunctionの保存

[インタラクション](Interaction.md)の順序はSectionのTXTに保存します。RouteにはSegmentやさらに内側のGroupを入れられます。Ifは省略すると常に成立します。

`[Group Answer]` の `Answer` はInspectorの **Label** です。表示用の連番は記入しません。読込時にSectionまたはRouteごとにGroupを上から数え、`Group1 Answer` のように表示します。従来の既定名を使った `[Group Group]` はラベル空欄を表します。

```text
[Group Answer] [Mode]Average [Length]1
[Route Correct] [If]"score >= 3"
[Segment]
[Block]
正解！
[Wait]1
[/Route]
[Route Retry]
[Segment]
[Block]
もう一回。
[Wait]1
[/Route]
[/Group]
```

Groupの終了時に音を消す秒数は、たとえば `[Group Answer] [Mode]Average [Length]1 [BGMFadeOut]1.5 [AmbientFadeOut]0` と書きます。各タグを省略すると2秒、0なら即停止です。初期値のタグは保存時に省略します。

FunctionはBook.jsonの `sections[].segments[ID].on_start` と `on_end` に実行順の配列で保存します。Set Next Segmentの `segment_id` と `fallback` はSegment ID、`jump_priority` は真偽値です。空のリストは省略します。選択済みRoute、仮の乱数、変数、入力待ちの途中状態は作品ファイルに含めません。

## TXTの記法

次の例では、[プリン争奪戦](../Examples/BookDemo.tscn)（Codex作）のウィンドウ `Main` とキャラクター `eiko` を使う。

```text
****************************************
[Segment a7c49e12b06d8f35]
****************************************
[Block f83a0d9c4271b6e2]
[エーコ]
[W Main] [WI]0.3 [WT]Linear
こんにちは。
今日はいい天気ですね。
[/W] [FI]0.4 [FT]Linear
[Bg]Bg/genkan.png [BD]0.8
[O Eiko] [Type]Ch [CID]eiko [Base]eiko [Ex]eiko_yeah [Ac]"[clear]" [L]1 [X]-120 [Y]200 [S]0.5
[Wait]2.0
```

- 基本構造は`Segment`→`Block`。[分岐](Interaction.md)がある場合はGroupとRouteでSegment列を囲む。順序はTXTの記述順。名前はSegment1、Block1から振り直す。Section名・経路はBook.jsonで管理する。
- Segment設定は所属Section内のSegment IDで照合し、Block詳細はBook全体のBlock IDで照合する。別Sectionへ移動したSegmentには移動先の設定を使い、同じIDのBlockには元の詳細を引き継ぐ。
- `[Segment]`／`[Block]`のIDを省略するとランダムIDを発行し、次回保存でTXTへ反映する。同じIDが2つあれば、先に出てくる方がそのIDを保ち、後の方に新しいIDを発行する。後の方は、元のIDの詳細設定を写して始まる。翻訳と、IDを指す移動先は、先の方につながったままになる。音声のSync Block Headは各Segment内で対応するBlockを指す。Segmentごと複製した場合は複製先、同じSegment内でBlockだけを複製した場合は先のBlockに同期する。SectionのIDは、SegmentとBlockより先に決める。GodotのSceneツリーで複製したノードも、再生か保存のときに同じ規則で分ける。キャラクターIDなど、作者が付けるIDの重複はエラー。
- `W`と`O`のラベル、解決後のLayerはBlock内で一意。改名は安定IDで追跡せず、「Block ID＋ラベル」で詳細設定と対応させる。外部でラベルを変えても元のラベルの詳細は引き継がれない。Main Textの新しいラベルはWindows.jsonにも登録する。
- 話者指定は、同じBlock内の後続Wへ適用する。Wの`[Speaker]`で個別指定も可能。次のBlockでは空の話者へ戻る。
- W本文の改行・空行・先頭末尾の空白を保持する。本文中で行頭に`[/W]`を書きたい場合は`\[/W]`、行頭のバックスラッシュは`\\`とする。本文中の他のタグ風文字列はそのまま書ける。[変数と上付き文字](Block.md#変数と上付き文字)も書いたまま保存する。行頭で`\{score}`と書くときだけ`\\{score}`とする。
- ラベル・パス・値に空白、括弧、引用符、改行を含む場合はJSON文字列形式で引用する。たとえば`[O "画像 [A]"]`、`[Text]"一行目\n二行目"`。
- 保存時は先頭を含む各Segmentと各Blockの直前に、`*` 40個の区切り線を1行ずつ出力する。読み込み時は区切り線を省略できる。W本文外の空行と区切り線は無視する。未知のプロパティタグ、閉じ忘れ、不正な数値、欠落アセットはエラーとしてファイル名・行番号を表示する。

### 読み込み時に本文だけを追記する

次の例は既存のSectionのTXT末尾に追記できる。自動再生で台詞を読めるよう、各BlockにWaitを付けている。

```text
[Segment]
[Block]
[シキネ]
ねえ、何を書いてるの？
[Wait]2.0

[Block]
[スウ]
……ひみつ。
[Wait]1.5

[Block]
誰かに聞いてみようかな？
[Wait]2.0
```

1. 外部エディタで保存し、Inspectorの **Reload TXT** でBook全体を読み込む。話者を省略したBlockは地の文になる。
2. **Save TXT** で通常形式に揃える。SegmentとBlockのID、話者（地の文は `[""]`）、`[W ウィンドウ名]` と `[/W]`、Bg、詳細JSONを既存のBlockと同じ規則で出力する。簡易記法を区別するフラグは保存しない。

同じSection内で直近の `[W ...]` の名前を使い、登録済みの静的設定を適用する。まだ指定がなければ `Main`、登録が別名の1件だけならその名前を使う。候補がなくても標準の `Main`（Layer 20）で作成できる。明示した未登録名はエラーになる。

連続する本文は次のタグ、区切り線、ファイル末尾までを1つのMain Textにまとめる。本文中の改行と空行は残し、前後の空行は除く。行頭に `[` を置く本文や、複数のウィンドウを使うBlockには通常の `[W ...]` と `[/W]` を使う。

新規Blockには前のBg、キャラ、話者、演出、Waitを引き継がない。演出もWaitもなければ再生時間は0秒になる。自動再生で読む時間を取るには本文の次の行に `[Wait]2.0` などを追加するか、読込後にInspectorでWaitを設定する。

## Wait

前のBlockの文に[続けて表示](Block.md#文字送りと追記)するには、ウィンドウの行に `[W Main] [Append]SameLine` または `[Append]NewLine` と書く。省略すると続けない。

Blockの末尾に1.5秒の間を取る場合は、本文の外に `[Wait]1.5` と書く。1つのBlockで1回まで、非負の秒数で0.01秒単位。省略時は0で、0なら書き出さない。以前の `[Wait]1.5 [Click]true` は廃止し、読み込むとエラーになる。

Block内の間は各objの `[T]` で開始時刻を指定する。オレンジの帯は開始時刻と演出時間から自動計算する。

## 対応タグ

| 対象 | タグと意味 |
| --- | --- |
| 構造 | `Segment`、`Block` で区切り、`Wait` で末尾の保持秒数、続く `Click` でクリック待ちを指定 |
| 本文 | `W` と `/W` で囲む。`Speaker` で個別に話者を指定 |
| オブジェクト | `O` に名前、`Type` に Ch / Img / Video / Text / General を指定 |
| 配置 | `T` 開始秒、`L` レイヤー、`X`・`Y` 位置、`S` 拡大率、`R` 回転、`FH`・`FV` 反転、`OP` 不透明度（0～100、省略時は100） |
| Fade | `FI` 表示または `FO` 非表示の所要秒数、`FT` 補間 |
| Slide | `SL` 秒数、`ST` 補間、`SX`・`SY` 開始位置、`SS` 開始倍率、`SR` 開始角度 |
| Quake | `QX`・`QY` 秒数、`QGX`・`QGY` 振幅、`QFX`・`QFY` 周波数、`QD` 減衰、`QJ` Jitter、`QJA` Jitterの倍率 |
| Window Fade | W開始行に `WI` 表示または `WO` 非表示の所要秒数、`WT` 補間 |
| Character | `CID` キャラクターID、`Base` 立ち絵、`Ex` 表情、`Ac` 追加パーツ |
| Image・Sub Text | `Img` 画像、`Text` 文字列、`Font` フォント、`FS` サイズ、`FC` 色 |
| [Video](Block.md#video) | `Video` 動画、`Mute` 動画の消音（省略時はfalse）、`Skip` [飛ばせるか](Block.md#動画を飛ばす)を `true` か条件の式で指定（省略時は飛ばせない） |
| General | `Scene` 表示するシーン、`CW`・`CH` 描画範囲の幅と高さ |
| 背景 | `Bg` 画像、`BM` マスク、`BMC` チャンネル、`BD` 秒数、`BS` 境界のぼかし |

FT／ST／WTは`Linear`、`EaseIn`、`EaseOut`、`EaseInOut`。Boolは`true`／`false`。FCはHTML色または引用したRGBA配列。書き出しでは色精度を保持するためRGBA配列を使用する。

動画の配置は `Direction/Blocks.json` の各Videoに `video_fit`、`video_bars`、`video_bars_color` として保存します。既定のStretch、Transparent、黒は省略します。

`[O Intro] [Type]Video [L]0 [T]0.3 [Video]Motion [Mute]true` は、`Assets/Video/Motion.ogv` を0.3秒後から消音で再生します。WebMとMP4は `[Video]Motion.webm`、`[Video]MotionAudio.mp4` のように拡張子まで書きます。Videoの短い名前は拡張子を省略すると `.ogv` を補います。再生時間は素材から読み取ります。

条件で飛ばせる動画は `[Skip]song_seen` や `[Skip]"count > 0"` と書きます。

外部アセットは`Bg/genkan.png`のように`Assets`から見た場所で書き出す。以前の`res://Resources/…`も読み込める。フォルダを省いた短い名前は、Bgなら`Assets/Bg`、Imgなら`Assets/Img`を基準とし、拡張子を省略した画像名には`.png`を補う。シーン内に埋め込んだ画像Resource等は`@detail`として、JSON側のデータを参照する。

## デフォルトと詳細設定

Book内でMain Textの`Name`を入力し、`Set Current as Defaults`で登録する。同じ名前があれば、更新する他のMain Textの件数を確認してから確定する。旧デフォルトと同じ値の項目が更新され、個別の変更は残る。Book全体の`Save TXT`でWindows.jsonへ保存する。

`Window Name`の`Apply…`から名前を選ぶと、保存した静的設定を現在のMain Textに適用する。同じ名前を選び直すと個別変更をデフォルトに戻せる。別名を選ぶとobjのNameと、そのBlock内で旧名を指定していたUI Controlsの同期先も変わる。名前やLayerが他のobjと重なる場合は適用を中止する。登録・呼び出しはUndo／Redoに対応する。

Main Textの静的デフォルトはWindows.jsonでウィンドウ名別に保持する。初回書き出し時は、各名前の最初のMain Textから現在の見た目を採用する。動的演出、本文、話者、Offsetをデフォルトに含めない。同名ウィンドウの差分はTXTまたはBlocks.jsonへ保存する。Layerはデフォルトの一部。

Fade／Slide／Quake／Window Fadeの有効化はTXTが正本。対応する開始・時間タグを削除すれば無効になり、Blocks.jsonの古いEnabled値で復活しない。無効な演出のInspector設定値は詳細JSONに保持する。

Character Settingsは保存時点の設定をJSONへ格納する。読み戻し後はBookの`Character Database`を使用し、Character Settingsパネル・キャラ選択もこのBookのデータを編集する。プロジェクト共通の`Runtime/Godot/Character/CharacterSettings.tres`は自動上書きしない。Book固有の設定がない場合は共通設定を使う。キャラ素材はラベルが一致し、[条件](Block.md#素材を条件で変える)が空欄か、今の変数で成り立つ最初の行を採用する。該当行がない場合はそのパーツを非表示にする。

## 読み込みの制約

外部編集との自動マージには対応していません。独自のResource型を保存できない場合は、外部アセットとして参照してください。

[互換性](CorePortingLog.md) · [Bookの構造](core/CoreBookManifest.md) · [台本の解析と合成](core/CoreScenario.md)
