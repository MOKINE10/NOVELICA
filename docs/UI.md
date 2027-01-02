# UIとシークバー

## NovelicaUI

Book直下の`UI`（`NovelicaUI`、CanvasLayer、layer 128）に、物語の上に重ねるUIを置く。タイトルやメニューなど、アプリの画面は[NovelicaScreen](Game.md)で作る。通常のobjのLayerやSubViewport合成より上に描画する。`Root`以下へGodotのButton、Control、Containerなどを追加できる。Section切り替えでもUIノードは作り直さない。

`Templates/Book.tscn`と`Examples/BookDemo.tscn`には編集可能なUIツリーを含む。既存BookにUIがない場合も自動生成する。`Runtime/Godot/UI/UILayer.tscn`はUIの基本構成。

## UIの状態をどう決めるか

作者が決めるのは、**最初に見せるもの、物語のどこで変えるか、読者の操作にどう応じるか**です。シークとブックマークのために、同じ画面を別に用意する必要はありません。

| 仕組み | 何を管理するか | 何のためか |
| --- | --- | --- |
| Is Shown | 部品ごとの初期表示。開閉できる部品では `start_open` に対応します | 作者が決めた画面で作品を始める |
| エディタの目のアイコン | 編集中の見え方。プレビュー前に控え、終了後に戻します | ゲームでは閉じておく窓を、開いたまま編集する |
| UI Controls | 各Blockが指示する表示、非表示、フェード。次の指示まで引き継ぎます | 演出として、好きな場面でUIを出し入れする |
| Events | 操作や変数に応じて、表示・文・画像・有効状態などを変えます。最初に変える前の値を控えます | その場の操作に応じる。先の場面でも必要な結果は変数に残す |
| Wait Input | 回答を求める間だけ部品を表示し、終わると直前の表示に戻します | 普段は閉じている入力欄も、常設の入力欄も使う |
| シーク | Section入口の表示に、移動先より前のUI Controlsの完了結果を順に反映します。Group合流後のように初期状態から始める区間もあります | 途中のフェードや直前に開いた窓を引きずらずに頭出しする |
| ブックマーク | Section入口までのUI変更分と、再開地点・変数・回答・経路などを保存します。再開時はシークの処理を使います | 別の日に再開しても、物語上の状態から同じ場面を組み立てる |

たとえば、最初は非表示のヒントボタンをSegment 2で解禁するには、Segment 2の先頭Blockで **UI Controls → Show** を指定します。Segment 3へ直接シークしてもボタンが出ます。ボタンを押して開くヒントの窓は **Events** で出します。次にシークしたとき、窓は閉じた状態に戻ります。

同じ部品を両方で操作した場合、新しいUI Controlsの指示が出た時点でその表示を物語が引き継ぎます。その後のEventsでまた変更できます。シークやロード時には一時的な表示を戻し、移動先の変数と一時停止の状態に合わせてEventsを再評価します。この再評価から別の部品へ処理がつながっても、Bookの **Set Variable** は実行しません。独自スクリプトで加点する場合は、実際の押下を表す **Pressed** などを使ってください。

読者が **StoryPanel** を複数開いたときは、最後の窓を閉じるまで物語が待ちます。手動の一時停止中なら、窓を全部閉じても一時停止は続きます。物語がUI Controlsで窓を出したときは、そのまま進みます。

## NOVELICA Seek Bar

