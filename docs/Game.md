# ゲームの画面とブックマーク

`NovelicaGame` は、一つ以上のBookを、起動画面、タイトル、コンフィグ、ブックマークのあるゲームにまとめるノードです。

BookをF6で単独再生することもできます。

## 画面を作る

画面の種類と移り方は決まっていて、使う画面、文字、背景、曲、デザインを選びます。選んだ内容は `Assets` に保存され、ほかのランタイムでも使える形になります。枠の配置では足りないときは、[部品を自由に置けます](#部品を自由に置く)。

見本の[GameDemo](../Examples/GameDemo.tscn)をF6で再生すると、保存と再開まで一通り試せます。

1. [GameDemo.tscn](../Examples/GameDemo.tscn) を選び、Inspectorの **Edit Screens** を押します。`Designs/GameDemo.tscn` が開きます。
2. **Book List** に `NovelicaBookEntry` を加え、Bookのシーン、題名、説明、絵を設定します。
3. **Show Screen** で画面を切り替え、2D画面で見た目を確かめながら、下の画面ごとの項目を変えます。
4. シーンを保存すると `Assets/UI/GameDemo/GameDemo.json` に書き込まれます。GameDemoを再生して確かめます。

- **Used** をオフにした画面は出ません。その画面へ行くボタンも消えます。
- **Buttons** と **Items** は、並べ替え、削除、文字の変更ができます。1行に `Load | 続きから遊ぶ` のように書きます。名前だけなら標準の文字です。
- タイトルの **Press Twice** をオンにすると、一度目の押下で選び、二度目で決まります。**Icons** の絵の一つが、選んだボタンの横に出ます。**Select Sound** は一度目の音です。
- **Design** は画面の枠、**List Design** は中の一覧の番号です。見た目そのものは **Edit Shared Design** から[デザインを編集](UI.md#デザインを編集する)します。タイトルとメニューは `Menu`、ほかの画面の枠は `Screen`、コンフィグの中身は `Settings` です。
- 自分のゲームは、次の[最初に開くゲーム](#最初に開くゲーム)を変えて作ります。ゲームを別に増やすときは、`NovelicaProject.tscn` と画面のデータのJSONをそれぞれ複製し、**Screens File** に複製したJSONを選び、**Save Folder** を変えます。訳はJSONと同じ場所の `Translations` に入るので、JSONはゲームごとに別のフォルダに置きます。`Designs` のシーンはJSONのファイル名で作られるので、ファイル名も変えてください。
- 間違いがあると、2D画面に理由が出て保存されません。

### 部品を自由に置く

題名やボタンの位置を自分で決める画面にします。タイトル、メニュー、話の選択、ロード、セーブ、コンフィグ、読み込み中と、すべてのページで使えます。

1. `Screens.tscn` の **Show Screen** で画面を選び、**Free Layout** をオンにします。今の題名とボタンに近い部品が並びます。
2. **Open Layout** を押します。`Designs/Layouts/` にその画面のシーンが作られて開きます。
3. 部品を動かしたり、足したりします。使う部品は[窓とボタンを作る](UI.md#窓とボタンを作る)と同じです。文字はLabel、絵はTextureRectを置きます。
4. シーンを保存すると、画面のデータに書き込まれます。データに書けない部品があると、名前を出して保存しません。

- **Free Layout** をオフにすると、元の枠に戻ります。シーンを開いている間にもう一度オンにすれば、置いた部品も戻ります。オフのまま保存して閉じると、部品はデータから消えます。
- **Over** をオンにした画面は、下の画面や物語に重ねて出ます。半透明の背景と組み合わせます。
- 文字をゆっくり出したり、明滅させたりするには、`NovelicaEffect` を置いて、その下に部品を入れます。
- ボタンの **Steps** の **New Game** には、曲を小さくする **Music Fade** と、暗転の長さの **Transition** があります。
- 翻訳は、枠の画面と同じく画面の訳に入ります。

### 最初に開くゲーム

F5を押したときと、書き出したアプリを起動したときは、[NovelicaProject.tscn](../NovelicaProject.tscn) が開きます。**話を選ぶ** に「スウかわいい」、「放課後の行き先」、「消えたお弁当」が並びます。

画面のデータは `Assets/UI/Screens.json` にあります。`NovelicaProject.tscn` の **Edit Screens** で `Designs/Screens.tscn` を開き、Bookの一覧、題名、タイトルの曲（**Title** の **Music**）などを変えます。GameDemoとはデータも保存先も別なので、片方を変えてももう片方は変わりません。物語のFunctionで画面の名前を選ぶときの候補は、このファイルから出ます。

### 画面の大きさに合わせる

ゲームは1920×1080を基準に作り、窓の大きさに合わせて全体を拡大縮小します。縦横比が違う画面での見せ方は、画面を編集するシーンの **Display** の **Fit** で選びます。ゲーム全体で一つの設定です。

| Fit | 縦横比が違う画面での見え方 |
| --- | --- |
| **Contain**（初期値） | 比率を保って全体を収める。余った所は帯になる |
| **Cover** | 比率を保って画面を埋める。はみ出した絵の端は切れるが、本文とボタンは画面の中に残る |
| **Stretch** | 比率を保たず、画面いっぱいに引き伸ばす |
| **Responsive** | 背景を画面の端まで広げ、本文とボタンも画面の形に合わせて置き直す |

| 項目 | 内容 |
| --- | --- |
| UI Scale | 物語に重ねる本文のウィンドウ、UI、メニューボタンの表示倍率。50〜200%。絵と、メニューやコンフィグなどの画面の大きさは変わらない |
| Narrowest、Widest | Responsiveで合わせる縦横比の範囲。初期値は4:3から12:5。外側は帯になる |
| Bars、Bars Image | 帯の色と画像。ContainとResponsiveで使う |
| Min Window | 窓をこれより小さくできない大きさ |

- 倍率を上げると部品どうしが重なる場合は、重ならない大きさまで自動で抑えます。
- 読む人に倍率を選ばせるには、**Config** の **Items** に `UIScale` を加えます。80〜130%で、作者の倍率に掛けます。書かなければ出ません。
- **Show Shape** で、16:9、16:10、4:3、21:9の見え方を確かめられます。Blockを編集しているときは、2D画面の上の **Screen: …** で同じように切り替えます。このときUILayerの部品は動きません。どちらも作品には保存されません。
- 部品を画面のどこから測るかと、重なりの順は、[デザイン](UI.md#位置の基準と重なりの順)で決めます。本文のウィンドウはMain Textの[Position From](Block.md#main-text)です。
- 画面と比率の違う背景画像を切るか収めるかは、Bookの[Bg Fit](Block.md#bg)で別に決めます。
- 縦長の画面とスマートフォンの切り欠きには対応していません。

### ギャラリー、図鑑、ページ

- **ギャラリー**　**Gallery** の **Items** に項目を加え、絵と文字を設定します。押すと絵を全画面で見せます。別の絵を見せるときは **Image** に設定し、ページや図鑑を開くときは **On Press** を **Open Screen** に、外部のページを開くときは **Open Link** にします。
- **図鑑**　**Encyclopedia** の **Entries** に、名前、分類、絵、文章を加えます。同じ分類の項目は続けて並べます。
- **ページ**　**Page List** に加え、**Name** に開くための名前、**Title** に題名を書きます。文章の間に絵を置くときは **Parts** を使います。タイトルにボタンが並ぶので、位置を変えるときは **Title** の **Buttons** を並べ替えます。物語の後に見せるページは、**Game** の **Ending Page** で選びます。
- **解放の条件**　ギャラリーと図鑑の項目の **Condition** に、[Save In](Variables.md#変数の一覧)がSharedの変数を使った式を書きます。真になるまでの見え方は **While Locked** で決めます。編集用のシーンでは、すべて解放した状態で表示します。
- **物語から開く**　Segmentの **On End** に[Open Screen](Interaction.md#segmentのfunction)を加え、開く画面を選びます。

GameDemoでは「消えたお弁当」を最後まで読むと、玄関の項目が解放されて図鑑が開き、その後にスタッフのページが出ます。

長いページは、ホイールのほか、上下のキーと右スティックでも動かせます。

使える画面と項目は[UIの仕様](UiSpec.md#ゲームの画面)にあります。

### 話を並べる

Bookは[一作品をまとめる単位](Book.md)です。章はBookを増やさず、一つのBookの中に[Section](Section.md#章を構成する)として作ります。**Book List** に二つ以上並べるのは、短編集のように、互いに独立した作品を一つのアプリにまとめる場合です。

Bookが一つなら、起動画面を出している間に裏で読み込みます。二つ以上なら、選んだBookだけを読み込みます。

Bookが一つだけのゲームでは、**Books** の **Used** をオフにすると、タイトルから選ぶ画面を挟まずに始められます。

## 画面

| 名前 | 内容 |
| --- | --- |
| Startup | ページを順に表示して、タイトルへ進む。クリックで次に進める |
| Title | 話を選ぶ（Booksを開く）、つづきから（Loadを開く）、コンフィグ、終了 |
| Books | Bookの一覧。押した作品を最初から始める |
| Menu | 再生中に開く画面。続ける、セーブ、ロード、コンフィグ、タイトルへ。Esc、右クリック、左上の **メニュー** で開く |
| Config | 音量、文字の速さ、再生の速さ、言語、本文の揺れ、全画面。[文字とボタンの大きさ](#画面の大きさに合わせる)も加えられる |
| Save | 保存だけを行う。枠を押すと保存し、使用中の枠なら上書きを確認する |
| Load | 読み込みだけを行う。タイトルから開いたときは、**データを削除する** で削除モードに切り替えられる |
| Story Buttons | 再生中、ほかの画面がない間だけ重ねて表示する |
| Loading | Bookの読み込みが間に合わないときに表示する |

- 再生中に画面を開くと物語が一時停止し、閉じると続きから進みます。BGMとAmbientは流れ続けます。
- 画面の **Music** には曲を設定できます。その画面から開いた別の画面でも鳴り続け、物語が始まると消えます。再生中に開く画面にも曲を設定した場合は、その間だけ物語のBGMとAmbientを止めます。
- 物語が終わるとタイトルへ移ります。**Game** の **Ending Page** を選ぶと、先にそのページを見せます。

画面の文字は、台詞と同じようにCSVで翻訳します。手順は[ゲームの画面を翻訳する](Translation.md#ゲームの画面を翻訳する)を参照してください。

### 絵だけを見る

左上の **隠す** を押すと、本文のウィンドウ、UI、メニューが消え、背景とキャラクターだけになります。クリックか右クリック、キー、ゲームパッドのボタンで元に戻ります。このときは次の文へ進まず、メニューも開きません。

- 隠している間は物語が止まり、BGMとAmbientは流れ続けます。先に一時停止していた場合は、戻しても止まったままです。
- Sub TextとGeneralのシーンは絵の一部として残ります。
- ShiftやCommandと組み合わせたキーでは戻らないので、画面を撮影できます。
- 部品は `NovelicaHideButton` です。BookのUILayerの `Root` 以下にも置けます。

### 条件で選べるようにする

一つ目の作品を読み終えたら二つ目を選べる、という形は次のように作ります。

1. 一つ目のBookに、Boolの変数 `cleared_first` を **Save In** がSharedで追加します。
2. そのBookの最後のSegmentで、**On End** にUpdate Variableを追加し、`cleared_first` を `true` にします。
3. 画面を編集するシーンの **Book List** で、二つ目の `NovelicaBookEntry` の **Condition** に `cleared_first` と書きます。

選べない間の見え方は **While Locked** で決めます。`Disabled` は暗く表示し、`Hidden` は一覧から外します。**Locked Description** に書いた文は、選べない間だけ説明の代わりに出ます。Conditionで使えるのは[Shared](Variables.md#変数の一覧)の変数だけです。値のない変数はfalseとして扱います。条件は一覧から始めるときだけに働き、保存済みのデータの読み込みは妨げません。

## ブックマーク

| 場面 | 再開する位置 |
| --- | --- |
| 自動で進むSegment | Segmentの先頭 |
| [クリックで読み進める](Segment.md#クリックで読み進める)Segment | 読んでいたBlockの先頭 |

- 変数、選んだ答え、通った分岐、流れていたBGMとAmbient、UIの表示も戻ります。読み込む前と同じBookの同じ曲なら、途切れずそのまま流れます。それ以外は、その場面での予定の位置から鳴ります。
- 入力を待っている間に保存した場合も、上の位置に戻ります。自動で進むSegmentでは、その前の台詞から見直します。
- **複数のBook**：どのBookの場面かも記録し、読み込むとそのBookを開きます。Bookが二つ以上あれば、一覧に題名も出ます。Bookのシーンを移動しても、**Books** に残っていれば見つけます。
- **自動保存**：SegmentかクリックのBlockが変わるたびに、専用の一枠へ上書きします。この枠は全部のBookで共通です。最初から始めた直後の場面では、前回の自動保存を消しません。物語を最後まで読むと消えます。
- **つづきから**：一覧から選んで再開します。
- **削除**：タイトルから開いた一覧だけで行えます。削除モードでは枠が赤くなり、押した枠を確認してから消します。Escか右クリック、または画面を閉じると終わります。物語の途中では削除できません。
- 場面はIDで探します。台詞を直しても読み込めます。Blockが消えていれば同じ順番のBlock、Segmentが消えていればそのSectionの先頭から始めます。Sectionが消えていると読み込めません。
- 残らないもの：Blockの途中の位置、Generalのシーンやゲームのスクリプトが持つ状態。

変数は[Save In](Variables.md#変数の一覧)で保存先が決まります。**System** の変数は、古いブックマークを読み込んでも戻りません。どちらの変数もBookごとに別で、同じ名前でもほかのBookには引き継ぎません。Bookをまたいで使う値は **Shared** にします。同じBookの中なら、Sectionが変わっても残ります。

## 保存場所

`user://novelica/` に保存します。場所は **Save Folder** で変えられます。同じプロジェクトに複数のゲームがあるときは、別々の場所にしてください。

| ファイル | 内容 |
| --- | --- |
| `settings.json` | [プレイヤーの設定](Settings.md) |
| `system.json` | Systemの変数 |
| `bookmarks/<番号>.json`、`.jpg` | ブックマークと画像。`auto` は自動保存 |

Godotの **Project → Open User Data Folder** で開けます。フォルダを消すと、初めて遊ぶ状態に戻ります。壊れたファイルは読み飛ばします。

## 書き出す

1. Project SettingsのMain Sceneに、ゲームのシーンを指定します。
2. **Project → Export** で環境を選びます。初めてのときは、案内に従ってExport Templatesを入れます。macOSの設定は `export_presets.cfg` に入っているので、配布する前に **Bundle Identifier** を自分の作品の名前に変えてください。ほかの環境は **Add…** で追加します。
3. **Resources** は初期値の `Export all resources` のままで動きます。
4. **Export Project…** を押します。macOSでは `build/NOVELICA.app` にできます。`build/` はGitの対象外です。
5. 書き出したゲームで、起動、保存と再開、動画を確かめます。

- Macのアプリには、Project Settingsの **Rendering → Textures → VRAM Compression → Import ETC2 ASTC** が必要です。このプロジェクトでは有効にしてあります。
- 台本はBookのシーンに入っています。書き出したゲームは `Assets/Books/` の台本などの編集用ファイルを読みません。
- MP4は、書き出したファイルの中から直接には再生できません。初めて使うSectionに入るときに `user://video_cache/` へ取り出し、次からはそれを使います。その分の空き容量が要ります。大きな動画では、最初の一度だけ待ち時間が出ることがあります。OGVは取り出さずに再生します。
- ゲームを更新して動画が変わると、古い取り出し分は入れ替わります。

## スクリプトから使う

Bookは物語を始めるときに作られ、タイトルへ戻ると消えます。Bookに触れるスクリプトは `story_ready` で受け取ってください。

```gdscript
@onready var game: NovelicaGame = $".."

func _ready() -> void:
	game.story_ready.connect(func(book): book.game_message.connect(_on_message))
```

| 窓口 | 働き |
| --- | --- |
| `new_game(Book)`、`continue_game()`、`load_bookmark(枠)` | 物語を始める。Bookは `books` の要素で指定し、省略すると先頭 |
| `save_bookmark(枠)` | 今の場面を保存する。画面を開いている間に使う |
| `open_screen(名前)`、`back()`、`show_title()` | 画面を移る |
| `ask(質問, 処理)`、`say(文)` | 確認か、お知らせの窓を出す |
| `book` | 再生中のBook。タイトルではnull。`book.hide_interface()` と `book.show_interface()` で本文とUIを隠す、戻す |
| `shared` | [Shared](Variables.md#変数の一覧)の変数の辞書。読み取り用 |
| シグナル `story_ready(book)`、`story_ended`、`screen_changed(名前)` | 開始の直前、最後まで読んだとき、画面が変わったとき |

独自のセーブ画面を作るときは、Bookを直接使えます。`capture_bookmark()` はJSONに保存できる辞書を返し、`restore_bookmark(辞書)` はそこから再生します。読めなければfalseを返し、理由を `last_error` に残して、再生中の物語には触れません。ファイルに書くときは、`JSON.stringify(辞書, "", false, true)` のように、並び順と小数の精度を保ってください。

## 完全カスタマイズ

**推奨しない作り方です。** Godotのノードで、独自の画面を一から作れます。その画面は `Assets` に入らないので、ほかのランタイムでは出ません。ひな形はなく、今後の画面の機能は[画面を作る](#画面を作る)の方法にだけ加えます。まず、デザインの編集と、[部品を自由に置く](#部品を自由に置く)方法で足りないかを確かめてください。

- `NovelicaGame` の直下に `NovelicaScreen` を置くと、一つの画面になります。ノード名が画面の名前です。ボタンの **Screen** に同じ名前を書いて開きます。
- **Screens File** を設定したゲームでは、同じ名前の画面だけが入れ替わり、残りは用意された画面のままです。
- **Role** を `Story` にした画面は、再生中、ほかの画面がない間だけ重ねて表示します。
- **Screens File** を空にすると、すべての画面を自分で作ります。Bookの一覧、最初とタイトルとメニューの画面名、物語の後の **Ending Screen**、暗転の長さは、`NovelicaGame` のInspectorで設定します。
- 画面の文字には、Godot標準の翻訳（Project SettingsのLocalization）を使います。

### 画面の部品

| ノード | 役割 |
| --- | --- |
| `NovelicaMenuButton` | **Action** で動作を選ぶ。New Game、Continue、Open Screen、Back、Title、Delete Mode、Reset Settings、Quit。**Question** を書くと確認してから動く。New Gameは先頭のBookを始める。**Needs Bookmark** をオンにすると、データがない間は押せない |
| `NovelicaVolumeSlider` | 全体か、種類ごとの音量 |
| `NovelicaSettingToggle` | 全画面か、[演出の上書き](Settings.md#演出の上書き)のオン／オフ |
| `NovelicaLanguageButtons` | 言語。1行に `English \| en` のように書く。空欄は元の言語 |
| `NovelicaBookList` | Bookの一覧。ルートの **Books** の順に並ぶ。**Columns** で列数、**Picture Height** で絵の高さを変える |
| `NovelicaBookmarkList` | ブックマークの一覧。**Mode** で保存用（Save）か読み込み用（Load）かを選び、**Slots** で数、**Columns** で列数を変える |
| `NovelicaSlides` | 子を順に見せる |

[文字速度と再生速度のスライダー](UI.md#再生の操作部品)も使えます。見た目と並べ方は[入力部品](UI.md#入力部品uiキット)と同じく[編集用のシーン](UI.md#デザインを編集する)で変えます。確認の窓のデザインは **Dialog Design** で選びます。Themeを使うなら、一覧の枠には `BookmarkCard`、Bookの題名には `BookTitle`、削除モードの枠には `BookmarkDeleteCard`、枠の文字には `BookmarkLabel`、確認の窓には `GameDialog` を使います。キーボードとゲームパッドでは、矢印で最初の項目を選びます。

`NovelicaMenuButton` は、BookのUILayerにも置けます。Bookを単独で再生したときは表示されません。
