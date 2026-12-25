# ゲームの画面とブックマーク

`NovelicaGame` は、一つ以上のBookを、起動画面、タイトル、コンフィグ、ブックマークのあるゲームにまとめるノードです。[Templates/Game.tscn](../Templates/Game.tscn) に一式が入っています。[BookmarkDemo](../Examples/BookmarkDemo.tscn) をF6で再生すると、保存と再開まで試せます。

BookをF6で単独再生する方法はこれまでと変わりません。

## 自分の作品で使う

1. `Templates/Game.tscn` をFileSystemで複製して開きます。
2. ルートの **Books** に `NovelicaBookEntry` を一つ加え、次の項目を設定します。
   - **Book Scene**：Bookのシーン
   - **Title**、**Description**、**Picture**：「話を選ぶ」画面に出す題名、説明、絵
3. 各画面の絵、文字、配置を作品に合わせて変えます。画面はSceneツリーの目のアイコンで切り替えて編集します。実行時の表示は自動で決まります。
4. 書き出すゲームでは、Project SettingsのMain Sceneにこのシーンを指定します。

Bookは[一作品をまとめる単位](Book.md)です。第1話、第2話や章は、Bookを分けずに[Section](Section.md)で分けてください。**Books** に二つ以上並べるのは、短編集のように、互いに独立した作品を一つのアプリにまとめる場合です。

Bookが一つなら、起動画面を出している間に裏で読み込みます。二つ以上なら、選んだBookだけを読み込みます。

Bookが一つだけのゲームでは、タイトルの「話を選ぶ」ボタンの **Text** を「はじめから」、**Action** を `New Game` に変えると、選ぶ画面を挟まずに始められます。

## 画面

ルートの直下に置いた `NovelicaScreen` が一つの画面です。ノード名が画面の名前になります。

| 名前 | 内容 |
| --- | --- |
| Startup | `NovelicaSlides` の子を順に表示して、タイトルへ進む。クリックで次に進める |
| Title | 話を選ぶ（Booksを開く）、つづきから（Loadを開く）、コンフィグ、終了 |
| Books | Bookの一覧。押した作品を最初から始める |
| Menu | 再生中に開く画面。続ける、セーブ、ロード、コンフィグ、タイトルへ。Esc、右クリック、左上の **メニュー** で開く |
| Config | 音量、文字の速さ、再生の速さ、言語、本文の揺れ、全画面 |
| Save | 保存だけを行う。枠を押すと保存し、使用中の枠なら上書きを確認する |
| Load | 読み込みだけを行う。タイトルから開いたときは、**データを削除する** で削除モードに切り替えられる |
| StoryButtons | **Role** が `Story` の画面。再生中、ほかの画面がない間だけ重ねて表示する |
| Loading | Bookの読み込みが間に合わないときに表示する |

- 再生中に画面を開くと物語が一時停止し、閉じると続きから進みます。BGMとAmbientは流れ続けます。
- 画面を追加するには、`NovelicaScreen` を作って名前を付け、ボタンの **Screen** に同じ名前を書きます。
- 画面の **Music** には曲を設定できます。その画面から開いた別の画面でも鳴り続け、物語が始まると消えます。再生中に開く画面にも曲を設定した場合は、その間だけ物語のBGMとAmbientを止めます。
- 物語が終わると **Ending Screen** の画面へ移ります。スタッフロールなどに変えられます。
- 最初、タイトル、メニューの画面名と、暗転の長さはルートのInspectorで変えられます。

### 絵だけを見る

左上の **隠す** を押すと、本文のウィンドウ、UI、メニューが消え、背景とキャラクターだけになります。クリックか右クリック、キー、ゲームパッドのボタンで元に戻ります。このときは次の文へ進まず、メニューも開きません。

- 隠している間は物語が止まり、BGMとAmbientは流れ続けます。先に一時停止していた場合は、戻しても止まったままです。
- Sub TextとGeneralのシーンは絵の一部として残ります。
- ShiftやCommandと組み合わせたキーでは戻らないので、画面を撮影できます。
- 部品は `NovelicaHideButton` です。既存のゲームでは、`StoryButtons` か、BookのUILayerの `Root` 以下に置いてください。

### 条件で選べるようにする

一つ目の作品を読み終えたら二つ目を選べる、という形は次のように作ります。

1. 一つ目のBookに、Boolの変数 `cleared_first` を **Save In** がSharedで追加します。
2. そのBookの最後のSegmentで、**On End** にUpdate Variableを追加し、`cleared_first` を `true` にします。
3. ゲームのルートで、二つ目の `NovelicaBookEntry` の **Condition** に `cleared_first` と書きます。

選べない間の見え方は **While Locked** で決めます。`Disabled` は暗く表示し、`Hidden` は一覧から外します。**Locked Description** に書いた文は、選べない間だけ説明の代わりに出ます。Conditionで使えるのは[Shared](Variables.md#変数の一覧)の変数だけです。値のない変数はfalseとして扱います。条件は一覧から始めるときだけに働き、保存済みのデータの読み込みは妨げません。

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

[文字速度と再生速度のスライダー](UI.md#再生の操作部品)も使えます。見た目には[入力部品](UI.md#入力部品uiキット)と同じThemeを使い、一覧の枠には `BookmarkCard`、Bookの題名には `BookTitle`、削除モードの枠には `BookmarkDeleteCard`、枠の文字には `BookmarkLabel`、確認の窓には `GameDialog` を使います。キーボードとゲームパッドでは、矢印で最初の項目を選びます。

`NovelicaMenuButton` は、BookのUILayerにも置けます。Bookを単独で再生したときは表示されません。

画面の文字はGodot標準の翻訳を使います。Project SettingsのLocalizationに訳を登録し、**Fallback** を元の言語にしてください。台詞の訳は[翻訳](Translation.md)で管理します。

## ブックマーク

| 場面 | 再開する位置 |
| --- | --- |
| 自動で進むSegment | Segmentの先頭 |
| [クリックで読み進める](Segment.md#クリックで読み進める)Segment | 読んでいたBlockの先頭 |

- 変数、選んだ答え、通った分岐、流れていたBGMとAmbient、UIの表示も戻ります。読み込む前と同じBookの同じ曲なら、途切れずそのまま流れます。それ以外は、その場面での予定の位置から鳴ります。
- 入力を待っている間に保存した場合も、上の位置に戻ります。自動で進むSegmentでは、その前の台詞から見直します。
- **複数のBook**：どのBookの場面かも記録し、読み込むとそのBookを開きます。Bookが二つ以上あれば、一覧に題名も出ます。Bookのシーンを移動しても、**Books** に残っていれば見つけます。
- **自動保存**：SegmentかクリックのBlockが変わるたびに、専用の一枠へ上書きします。この枠は全部のBookで共通です。最初から始めた直後の場面では、前回の自動保存を消しません。物語を最後まで読むと消えます。
- **つづきから**：一覧から選んで再開します。一覧を開かずに最も新しいデータから始めるには、ボタンの **Action** を `Continue` にします。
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
- 台本はBookのシーンに入っています。書き出したゲームは `Books/` の台本などの編集用ファイルを読みません。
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