- 必須UI。`UI/Root/SeekBar`にHSliderとして配置する。
- [Groupの分岐](Interaction.md)は未確定の間だけ仮のSegment数を使う。未確定地点以降でバーを離すと再生位置に戻る。作者指定ジャンプで飛ばしたGroupはその区間だけシークできない。Routeが開くとバーを再分割する。
- 現在のSectionのSegment1〜Nに対応する。Sectionの経路は任意・循環可能なため、Book全体の通し番号にはしない。
- バーの長さをSegment数Nで等分する。Segment1は左端、Segment2は1/N、Segment3は2/Nというように、Segment切り替え時だけ1区間ずつ離散的に進む。Segment内の経過時間やBlock切り替えでは動かない。最後のSegment完了時は右端、Section切り替え時は左端へ移る。
- ドラッグ中はBookの自動進行を一時停止し（BGMとAmbientは流れ続ける）、離した時に選択Segmentの先頭へ移動する。クリックとキーボードによる変更にも対応する。
- ドラッグもSegment境界にスナップし、シーク先は選んだSegmentの先頭。右端を選ぶと最後のSegmentの先頭へ移動する。Segment途中の秒数へのシークは行わない。
- 移動前の演出を停止して、移動先の最初のBlockから再生する。過去のSegmentにも移動できる。Section終了後はNext Section設定に従う。
- BgはSection開始時の状態と先行Blockから復元する。UIはそのSectionへ入った時点の状態に、先行BlockのUI Controlの完了状態を適用して復元する。
- 標準位置は現在のMain TextのWindow上辺に接し、幅をWindowと揃える。初期値は幅1440、高さ24、位置(240, 756)。
- `SeekBar`の`Follow Text Window`で追従を切り替える。`Text Window Label`が空なら最初のMain Text、指定時はそのラベルを使う。本文のSlide／Quakeには追従しない。対象がないBlockでは直前の配置を保つ。
- 線の高さは、`Line Above Window`（本文ウィンドウの上端から線の中央まで）で変更できる。太さは[スタイル](#スタイルを編集する)の`Thickness`で決める。
- **Look** の`Zoom While Held`を1より大きくすると、つまんでいる間だけつまみがその倍率まで大きくなる。A01と同じ動きは2.6。

### つかめる範囲を広げる

小さい画面の指でもつかめるように、シークバーとスライダーは、見た目より広い範囲で押せます。**Grab Height** は、その範囲の高さです。見た目は変わりません。

- 初期値はシークバーが96、ほかのスライダーが48です。0にすると、見えている範囲だけになります。`Form` と `ScenePicker` の中のスライダーは48で固定です。
- バーの上下の中央を基準に広がります。左右の端にも、高さの半分だけ広がります。
- ボタンや入力欄と重なる所では、そちらが優先されます。スライダーどうしが重なる所では、近いほうが動きます。本文のウィンドウと重なる所では、スライダーが優先されます。
- ホイールで値が変わるのは、見えている範囲だけです。
- 部品を選ぶと、2D画面に範囲が黄色い枠で出ます。

## シークバーのプレビュー

シークバーをドラッグすると、行き先の縮小画像、番号、章名をつまみの上に表示します。全体の長さが分からないよう、総数は表示しません。

内容はSegmentのInspectorの **Seek Bar** で設定します。何も設定しなくても、画像と番号が出ます。

| 項目 | 内容 |
| --- | --- |
| Chapter | ここから始まる区切りの見出し。[章の中](Section.md#章を構成する)の話題や場面の変わり目に付ける。次にChapterを書いたSegmentまで続く。Sectionが変わると引き継がない |
| Seek Label | 番号の代わりに出す文字。歌の区間なら `Song` など |
| Seek Preview | **Auto** は画像を自動で作る。**Image** は指定した画像を使う。**None** は画像を出さない |
| Seek Image | Imageのときに使う画像 |

- Autoでは、Segmentの最初のBlockを、Inspectorで見たままの配置で描きます。動画とGeneralは描かないので、それが中心の区間には画像を指定してください。
- まだ見ていない区間も表示します。先を見せたくない区間はNoneにします。
- 未確定の分岐の中には移動できないため、番号だけを表示します。
- ChapterとSeek Labelは[翻訳](Translation.md)できます。

番号と画像の位置は、`UI` で選べます。

| 項目 | 内容 |
| --- | --- |
| Seek Number Place | **Knob** はつまみと一緒に動く。**Center** は画面の中央に大きく出す |
| Seek Picture Place | 画像と章名の位置。**Knob** はつまみと一緒に動く。**Top Left** は画面の左上に固定する |

- 前へ・Again・次へのボタンやシークバーで移動すると、移動先の番号だけが一瞬（約0.2秒）出て、すぐに薄れて消えます。位置は `Seek Number Place` に従います。物語が自動で次へ進んだときは出ません。UILayerの `Seek Preview` をオフにすると、この番号も出ません。
- Centerのときは、画像をTop Leftにすると数字と重なりません。
- マウスを乗せただけでは、何も出しません。
- 長いSeek Labelは、画面に収まるように縮めます。
- 大きな数字の色と書体は、スタイルの `CenterNumber` で変えます。

これらの設定は、`SeekBar` を選ぶとInspectorに出ます。**Seek Preview** をオフにすると、プレビューを出しません。**Look** の **Preview Width** で画像の幅を変え、**Style** で2つのスタイルから選べます。見た目は `SeekBar1` と `SeekBar2` の[スタイルを編集](#スタイルを編集する)して変えます。

## 入力部品（UIキット）

`UI/Root` 以下に置きます。使い方と変数に入る値は[インタラクション](Interaction.md#選択肢で入力を受け取る)を参照してください。

| ノード | 役割 |
| --- | --- |
| `NovelicaChoice` | 選択肢 |
| `NovelicaPressButton` | 押す、長押し、連打 |
| `NovelicaSlider` | 数値を選ぶ |
| `NovelicaToggle` | 一つまたは複数のオン／オフ |
| `NovelicaTextInput` | 文字や数値の入力 |
| `NovelicaDropdown` | 一覧から一つ選ぶ |
| `NovelicaForm` | 複数の質問をページに分けて聞く |
| `NovelicaFreeMap` | 絵の上の場所を選ぶ |
| `NovelicaInputPanel` | 中のボタンで答える窓。[複数の入力をまとめる](#複数の入力を一つの窓にまとめる)こともできる |
| `NovelicaScenePicker` | 物語の場面を選び、順位を付ける。Input Panelの中で使う。**Shown Text** を **All** にすると、場面のすべての文章を見せる。**Buttons** を空にすると、スライダーだけになる |
| `NovelicaValueText` | Eventsで渡された値を見せて、覚える文字。Input Panelの中では答えにもできる |
| `NovelicaGauge` | 変数をバーや値で表示する。入力は受け取らない |

どの部品も、それだけで完成しています。表示していれば操作でき、Wait Inputがなくても使えます。たとえば `NovelicaTextInput` を出したままにすれば、メモ帳になります。部品が生成するボタンなどは保存せず、UI Controlsの対象にもなりません。

Wait Inputは、部品を借りて答えを待つFunctionです。隠れていた部品なら表示し、答えが決まると隠してから、入力を空に戻します。始めから出ていた部品は、出したまま、入力も残します。待つ間にUI Controlsやスクリプトで部品や親を隠すと、答えられないまま待ち続けます。もう一度表示するか、Time Limitを設定してください。

キーボードでは、矢印キーで最初の項目に移動し、決定キーで答えます。押しっぱなしの決定キーで誤って答えないよう、最初はどの項目も選びません。Textは開いた時点で入力できます。

### 表示と非表示を切り替える

部品を選ぶと、Inspectorの上に **Is Shown** が出ます。チェックを入れると、始めから表示します。文字やシークバーも、窓や選択肢も同じです。

| 変える所 | 方法 |
| --- | --- |
| 物語 | BlockのUI Controlsの **Show**、**Hide**、**Fade In**、**Fade Out** |
| ほかの部品 | [Events](#部品をつなぐ)の **Show**、**Hide**、**Toggle Shown**、**Set Shown** |
| 答えを待つ間 | Wait Input |
| スクリプト | 下の `is_shown` |

どこから変えても、同じ表示の状態が変わります。

その下の **Opacity** は不透明度です。中に置いた部品もまとめて透け、フェードはこの濃さで止まります。部品を重ねた窓では、後ろの部品も透けて見えます。Player画面の部品にも使えます。

シーンツリーの目のアイコンは、編集中に見るためのものです。Photoshopのレイヤーのように、好きな組み合わせで重ねて確かめられます。ゲームには影響せず、保存もしません。シーンを開いたときは、Is Shownの通りに見えます。エディタで再生している間もIs Shownに従い、止めると目の状態に戻ります。

```gdscript
var ui: NovelicaUI = book.get_ui_layer()
var memo = ui.element("Memo")

memo.is_shown = true            # 表示する
print(memo.value)               # 今の入力
memo.reset()                    # 入力を空に戻す
memo.submitted.connect(func(value): print(value))    # 決定したとき

ui.set_shown("SeekBar", false)        # どの部品も名前で切り替えられる
ui.set_shown("Title", true, 0.5)      # 0.5秒かけて表示する
print(ui.is_shown("SeekBar"))
```

- 物語の途中でスクリプトが変えた表示は、UI Controlsと同じ扱いです。シークすると、行き先の場面の状態に戻ります。再生を始める前に変えた分は、始めの状態になります。
- 隠しても入力は残ります。空に戻すのは `reset()` です。
- `value` と `submitted` は入力の部品に、`is_shown` と `shown_changed` のシグナルはNOVELICAの部品にあります。`Label` などGodotのノードは、`ui.set_shown()` で切り替えます。

### スタイルを編集する

部品の見た目は、部品を選んで、Inspectorの **Look** で変えます。ボタン、トグル、スライダー、文字入力欄、一覧から選ぶ部品、ゲージは4種類、選択肢、フォーム、地図、窓、短い知らせ、再生ボタン、シークバー、話の一覧、ブックマークの一覧、確認の窓、[ゲームの画面](Game.md#画面を作る)は2種類のスタイルを持ちます。

1. 部品を選びます。シークバーは `SeekBar` を選びます。
2. **Style** で、土台にするスタイルを選びます。
3. **Look** の値を変えます。変わるのは選んだ部品だけで、同じスタイルのほかの部品は変わりません。
4. Bookの部品はシーンを保存し、**Save TXT** で `UI.json` に書きます。画面の部品は、シーンの保存で `Screens.json` に書かれます。

その部品だけの値には、左に **●**、右に **↺** が出ます。印のない値はスタイルに従うので、スタイルを直すと一緒に変わります。

| ボタン | 動き |
| --- | --- |
| **↺** | その値だけをスタイルに戻す |
| **Revert All** | 全部の値をスタイルに戻す |
| **Apply to Style** | この部品だけの値をスタイルへ移し、同じスタイルの部品すべてに広げる。Bookの部品なら、そのBookのスタイルに書く。すぐに `Style.json` へ書き込み、取り消しもできる |

スタイルを替えても、その部品だけの値は残ります。

**見えないボタン**を作るには、**Style** を **None** にします。部品は何も描かず、置いた枠の全体で押せます。キーボードでは選べません。エディタでは、場所が分かるように薄い枠を出します。Noneに色や画像を足すと、スタイルを使わない見た目も作れます。文字は **Text Color** を付けると見えます。**None** を選べるのは、ボタンの仲間だけです。

スタイルを使ったまま、色の透明度を0にする、透明な画像を選ぶ、という方法でも押せます。この場合は、重ねたときなどのほかの状態も透明にしてください。

`Text`、`Image`、`Box` の **Look** は、文字、画像、色を直接変えます。スタイルはありません。

**Look** は、見える部分ごとに分かれています。シークバーなら **Bar**（バー）、**Played**（進んだ部分）、**Knob**（つまみ）、プレビューなどです。

| 項目 | 内容 |
| --- | --- |
| **Fill With** | `Color`（色）か `Image`（画像）。選んだ方の項目だけが出る |
| **Color**、**Border**、**Border Color**、**Corners** | 色、枠の太さ、枠の色、角の丸み。**Each** で、辺や角ごとに変えられる |
| **Image**、**Tint**、**Slice** | 画像、画像に重ねる色、伸ばさずに残す端の幅 |
| **Font**、**Font Size**、**Align**、**Text Color** | 文字 |
| **Vertical Align** | 文より高い場所での、文字の縦の位置。`Auto` は部品の普段の位置。ボタン、入力欄、Log、シークバーにはない |
| **Outline**、**Outline Color** | 文字の縁取り。画面のpxで決める |
| **Letter Spacing**、**Line Spacing** | 字間と行間に足すpx。負の値で詰める。行間はボタンと入力欄にはない |
| **Padding** | 中身と端の間 |
| **Thickness** | スライダーとシークバーの、バーの太さ |
| **Knob** の **Size**、**Image Size**、**Offset** | つまみの大きさ、画像の長い辺（0で画像のまま）、線から下へずらす量 |
| **Knob** の **Zoom While Held** | つまんでいる間の倍率。シークバーでは **Look** の一番下にある |
| **Hover**、**Pressed**、**Disabled**、**Focus** など | 重ねたとき、押したとき（トグルではオン）、選べないとき、キーボードで選んだとき。**Same as Normal** の間は、通常の見た目に合わせて変わる |

並べ方などは、各部分の **Layout** にあります。

- **Direction**、**Columns**、**Gap**、**Align**：並ぶ向き、列の数、間隔、寄せ方。
- **Order**：中の部分の並び順。再生ボタンなら `previous`、`restart`、`pause`、`next` を並べ替えます。
- **Style**：決定ボタンなど、中に付くボタンに使うスタイル。**Size** を0にすると大きさも合わせます。
- **Paused Style**：一時停止の間に使うボタンのスタイル。
- **Arrow**：一覧の右端の矢印の絵と大きさ。
- **Mark Off**、**Mark On**、**Image Off**、**Image On**：トグルの文字の前に付ける印と絵。
- **Placeholder Italic**：入力欄の案内文だけを斜体にします。
- **Corner**：左上に固定したプレビューの位置。
- **Press Sound**：押したときに鳴る音。中に付くボタンは、選ばなければ使うスタイルの音になります。部品を選んだときは **Layout** ではなく、**Look** の上に一つだけ出ます。

スタイルそのものを直すには、**Edit Shared Style** か **Edit Style for This Book** で専用のシーンを開きます。前者はすべての作品、後者はそのBookだけに効きます。Bookを選ぶと、すべてのスタイルから選べます。シーンの一番上のノードには全部の **Look** が、中の部品を選ぶとその部分の **Look** が出ます。大きさは2D画面でも変えられます。Godotの **Theme Overrides** も同じ値なので、どちらで変えても構いません。

共通のシーンは `Designs/`、Book専用のシーンは `Books/<Book名>/Designs/` にあります。Book専用のスタイルをやめるときは、そのシーンで **Use Shared Style** を押して保存します。

画像とフォントは `Assets` に置いたものだけを使えます。影や傾きなど `Style.json` に書けない設定は、保存時に知らせます。

新しく置いた部品は、**Look** の **Sizing** が `Style` になり、スタイルの大きさで枠の中央に出ます。以前からある部品は `Fit Node` のままで、置いた枠いっぱいに広がります。`Style` に変えると新しい動きになります。どのスタイルを使うかは、**Look** の **Style** で選びます。確認の窓は、`NovelicaPlayer` の **Dialog Style** で選びます。

保存先の `Style.json` は、テキストでも編集できます。標準は [Assets/UI/Style.json](../Assets/UI/Style.json) で、作品だけ変えるには `Assets/Books/<Book名>/Style.json` に変えたい項目だけを書きます。[入力部品のデモ](../Assets/Books/InputKitDemo/Style.json)はシークバーの色を変えています。書き方は[UIの仕様](UiSpec.md#枠組みと配置ルール)を参照してください。

Godotの中だけで使うなら、次の型を持つThemeを `Root` か部品の **Theme** に設定する方法もあります。Themeは `Style.json` より優先しますが、ほかのランタイムには伝わりません。

| Themeの型 | 対象 |
| --- | --- |
| `InputButton`・`InputToggle` | ボタンと決定・トグル |
| `InputSlider`・`InputField` | スライダー・入力欄 |
| `InputBar`・`InputTimer` | ゲージと進み具合・残り時間 |
| `InputLabel`・`InputList` | 文字・部品の間隔 |

### 押したときの音を付ける

- 同じスタイルのボタン全部に付けるには、スタイルのシーンの **Look** で **Press Sound** を選びます。作品だけに付けるなら、Book専用のスタイルで選びます。
- 一つの部品だけ変えるには、部品の **Look** の **Press Sound** を選びます。スタイルの音より優先し、**↺** で戻せます。
- 点数が決まった音は、Gaugeの **Reveal** の下の **Reveal Sound** で選びます。

音は効果音（SE）の音量設定に従います。はじめは、どのボタンも鳴りません。

## 部品の位置

どこから測った位置かを、部品ごとに決めます。画面の形が変わっても、そこからの距離を保ちます。部品を選ぶと、Inspectorの上に出ます。

| 項目 | 内容 |
| --- | --- |
| Measured From | 測る所。四隅、四辺の中央、中央の9つから選ぶ。替えても部品は動かず、距離だけが変わる |
| Text Window | 本文のウィンドウと一緒に動く。距離は左上から測る。BookのUIだけにある |
| Stretch | 横、縦、両方に伸ばす。伸ばす向きは、両端からの空きを **Margin** で決める |
| Distance | 測る所から、部品の同じ側までのpx。中央なら、中央どうしの距離 |
| Size | 幅と高さ。**Sizing** が `Style` の部品の見た目の大きさは、スタイルで決まる |

- 測るのは、部品を入れている親の枠からです。画面の直下なら、画面の枠です。
- 2D画面で動かしても、測る所はそのままで、距離が変わります。Godotのノードとして新しく置いた部品は、保存するときに近い端を選びます。
- `Row`、`Column`、`Grid`、`List` の中では、並び順で位置が決まります。
- シークバーは、**Follow Text Window** がオンの間、本文のウィンドウに付きます。
- 重なりの順はシーンツリーの並び順です。下にあるものが手前に出て、クリックも先に受け取ります。

`UI` かゲームの画面を選んで **+ New UI** を押し、種類と名前を選ぶと、画面の中央に部品を加えます。種類は、使い道ごとに分かれています。そこに置けない部品は出ません。

その下の **Elements** には、置いた部品が全部並びます。押すとその部品へ移ります。**Is Shown** は、部品のInspectorにあるものと同じ値です。

部品のInspectorの一番上には、`NOVELICA UI - ClickMark` のように種類の名前が出ます。マウスを重ねると、何のための部品かの説明が出ます。**Elements** の一覧と **+ New UI** にも同じ説明があり、Godotのエディタの言語が日本語なら日本語、ほかは英語です。

その下は、どれも **Is Shown**、その部品だけの設定、**Events**、位置、**Look** の順に並びます。その下はGodotの設定です。

## 窓とボタンを作る

[UiPartsDemo.tscn](../Examples/UiPartsDemo.tscn)（Claude Code作）を **F6** で再生すると、窓、地図、テスト、採点、アンケート、リンクを順に試せます。

1. `UI` を選び、**+ New UI** で **Panel** を加えて、その下にボタン、文字、画像などを置きます。**Is Shown** を入れなければ、閉じた状態で始まります。
2. **+ New UI** で **Button** を加えます。
3. ボタンのInspectorの **Events** で **Pressed** の **+** を押し、相手に窓、機能に **Show** を選びます。
4. 窓の中に閉じるボタンを置き、同じように窓の **Hide** へつなぎます。

- 窓を開いている間に物語を止めるときは、**Panel** の代わりに **StoryPanel** を使います。
- 使わないと消える窓は、**Close After** に秒数を入れます。**Style** を **None** にしたボタンは見えないまま押せるので、画面の端に置いて窓を開くのに使えます。
- 部品をゆっくり出す、明滅させるときは、`NovelicaEffect` の下に入れます。
- 長い並びは `NovelicaList` に入れます。はみ出せばスクロールします。
- 読者が開いた窓は、シークすると閉じ、ブックマークにも残りません。
- 別のSegmentへ移るボタンは **SegmentButton**、ホームページを開くボタンは **LinkButton** です。**+ New UI** から選びます。

### 部品をつなぐ

UnityのButtonのOnClickと同じ考え方です。部品のInspectorの **Events** で、起きたことを選び、相手、機能、値の順に決めます。一つのイベントに何個でも並べられ、上から順に行います。

| 欄 | 内容 |
| --- | --- |
| 1段目 | 相手の部品。変数を変えるときは **Variable**、知らせを出すときは **Message** |
| 2段目 | その部品にできること |
| Value From | `value` が指す値の出どころ。**This Event** はそのイベントの値。部品を選ぶと、その部品の今の値。値を使う機能のときだけ出る |
| Value | 式。数、`"文字"`、変数の名前、`score + 1` など。`value` と書くと、**Value From** の値 |
| When | 式が真のときだけ行う。空欄ならいつも行う |

たとえば、押すと増えるカウンターは次のどちらでも作れます。

- **スライダーに数えさせる**　ボタンの **Pressed** からスライダーの **Add Value** へ `1`。スライダーの **Value Changed** から文字の **Set Text** へ `{value}`。
- **変数に数えさせる**　ボタンの **Pressed** から **Variable** の `count` へ、**Add** で `1`。文字には `{count}` と書きます。

変数はブックマークに残り、台本の分岐にも使えます。スライダーの値は、その場限りです。

**押したときの値を、文字に写して覚える**こともできます。ボタンの **Pressed** から **ValueText** の **Set Value** へつなぎ、**Value From** でスライダーを選び、**Value** に `value` と書きます。**Format** を `{value}位` のようにすると、見せ方が変わります。

- 一時停止の間だけ出すときは、`UI` を選び、**Pause Changed** から部品の **Set Shown** へ `value`。変数に合わせて出すときは、**Variables Changed** から **Set Shown** へ `score > 3` のような式を書きます。始めの表示に合わせて、部品の **Is Shown** も決めてください。
- **More Events** を押すと、マウスで指したときや表示が変わったときなど、ほかのイベントも出ます。
- ノードの名前を変えても、つなぎは付いていきます。複製した窓の中のつなぎは、複製した側の部品を指します。
- 相手の一覧には、同じUIの部品だけが出ます。スクリプトの付いた自分のノードを選ぶと、そのメソッドを呼べます。これは **Only in Godot** で、`UI.json` には入りません。
- 一覧と細かな決まりは[UIの仕様](UiSpec.md#イベントとつなぎ)にあります。

スクリプトからは、イベントと同じ名前のシグナルを使えます。

```gdscript
ui.element("Plus").pressed.connect(func(): print("押した"))
ui.element("Level").value_changed.connect(func(value): print(value))
```

### 複数の入力を一つの窓にまとめる

`NovelicaForm` は並びが決まっています。自分で配置したいときは、`NovelicaInputPanel` に入力部品を入れます。

1. `Root` に `NovelicaInputPanel` を置き、その中に文字入力、一覧、トグル、スライダー、場面選びを置きます。
2. それぞれの **Answer Name** に名前を入れます。答えは `Wait Inputの変数名_名前` に入ります。なくてもよい答えは **Required** をオフにします。
3. 中に `NovelicaButton` を置き、**Pressed** の相手をこの窓に、機能を **Submit** にして、**Value** を空にします。
4. 未入力のときに見せる文字を置き、その名前を窓の **Missing Element** に入れます。

いくつかのステップに分けるときは、窓の **Paged** をオンにし、直下に `NovelicaPanel` をステップの数だけ置きます。ボタンから窓の **Next Page** と **Previous Page** へつなぐと、めくれます。最後のステップだけに出すボタンは、窓の **Page Changed** からそのボタンの **Set Shown** へ、**Value** を `page == pages` にしてつなぎます。文字に `{page} / {pages}` と書くと番号が出ます。

場面に順位を付ける画面を自分で配置するときは、窓の中に次の3つを置きます。

1. **ScenePicker**。**Buttons** と **Answer Name** を空にし、**Is Shown** をオンにします。
2. 順位ごとの **Button**。**Pressed** の相手をその順位の **ValueText**、機能を **Set Value**、**Value From** を場面選び、**Value** を `value` にします。
3. 順位ごとの **ValueText**。**Answer Name** を `fun_1` のように付け、答えなくてもよければ **Required** をオフにします。

同じボタンをもう一度押しても、取り消しにはなりません。「どれか1つは必須」という決め方もできません。

### 短い知らせを出す

SegmentのFunction **Show Toast** か、[Events](#部品をつなぐ)の **Show Toast** で出します。相手の一覧から **Message** を選ぶと、標準の場所に出ます。位置と秒数を変えるときは、`Root` に `NovelicaToast` を置きます。複数置いたときは、Functionの **Toast** に出したい方の道筋を書きます。

### 台詞の履歴を見せる

読んだ台詞の一覧は **Log** です。[BookmarkDemoBook.tscn](../Examples/BookmarkDemoBook.tscn) に見本があります。

1. **+ New UI** で **StoryPanel** を加え、その中に **Log** と、閉じるボタンを置きます。
2. 窓の外に **Button** を置き、**Pressed** から窓の **Show** へつなぎます。閉じるボタンは窓の **Hide** へつなぎます。

| 項目 | 内容 |
| --- | --- |
| Max Entries | 残す数。初期値は300。超えると古いものから消える |
| Show Speaker | 話者名を出すか |
| Open with Wheel | 物語の途中でホイールを上に回すと、この一覧の入った窓を開く |
| Keep Speaker Space | 話者のいない文でも話者の行を空け、文の高さを揃える |
| Hide Others | 窓が開いている間、後ろの本文の窓やボタンを隠す。**Never** は隠さない。**Opened with Wheel** はホイールで開いたときだけ、**Always** はいつも隠す |

- 古いものが上、新しいものが下です。開くと一番下から始まります。
- 台詞は、**Segmentに入った時点で、そのSegmentの全文**が残ります。読んでいる途中でも、途中で次へ飛ばしても同じです。Blockがいくつもあるときは、これから出る台詞も一覧に出ます。シークバーで飛び越えたSegmentの台詞は残りません。[Append](Block.md#文字送りと追記)で続けた文は、Segmentをまたいでも1件にまとめます。
- 今の場面をやり直したときは、同じ台詞を書き直します。前の場面へ戻って読み直したときは、続きに加えます。
- 変数は、On Startが終わった時の値で出します。文は、今選んでいる言語で出します。
- ブックマークに残り、最初から始めると空になります。`Log` のない作品では何も記録しません。
- 特定の文を残さないときは、Main Textの **Show in Log** を外します。
- 帯の色、文字、間隔は **Look** で変えます。スクロールバーの幅と色は **Scroll Bar** にあります。
- 件数が少ないときに下へ寄せるには、**Look** の **Body** にある **Vertical** を **End** にします。

## 再生の操作部品

読者が使う部品です。`UI/Root` 以下に置くと、スクリプトなしで動きます。2つのスライダーは、Bookのない画面に置いても動きます。文字速度のスライダー、隠すボタン、スキップボタンを除き、新しいBookのテンプレートには最初から入っています。既存の作品には自動で追加しません。

| ノード | 役割 |
| --- | --- |
| `NovelicaPlaybackButtons` | 前のSegment、やり直し、一時停止と再開、次のSegment。使えないボタンは無効になる。**Pause Only** で一時停止だけにできる |
| `NovelicaSpeedSlider` | [再生速度](BookPlayback.md#再生速度と一時停止)を7段階から選ぶ。**Names** で各段階の名前を、**Icons** で絵を変えられる。**Hide After** を0より大きくすると、ふだんはボタンだけを見せ、押すとスライダーが出る。**Knob Icon** で絵をつまみにし、**Name Place** で名前をつまみの下に付けられる |
| `NovelicaTextSpeedSlider` | [文字速度](Settings.md)を選ぶ。右端は一度に表示。**Slowest** と **Fastest** で範囲を変えられる |
| `NovelicaClickMark` | [クリックを待っている](Segment.md#クリックで読み進める)間だけ▼を出す。**Image** で画像に、**Movement** で動く幅を変えられる。**Place At** を **Text End** にすると文の終わりに出る。**Image Last** は、次のクリックで窓が替わるときの絵 |
| `NovelicaHideButton` | 本文とUIを隠して絵だけにする。次のクリックかキーで戻る。[ゲームの画面](Game.md#絵だけを見る)にも置ける |
| `NovelicaSkipButton` | [動画を飛ばせる](Block.md#動画を飛ばす)間だけ現れ、押すと次へ進む。置かなくても画面のクリックで飛ばせる |

ボタンの文字はInspectorで変えられます。音量や画面の移動の部品は[ゲームの画面](Game.md#画面の部品)を参照してください。見た目には入力部品と同じTheme（`InputButton`、`InputSlider`、`InputLabel`）を使います。再生中の画面では、決定キーで誤って押さないよう、キーボードでは選択できません。表示の切り替えにはUI Controlsを使います。

## BlockのUI Controls

BlockのInspectorの`UI Controls`配列へ`NovelicaUiControl`を追加する。各要素は独立した命令で、複数登録できる。Blockのコピー・ペースト・複製でも保持する。

操作手順は、SceneツリーでBlockを選択 → Inspectorの`UI Controls`配列に要素追加 → 空の要素に`New NovelicaUiControl`を作成 → リソースを展開して`Target`と`Action`を指定。たとえば`Target = Seek Bar`、`Action = Fade Out`、`Fade Duration = 0.3`で、そのBlockから0.3秒でシークバーを消せる。

| Property | 内容 |
| --- | --- |
| Target | All UI／Seek Bar／Custom |
| UI Element | Custom時のみ。Root以下のUI要素をプルダウンで選択 |
| Action | Show／Hide／Fade In／Fade Out |
| Fade Duration | Fade時の秒数。スライダー上限10、直接入力で超過可能 |
| Sync Text Window Appearance | Windowが完全に表示されてから実行 |
| Text Window Label | 同じBlockのMain Textを選択。既定の `[First Main Text]` は最初のMain Text |

**Blockの開始時にUIを消す**には、対象を選び、`Action`を`Hide`、`Sync Text Window Appearance`をオフにする。次のBlockでも非表示は続く。戻したいBlockに`Show`または`Fade In`を設定する。

同期先の候補がなければ`(None)`、以前指定した名前が見つからなければ`(Missing)`と表示する。別のラベルを選ぶまでは保存値を保持する。

親ControlへのShow／Hide、アルファ変更はGodotの階層に従って子孫へ反映する。子自身がHideなら親のShowだけでその設定は解除しない。同期なしはBlock開始時に実行する。Fadeは線形、Fade Inは0→1、Fade Outは1→0で最後にHideする。同一対象への命令は、後から開始した命令を優先する。同時開始なら配列の後の命令を優先する。

同期時の開始時刻は`Main Text Offset + Window Fade Duration`。Window Fadeが無効ならOffset時点で実行する。本文Fadeの完了には依存しない。WindowがFade Outする場合や対象Main Textがない場合は、完全表示の条件を満たさないためその命令は実行しない。UI Fadeの完了時刻もBlockの再生時間に含める。

BookのStopはその時点の表示で停止する。Play Book／ResetはUIの編集時の初期状態に戻す。Bookの下にあるBlockはBlock Timelineからの単独再生でもUIを操作できる。Bookを含まない単独のBlock／Segmentシーンには対象UIレイヤーがないためUI Controlは実行しない。

Block単独再生では、そのBlockが属するSegmentの位置に固定表示する。実行画面でシークするとBlock単独再生を終了し、指定SegmentからのBook再生へ切り替わる。Godotの2D編集画面はUI入力を受けるゲーム画面ではないため、Block Timelineでは表示・演出の確認を行い、スライダーの直接操作はF6などの実行画面で行う。

[シーク時の状態復元](core/CoreUI.md) · [再生範囲](BookPlayback.md)
