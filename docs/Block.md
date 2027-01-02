# BlockとTimeline

Blockは背景、オブジェクト、UIの演出を同じ時間軸で再生する単位です。[BlockDemo](../Examples/BlockDemo.tscn)のルートを選び、下部の **Block Timeline → Play** で再生、**Reset** で配置の確認に戻ります。

## オブジェクトを配置する

Inspectorでは、横線でオブジェクト同士や設定のまとまりを区切ります。オブジェクト内の細い区切りは、Transform、Fade、Slide、Quakeなどの境目です。

Inspectorの **Objects** で種類を選び、**+ Add Object** を押します。画面の奥から順に、Bg、Layerの小さいオブジェクト、大きいオブジェクト、[BookのUI](UI.md) が重なります。

| Type | 用途 | 主な設定 |
| --- | --- | --- |
| Character | 立ち絵と表情を組み合わせる | Character Id、Base Name、Expression Name、Accessory Name |
| Main Text | 本文、話者、固定のテキストウィンドウを表示する | Text、Speaker、Text Window |
| Sub Text | 見出しや効果音の文字を置く | Text、Font、Font Size、Font Color |
| Image | 画像を1枚表示する | Image |
| [Video](#video) | 動画を画面全体に1回再生する | Video、Duration、Mute、[Skip](#動画を飛ばす) |
| General | Godotのシーンをそのまま演出に使う | Scene、Capture Size |

- **Name** はBlock内で重複しない名前にします。台本と詳細設定はBlock IDとこの名前で対応します。
- **Layer** は0から始まり、1つの番号に1つのオブジェクトを置きます。最初のMain Textの標準値は20です。Inspectorの見出しをドラッグしても描画順は変わりません。
- **Transform** は位置、拡大率、回転、反転、不透明度を決めます。通常のオブジェクトでは位置0が中央です。位置の単位は[表示領域と素材寸法に応じた相対値](core/CoreLayout.md)です。
- **Opacity** は不透明度です。Fadeや表情の切り替えにも掛かり、フェードインはこの濃さで止まります。本文では枠、文字、話者名がまとめて透けます。Bgにはありません。白い背景に絵を薄く重ねるときは、絵をImageにしてOpacityを下げます。
- **Editor Visible** は配置プレビューにだけ作用します。Main Textでは本文だけを隠します。再生すると各オブジェクトが指定時刻に現れます。

## Video

1. **Objects → Video → + Add Object** で追加します。**Block Timeline** の **Add Object** からも選べます。
2. **Content → Video → Choose…** で `Assets/Video/` 内のWebM、MP4またはOGVを選びます。ファイルを素材欄へドラッグしても設定できます。
3. **Block Timeline → Play** で確認します。編集時と **Reset** 後は先頭フレームを表示します。

| 形式 | 映像 | 動画内の音声 | 確認用の2秒動画 |
| --- | --- | --- | --- |
| `.webm` | VP9（8 bit、4:2:0） | Opus推奨 | [Motion.webm](../Assets/Video/Motion.webm)（Motion.ogvを変換、無音） |
| `.mp4` | H.264推奨。HEVCは環境依存 | AAC | [MotionAudio.mp4](../Assets/Video/MotionAudio.mp4)（H.264とチャイム音） |
| `.ogv` | Theora | Vorbis | [Motion.ogv](../Assets/Video/Motion.ogv)（無音） |

WebMは同梱の[WebM GDExtension v1.7](https://github.com/Joy-less/WebmGdextension/releases/tag/v1.7)で再生します。CPUでデコードするため、まず720p・30fps以下、キーフレーム間隔1秒程度で試し、対象端末でシークや音ずれを確認してください。AV1は対象外です。

MP4は同梱の[Native Video](../addons/native_video/README.md)が直接再生します。書き出したゲームでは、初めて使うときに[動画を取り出して](Game.md#書き出す)から再生します。拡張の追加時にGodotを開いていた場合は、作業を保存してプロジェクトを開き直してください。MP4が選択肢に出ないときは、Godotの出力で `native_video.gdextension` の読み込みエラーを確認します。

このプロジェクトではGodot 4.6.1のForward+を使います。macOSではMetal、WindowsではMedia Foundation、LinuxではGStreamerなど、環境ごとに必要な機能が異なります。OpenGLのCompatibilityレンダラーは拡張の対象外です。[対応環境と制約](../addons/native_video/README.md#known-limitations)も参照してください。

**Video Fit** は動画ごとに選びます。**Stretch**（既定）はBlockの幅と高さに合わせて伸縮します。**Cover** は比率を保ち、中央からはみ出す部分を切ります。**Contain** は全体を収め、**Bars** で余白を **Transparent**（透過）または **Color** にできます。**Bars Color** の初期値は黒です。

Layerをキャラクターや本文より小さくすると、背後に動画を流せます。Transform、Fade、Slide、Quake、Editor Visibleも他のオブジェクトと同じように使えます。

**Duration** は動画の再生時間を秒で表示する読み取り専用の欄です。素材を選ぶと自動で決まります。たとえばStart Offsetが0.3秒で動画が2秒なら、映像はBlock開始から2.3秒後に終わります。並行する演出が長ければTimelineのバーはその終了まで伸びます。動画が先に終わった場合やWait中は最終フレームを保ち、次のBlockに移ると動画を解放します。

動画の音声も標準で再生します。**Mute** をオンにすると、その動画だけを消音できます。映像のFadeは音量に影響しません。音量やフェードを別に設定したいときは動画を消音して[Segmentの音声操作](Audio.md)を使ってください。

### 動画を飛ばす

**Skip** で、見ている途中で飛ばせるかを動画ごとに決めます。

| Skip | 動作 |
| --- | --- |
| Off（初期値） | 飛ばせない |
| On | いつでも飛ばせる |
| Condition | 下の **Condition** の[式](Variables.md#条件と計算式)が成り立つ間だけ飛ばせる。空欄なら飛ばせない |

- 左クリック、タップ、Enter、Space、ホイールの下回しで飛ばします。[スキップボタン](UI.md#再生の操作部品)も置けます。ほかのボタンを押したときと一時停止中は飛ばしません。
- 直前の台詞を連打したときに飛ばないよう、Blockの開始から0.5秒間は受け付けません。
- 飛ばすとBlock全体が終わり、次のBlockへ進みます。動画の映像と音声、声、そのBlockで鳴り始めたSEは止まり、BGMは続きます。
- 最後のBlockなら、SegmentのOn Endを実行してから先へ進みます。
- 一つのBlockに動画が複数あるときは、すべて飛ばせる場合だけ飛ばせます。
- [クリックで読み進める](Segment.md#クリックで読み進める)Segmentの最後のBlockに本文があると、クリックは本文に使います。文が出そろった後にクリックすれば、Skipに関係なく次へ進みます。最後まで見せる動画は、本文のないBlockに置いてください。

**2回目から飛ばせるようにする**には、Conditionに `song_seen` と入れ、同じSegmentの **+ Add Function · On End → Update Variable** で `song_seen` を `true` にします。[変数の一覧](Variables.md#変数の一覧)に登録する場合は **Reset** をオフにします。オンのままだと、最初から再生するたびに飛ばせない状態に戻ります。ゲームを閉じても残すには、[ゲーム側で変数を保存](Variables.md#値が残る範囲)します。

ゲームからは `book.can_skip_video()` で飛ばせるかを調べ、`book.skip_video()` で飛ばします。エディタでは、飛ばせる間だけ[Controller](Interaction.md#controller)に **Skip** が出ます。**Block Timeline** の単独再生では飛ばせません。

## 開始時刻と演出

**Start Offset** はBlock開始からの秒数です。数値入力とTimelineのバーの横移動は同じ値を0.1秒単位で編集します。同じ時刻のオブジェクトは同時に始まり、それぞれを独立して[合成](NodeObj.md)します。

| 演出 | 設定 |
| --- | --- |
| Fade | DirectionでFade In／Fade Outを選び、時間と補間を指定 |
| Slide | Slide Fromの位置・拡大率・回転からTransformの値へ同時に補間 |
| Quake | X・YごとにDuration、Frequency、Gainを指定して揺らす |

各演出を **Enabled** で有効にします。一つのオブジェクトで複数の演出を並行して使えます。入場と退場のように同じ演出を繰り返す場合はBlockを分けます。時間のスライダーは通常10秒までで、それを超える値は数値欄に入力できます。

**Slide From** の値を編集している間は開始姿勢を表示します。**Preview From** で開始姿勢を固定できます。Play、Reset、パネルを閉じる操作などで解除され、固定状態は保存されません。

**Q Decay Enabled** は初期設定でオンです。オフでは振幅を保ち、軸ごとに指定時間に最も近い変位ゼロの時点で揺れを止めます。**Q Jitter** は減衰ありの場合に使えるランダムな揺れです。JitterにはFrequencyを使いません。

## Wait

Timelineのバーの長さは、そのオブジェクトで最も長い演出の時間です。演出の終了後も表示は残ります。オレンジの帯はBg、オブジェクト、UIのいずれも動いていない区間です。

- **Blockが映すのは、そのBlockに置いたものだけです。** 人物や画像を出し続けるには、次のBlockにも同じものを置きます。置かなければ、次のBlockが始まった瞬間に消えます。Segmentが変わるときも同じです。ゆっくり消すには、消えるBlockにも置いてFade Outを付けます。
- Blockの途中に間を作るには、次のオブジェクトの **Start Offset** を遅らせます。進行中の演出は続きます。
- 最後の画面を保つには **Playback → Wait** を設定します。すべての演出が終わった後に一度だけ加算されます。0.01秒刻みです。
- Blockの途中や終わりでクリックは待てません。そこでSegmentを分けるか、[Functional Segment](Interaction.md#functional-segment)を呼び出して **Wait Click** で待ちます。

たとえば背景の切り替えが0.8秒、本文が0.3秒後に現れて0.4秒でフェードイン、Waitが1秒なら、Blockの長さは **1.8秒** です。読み時間を自動では加算しないので、静止した台詞にもWaitを付けてください。

## Main Text

本文にはすべての演出を使えます。ウィンドウと話者は固定位置に残ります。1つのBlockに複数のMain Textも置けます。

| 操作 | 本文 | 話者名・話者画像 | ウィンドウ |
| --- | --- | --- | --- |
| Transform、Slide、Quake | 適用 | 固定 | 固定 |
| Fade | 適用 | 適用 | 変化なし |
| Text WindowのFade | 適用 | 適用 | 適用 |

二つのFadeを併用すると、本文と話者の不透明度は両方の値の積になります。例えばウィンドウを残して台詞だけ入れ替えるには、本文側のFade Outを使います。

- 本文の **Horizontal Alignment** はLeft、Center、Rightから選びます。Speakerの **Align to Text Start** は保存した本文の先頭に横位置を合わせます。**Offset X** でそこから左右にずらせます。再生中の揺れや移動には追従しません。
- Speakerの **Text Visible** と **Image**、Text Windowの **Rect Visible** と **Image** は独立しています。画像の上に名前を重ねたり、矩形を隠して画像だけにしたりできます。
- 本文と話者名、Sub TextはFontを省略すると同梱のM+を使います。行の基準線と行送りは指定フォントと文字サイズで決まります。
- Text Windowの **Padding Left**、**Top**、**Right**、**Bottom** は、ウィンドウの端から話者名と本文までの距離です。初期値は28、14、28、20です。
- Speakerの **Font Size** は話者名の大きさで、0なら本文の0.8倍です。**Gap** は話者名の上端から本文の上端までの距離で、初期値は54です。
- Text Windowの **Position From** は、ウィンドウの位置を画面のどこから測るかです。縦横比の違う画面で効きます。**Auto** は一番近い端か中央から測るので、下に置いたウィンドウは画面の下端に付いたままになります。
- 同じデザインを使い回すには、ウィンドウ名ごとに[既定値を登録](BookTextSync.md#デフォルトと詳細設定)します。

### 変数と上付き文字

本文、話者名、Sub Textに次の書き方を使えます。

| 書き方 | 表示 |
| --- | --- |
| `{score}点` | 変数の値に置き換える。`85.0` は `85` と表示する |
| `f(x)=x^{2}` | `2` を小さく上に付ける |
| `x^{{n}}` | 変数の値を上に付ける |
| `\{score}`、`x^\{2}` | 置き換えず、`{score}`、`x^{2}` と表示する |

- 値はBlockが現れる時点で決まり、表示中は変わりません。表示中も動く値には[NovelicaGauge](Interaction.md#変数を画面に表示する)を使います。
- 編集画面には[変数の一覧](Variables.md#変数の一覧)の初期値を表示します。値のない変数は書いたとおりに残るので、名前の間違いに気づけます。
- 変数の中身にある `{ }` や `^{ }` は、記法として扱いません。
- 上付き文字の大きさは本文の62%です。行送りは変わりません。

太字、色、ルビ、縁取りなどは[文字の装飾](TextDecoration.md)で説明します。

### 文字送りと追記

| 項目 | 内容 |
| --- | --- |
| Typewriter | 一文字ずつ出すか。**Default** は、[Click](Segment.md#クリックで読み進める)のSegmentでは一文字ずつ、Autoでは一度に表示する。**On**、**Off** で固定できる |
| Text Speed | 基準の文字速度に対する割合。10〜1000% |
| Show in Log | 読んだ台詞の[一覧](UI.md#台詞の履歴を見せる)に残すか。初期値はオン。スタッフの名前のように、台詞ではない文で外す |
| Append | 同じ名前のウィンドウに出ていた文を残して続ける。前のSegmentの文にも続けられる。**Same Line** は同じ行に、**New Line** は改行して続ける |

- 一文字ずつ出すと、全部の文字が出るまでの時間がTimelineのバーになります。ウィンドウのフェードインがあれば、その後に始まります。**Wait** はその後に加わります。
- 速さは[作者が決めた初期値](Settings.md#初期値)を使います。クリックを待つBlockだけは、読む人が選んだ速さで出します。訳文や変数で文字数が変わっても、元の文と同じ時間で出し終えます。
- Appendは、Sectionの最初、Groupが終わった直後のSegmentより前へはさかのぼりません。Groupの中では、選ばれた道筋の前のSegmentに続けます。
- Appendで一文字ずつ出すのは、書き足した文だけです。Fade Inも、書き足した文だけに効きます。Speakerが空欄なら前の話者名を引き継ぎます。
- 続けた文がウィンドウに収まらないときは、Inspectorに警告が出ます。はみ出した行は表示されません。
- Typewriter、Text Speed、Show in Logは、ウィンドウ名ごとの[既定値に登録](BookTextSync.md#デフォルトと詳細設定)できます。

一部だけ速さを変えるには[タグ](TextDecoration.md#文字送りのタグ)を使います。

## キャラクターと素材

素材欄の **Choose…** から選べる範囲はBgが `Assets/Bg/`、Imageが `Assets/Img/`、Videoが `Assets/Video/`、キャラクターが `Assets/Fg/` です。フォント、マスク、話者画像、ウィンドウ画像は `Assets/` 以下から選びます。GeneralのシーンはGodot専用なので、プロジェクト全体から選べます。

1. 下部の **Character Settings → Scan Fg** でキャラクターごとの `base`、`ex`、`ac` にあるPNGを登録します。初期ラベルは拡張子を除いたファイル名です。再走査しても既存のラベルや並び順は維持します。
2. 各リストの **Label / Material / Condition** で名前、素材、条件を設定します。同名ラベルは上から調べ、[条件](#素材を条件で変える)が成り立つ最初の行を選びます。条件が空欄の行はいつでも成り立ちます。
3. BlockのCharacterで人物と各パーツのラベルを選びます。`[clear]` はそのパーツを隠します。**Set Current as Defaults** で拡大率、回転、Y位置、パーツの組み合わせを登録できます。Xの初期値は中央です。

Book固有のデータベースがあれば優先し、未指定時は共通の `Runtime/Godot/Character/CharacterSettings.tres` を使います。既定値は人物を選んだときに反映されます。

### 素材を条件で変える

同じラベルの行を複数作ると、変数によって絵を変えられます。台本とBlockは変えずに済むので、雨に濡れた服や、途中で外した眼鏡などに使えます。

| Label | Material | Condition |
| --- | --- | --- |
| su | su_wet.png | `rain` |
| su | su.png | |

- 書き方はRouteのConditionと[同じ式](Variables.md#条件と計算式)です。上の行から調べるので、条件のない行は最後に置きます。
- 絵はBlockが始まるときに決まり、表示中に変数が変わっても次のBlockまで変わりません。変わったときは[自動切り替え](#キャラの自動切り替え)で滑らかに替わります。
- 編集中のプレビューでは、変数の初期値で決まります。
- どの行も成り立たないと、そのパーツは表示されません。書き間違えた式の行は飛ばし、一覧でオレンジ色にします。

## キャラの自動切り替え

連続するBlockで **Name** と **Character ID** が同じ場合、使用素材かTransformが変わると表情や姿勢を滑らかに切り替えます。新しい絵のStart Offsetを基準に、新しい絵を0〜0.2秒で表示し、古い絵を0.15〜0.25秒で消します。

切り替えの実時間は0.25秒で、Timelineには0.3秒と表示します。変更先に手動のFadeがある場合はその設定を優先します。直前にFade Outした人物は再表示しません。

## Bg

**Bg Image** が遷移先です。同じ背景が続くときは切り替え時間を省きます。空にすると透明に戻ります。**Fade Duration** が0秒なら即時に切り替わります。

背景は画面の大きさに合わせて伸び縮みし、絵の縦横比は変わりません。4:3の絵を16:9の画面に出すと、中央を残して上下が切れます。切り替えの途中で比率の違う絵が重なっても、それぞれの形を保ちます。合わせ方はBookの **Bg Fit** で選びます。

| Bg Fit | 画面と絵の比率が違うとき |
| --- | --- |
| **Cover**（初期値） | 画面を埋め、はみ出す部分を切る |
| **Contain** | 絵の全体を収める。余った部分は透明 |
| **Stretch** | 画面の形に引き伸ばす。以前の表示と同じ |

マスクなしではクロスフェードします。マスクを指定すると、**Luminance** は暗い部分から、**Alpha** は透明な部分から切り替わります。**Softness** を大きくすると、切り替わる境界がぼけます。

## 複製範囲

**Add New Block** は選択したBlockの直後にコピーを作ります。**Add New Segment** は全Blockに同じ選択を適用します。

| 項目 | Objects Only（通常クリック） | Duplicate All（右のメニュー） |
| --- | --- | --- |
| 表示内容、素材、Transform、Layer、Inspector順、Bg画像 | 維持 | 維持 |
| Start Offset、Wait | 0秒 | 維持 |
| Fade、Slide、Quake、Window Fade、Bg遷移、UI Controls | 初期化 | 維持 |

**Copy／Paste** はBlock全体を扱い、上書き確認後も貼り付け先のIDと位置を維持します。**Delete** は確認後にBlockを削除します。追加・貼り付け・削除はUndo／Redoに対応します。

Transform、Fade、Slide、Quake、Window Fadeの下にある **Copy／Paste** は設定グループ専用です。5種類で最新のコピー1件を共有し、同じ種類の欄だけに貼り付けられます。Slideを貼り付けても到着時のTransformは変わりません。
