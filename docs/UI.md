# UIとシークバー

## UIレイヤー

Book直下の`UI`（CanvasLayer、layer 128）に、コンテンツとは独立したUIを置く。通常のobjのLayerやSubViewport合成より上に描画する。`Root`以下へGodotのButton、Control、Containerなどを追加できる。Section切り替えでもUIノードは作り直さない。

`Templates/Book.tscn`と`Examples/BookDemo.tscn`には編集可能なUIツリーを含む。既存BookにUIがない場合も自動生成する。`Runtime/Godot/UI/UILayer.tscn`はUIの基本構成。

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
- UIの`Follow Text Window`で追従を切り替える。`Text Window Label`が空なら最初のMain Text、指定時はそのラベルを使う。本文のSlide／Quakeには追従しない。対象がないBlockでは直前の配置を保つ。
- 高さは`Seek Bar Height`で変更できる。
- `Seek Knob Zoom`を1より大きくすると、つまんでいる間だけつまみがその倍率まで大きくなる。A01と同じ動きは2.6。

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
- 大きな数字の色と書体は、デザインの `CenterNumber` で変えます。

`UI` の **Seek Preview** をオフにすると、プレビューを出しません。**Seek Preview Width** で画像の幅を変えられます。**Seek Bar Design** で2つのデザインから選べます。見た目は `SeekBar1` と `SeekBar2` の[デザインを編集](#デザインを編集する)して変えます。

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
| `NovelicaScenePicker` | 物語の場面を選び、順位を付ける。Input Panelの中で使う。**Shown Text** を **All** にすると、場面のすべての文章を見せる |
| `NovelicaGauge` | 変数をバーや値で表示する。入力は受け取らない |

Gauge以外は、Wait Inputで待つ間だけ表示します。編集中は配置を確認できるよう常に表示し、プレビューの再生中はゲームと同じ条件で隠します。部品が生成するボタンなどは保存せず、UI Controlsの対象にもなりません。

UI Controlsで親や部品を非表示にすると、答えられないまま待ち続けます。Wait Inputの前にShowかFade Inで戻すか、Time Limitを設定してください。シーンツリーの目のアイコンで隠した部品は、待つ間だけ自動で表示します。Gaugeの表示はUI Controlsで切り替えます。

キーボードでは、矢印キーで最初の項目に移動し、決定キーで答えます。押しっぱなしの決定キーで誤って答えないよう、最初はどの項目も選びません。Textは開いた時点で入力できます。

### デザインを編集する

部品の見た目は、専用のシーンで編集します。ボタン、トグル、スライダー、文字入力欄、一覧から選ぶ部品、ゲージは4種類、選択肢、フォーム、地図、窓、短い知らせ、再生ボタン、シークバー、話の一覧、ブックマークの一覧、確認の窓、[ゲームの画面](Game.md#画面を作る)は2種類のデザインを持ちます。

1. 部品を選び、Inspectorの上にある **Edit Shared Design** か **Edit Design for This Book** を押します。前者はすべての作品に、後者はそのBookだけに効きます。Bookを選ぶと、すべてのデザインから選べます。
2. シーンの中の部品を選び、2D画面で大きさを変えます。色、枠、フォント、画像は、Inspectorの **Theme Overrides** で変えます。背景は **Styles** の Normal（通常）、Hover（重ねたとき）、Pressed（押したとき。トグルではオン）、Disabled（選べないとき）、Focus（キーボードで選んだとき）などに分かれています。画像を使うには、StylesにStyleBoxTextureを入れます。
3. 並ぶ向きと間隔は、一番上のノードを選んで変えます。ほかに次の設定もここにあります。
   - **Submit** などの **Design**：決定ボタンなど、中に付くボタンに使うデザイン。**Size** を0にすると大きさも合わせます。
   - **Knob**：スライダーのつまみの大きさ、色、画像。**Knob Zoom** で、つまんでいる間だけ大きくできます。
   - **Arrow**：一覧の右端の矢印の絵と大きさ。
   - **Placeholder Italic**：入力欄の案内文だけを斜体にします。
   - **Sound**：押したときに鳴る音。中に付くボタンは、選ばなければ使うデザインの音になります。
   - **Mark Off**、**Mark On**：トグルの文字の前に付ける印。**Image Off**、**Image On** で絵にもできる。
   - **Paused Design**：一時停止の間に使うボタンのデザイン（再生ボタンの **Pause**）。
   - **Corner**：左上に固定したプレビューの位置（シークバーの **Preview**）。
   - **Order**：中の部分の並び順。再生ボタンなら `previous`、`restart`、`pause`、`next` を並べ替えます。順を選べる部分だけに出ます。
   - **Preview Count**：シーンに並べる見本の数。保存されません。
4. 縁取りは **Theme Overrides** の **Outline Size** と **Font Outline Color** で付けます。`Outline Size` の4が画面の1pxです。スライダーのつまみを線からずらすには **Grabber Offset**、シークバーのプレビューの画像に枠を付けるには `Frame` の **Panel** を変えます。
5. シーンを保存すると `Style.json` に書き込まれ、使っている部品すべてに反映されます。

共通のシーンは `Designs/`、Book専用のシーンは `Books/<Book名>/Designs/` にあります。Book専用のデザインをやめるときは、そのシーンで **Use Shared Design** を押して保存します。

画像とフォントは `Assets` に置いたものだけを使えます。影や傾きなど `Style.json` に書けない設定は、保存時に知らせます。

新しく置いた部品は **Sizing** が `Design` になり、デザインの大きさで枠の中央に出ます。以前からある部品は `Fit Node` のままで、置いた枠いっぱいに広がります。`Design` に変えると新しい動きになります。どのデザインを使うかは **Design** の番号で選びます。確認の窓は、`NovelicaPlayer` の **Dialog Design** で選びます。

保存先の `Style.json` は、テキストでも編集できます。標準は [Assets/UI/Style.json](../Assets/UI/Style.json) で、作品だけ変えるには `Assets/Books/<Book名>/Style.json` に変えたい項目だけを書きます。[入力部品のデモ](../Assets/Books/InputKitDemo/Style.json)はシークバーの色を変えています。書き方は[UIの仕様](UiSpec.md#枠組みと配置ルール)を参照してください。

Godotの中だけで使うなら、次の型を持つThemeを `Root` か部品の **Theme** に設定する方法もあります。Themeは `Style.json` より優先しますが、ほかのランタイムには伝わりません。

| Themeの型 | 対象 |
| --- | --- |
| `InputButton`・`InputToggle` | ボタンと決定・トグル |
| `InputSlider`・`InputField` | スライダー・入力欄 |
| `InputBar`・`InputTimer` | ゲージと進み具合・残り時間 |
| `InputLabel`・`InputList` | 文字・部品の間隔 |

### 押したときの音を付ける

- 同じデザインのボタン全部に付けるには、そのデザインのシーンで **Sound** を選びます。作品だけに付けるなら、Book専用のデザインで選びます。
- 一つの部品だけ変えるには、部品の **Press Sound** を選びます。デザインの音より優先します。
- 点数が決まった音は、Gaugeの **Reveal** の下の **Reveal Sound** で選びます。

音は効果音（SE）の音量設定に従います。はじめは、どのボタンも鳴りません。

## 部品の位置

どこから測った位置かを、部品ごとに決めます。画面の形が変わっても、そこからの距離を保ちます。部品を選ぶと、Inspectorの上に出ます。

| 項目 | 内容 |
| --- | --- |
| Measured From | 測る所。四隅、四辺の中央、中央の9つから選ぶ。替えても部品は動かず、距離だけが変わる |
| Text Window | 本文のウィンドウと一緒に動く。距離は左上から測る。Bookの画面だけにある |
| Stretch | 横、縦、両方に伸ばす。伸ばす向きは、両端からの空きを **Margin** で決める |
| Distance | 測る所から、部品の同じ側までのpx。中央なら、中央どうしの距離 |
| Size | 幅と高さ。**Sizing** が `Design` の部品の見た目の大きさは、デザインで決まる |

- 測るのは、部品を入れている親の枠からです。画面の直下なら、画面の枠です。
- 2D画面で動かしても、測る所はそのままで、距離が変わります。Godotのノードとして新しく置いた部品は、保存するときに近い端を選びます。
- `Row`、`Column`、`Grid`、`List` の中では、並び順で位置が決まります。
- シークバーは、**Follow Text Window** がオンの間、本文のウィンドウに付きます。
- 重なりの順はシーンツリーの並び順です。下にあるものが手前に出て、クリックも先に受け取ります。

Bookの画面も、選んだものだけが2D画面に出ます。`UI` を選んで **+ New Screen** を押すと、いつも見える画面か、ボタンなどで開く画面を加えられます。

## 窓とボタンを作る

[UiPartsDemo.tscn](../Examples/UiPartsDemo.tscn)（Claude Code作）を **F6** で再生すると、窓、地図、テスト、採点、アンケート、リンクを順に試せます。

1. `UI/Root` に `NovelicaPanel` を加え、その下にボタン、文字、画像などを置きます。編集中は常に見え、再生すると閉じた状態で始まります。
2. `Root` に `NovelicaMenuButton` を加え、**Action** を **Actions** にします。
3. **Steps** に `NovelicaUiAction` を加え、**Action** を **Open**、**Target** の一覧から窓を選びます。
4. 窓の中に閉じるボタンを置き、同じように **Close** を設定します。

- **Steps** は上から順に行います。変数の更新、Segmentへの移動、効果音、外部のページなどを組み合わせられます。使える機能は[UIの仕様](UiSpec.md#機能)にあります。
- 窓を開いている間は物語が止まります。止めないときは **Pauses Story** をオフにします。
- 窓とボタンの **Condition** に式を書くと、真の間だけ出ます。`story_paused` と書くと、読者が一時停止している間だけ出ます。
- 使わないと消える窓は、**Close After** に秒数を入れます。**Area** をオンにしたボタンは見えないまま押せるので、画面の端に置いて窓を開くのに使えます。
- 部品をゆっくり出す、明滅させるときは、`NovelicaEffect` の下に入れます。
- 長い並びは `NovelicaList` に入れます。はみ出せばスクロールします。
- 読者が開いた窓は、シークすると閉じ、ブックマークにも残りません。
- **Go To Segment** の行き先は、**Segment** の一覧から選びます。

### 複数の入力を一つの窓にまとめる

`NovelicaForm` は並びが決まっています。自分で配置したいときは、`NovelicaInputPanel` に入力部品を入れます。

1. `Root` に `NovelicaInputPanel` を置き、その中に文字入力、一覧、トグル、スライダー、場面選びを置きます。
2. それぞれの **Answer Name** に名前を入れます。答えは `Wait Inputの変数名_名前` に入ります。なくてもよい答えは **Required** をオフにします。
3. 中に `NovelicaMenuButton` を置き、**Steps** を **Submit** にして、**Value** を空にします。
4. 未入力のときに見せる文字を置き、その名前を窓の **Missing Element** に入れます。

いくつかのステップに分けるときは、窓の **Paged** をオンにし、直下に `NovelicaPanel` をステップの数だけ置きます。ボタンの **Next Page** と **Previous Page** でめくります。文字に `{page} / {pages}` と書くと番号が出ます。

### 短い知らせを出す

SegmentのFunction **Show Toast** か、ボタンの **Show Toast** で出します。位置と秒数を変えるときは、`Root` に `NovelicaToast` を置きます。複数置いたときは、Functionの **Toast** に出したい方の道筋を書きます。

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
