# BlockとTimeline

Blockは背景、オブジェクト、UIの演出を同じ時間軸で再生する単位です。[BlockDemo](../Examples/BlockDemo.tscn)のルートを選び、下部の **Block Timeline → Play** で再生、**Reset** で配置の確認に戻ります。

## オブジェクトを配置する

Inspectorの **Objects** で種類を選び、**+ Add Object** を押します。画面の奥から順に、Bg、Layerの小さいオブジェクト、大きいオブジェクト、[BookのUI](UI.md) が重なります。

| Type | 用途 | 主な設定 |
| --- | --- | --- |
| Character | 立ち絵と表情を組み合わせる | Character Id、Base Name、Expression Name、Accessory Name |
| Main Text | 本文、話者、固定のテキストウィンドウを表示する | Text、Speaker、Text Window |
| Sub Text | 見出しや効果音の文字を置く | Text、Font、Font Size、Font Color |
| Image | 画像を1枚表示する | Image |
| [Video](#video) | 動画を画面全体に1回再生する | Video、Duration、Mute |
| General | Godotのシーンをそのまま演出に使う | Scene、Capture Size |

- **Name** はBlock内で重複しない名前にします。台本と詳細設定はBlock IDとこの名前で対応します。
- **Layer** は0から始まり、1つの番号に1つのオブジェクトを置きます。最初のMain Textの標準値は20です。Inspectorの見出しをドラッグしても描画順は変わりません。
- **Transform** は位置、拡大率、回転、反転を決めます。通常のオブジェクトでは位置0が中央です。位置の単位は[表示領域と素材寸法に応じた相対値](core/CoreLayout.md)です。
- **Editor Visible** は配置プレビューにだけ作用します。Main Textでは本文だけを隠します。再生すると各オブジェクトが指定時刻に現れます。

## Video

1. **Objects → Video → + Add Object** で追加します。**Block Timeline** の **Add Object** からも選べます。
2. **Content → Video → Choose…** で `Resources/Assets/Video/` 内のMP4またはOGVを選びます。ファイルを素材欄へドラッグしても設定できます。
3. **Block Timeline → Play** で確認します。編集時と **Reset** 後は先頭フレームを表示します。

| 形式 | 映像 | 動画内の音声 | 確認用の2秒動画 |
| --- | --- | --- | --- |
| `.mp4` | H.264推奨。HEVCは環境依存 | AAC | [MotionAudio.mp4](../Resources/Assets/Video/MotionAudio.mp4)（H.264とチャイム音） |
| `.ogv` | Theora | Vorbis | [Motion.ogv](../Resources/Assets/Video/Motion.ogv)（無音） |

MP4は同梱の[Native Video](../addons/native_video/README.md)が直接再生します。拡張の追加時にGodotを開いていた場合は、作業を保存してプロジェクトを開き直してください。MP4が選択肢に出ないときは、Godotの出力で `native_video.gdextension` の読み込みエラーを確認します。

このプロジェクトではGodot 4.6.1のForward+を使います。macOSではMetal、WindowsではMedia Foundation、LinuxではGStreamerなど、環境ごとに必要な機能が異なります。OpenGLのCompatibilityレンダラーは拡張の対象外です。[対応環境と制約](../addons/native_video/README.md#known-limitations)も参照してください。

初期配置ではBlockの幅と高さに合わせて映像を伸縮します。縦横比が異なる場合は画面と同じ比率の動画を用意すると、元の形を保てます。Layerをキャラクターや本文より小さくすると、背後に動画を流せます。Transform、Fade、Slide、Quake、Editor Visibleも他のオブジェクトと同じように使えます。

**Duration** は動画の再生時間を秒で表示する読み取り専用の欄です。素材を選ぶと自動で決まります。たとえばStart Offsetが0.3秒で動画が2秒なら、映像はBlock開始から2.3秒後に終わります。並行する演出が長ければTimelineのバーはその終了まで伸びます。動画が先に終わった場合やWait中は最終フレームを保ち、次のBlockに移ると動画を解放します。

動画の音声も標準で再生します。**Mute** をオンにすると、その動画だけを消音できます。映像のFadeは音量に影響しません。音量やフェードを別に設定したいときは動画を消音して[Segmentの音声操作](Audio.md)を使ってください。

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

- Blockの途中に間を作るには、次のオブジェクトの **Start Offset** を遅らせます。進行中の演出は続きます。
- 最後の画面を保つには **Playback → Wait** を設定します。すべての演出が終わった後に一度だけ加算されます。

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
- 同じデザインを使い回すには、ウィンドウ名ごとに[既定値を登録](BookTextSync.md#デフォルトと詳細設定)します。

## キャラクターと素材

素材欄の **Choose…** から選べる範囲はBgが `Resources/Assets/Bg/`、Imageが `Resources/Assets/Image/`、Videoが `Resources/Assets/Video/`、キャラクターが `Resources/Assets/Fg/` です。フォント、マスク、話者画像、ウィンドウ画像、Generalのシーンは `Resources/` 以下から選びます。

1. 下部の **Character Settings → Scan Fg** でキャラクターごとの `base`、`ex`、`ac` にあるPNGを登録します。初期ラベルは拡張子を除いたファイル名です。再走査しても既存のラベルや並び順は維持します。
2. 各リストの **Label / Material / Condition** で名前、素材、条件を設定します。同名ラベルは上から調べ、条件が空欄の最初の行を選びます。条件式を入力して保存できますが、評価処理は未実装です。
3. BlockのCharacterで人物と各パーツのラベルを選びます。`[clear]` はそのパーツを隠します。**Set Current as Defaults** で拡大率、回転、Y位置、パーツの組み合わせを登録できます。Xの初期値は中央です。

Book固有のデータベースがあれば優先し、未指定時は共通の `Resources/CharacterSettings.tres` を使います。既定値は人物を選んだときに反映されます。

## キャラの自動切り替え

連続するBlockで **Name** と **Character ID** が同じ場合、使用素材かTransformが変わると表情や姿勢を滑らかに切り替えます。新しい絵のStart Offsetを基準に、新しい絵を0〜0.2秒で表示し、古い絵を0.15〜0.25秒で消します。

切り替えの実時間は0.25秒で、Timelineには0.3秒と表示します。変更先に手動のFadeがある場合はその設定を優先します。直前にFade Outした人物は再表示しません。

## Bg

**Bg Image** が遷移先です。同じ背景が続くときは切り替え時間を省きます。空にすると透明に戻ります。**Fade Duration** が0秒なら即時に切り替わります。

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
