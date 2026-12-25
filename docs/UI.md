# UIとシークバー

## UIレイヤー

Book直下の`UILayer`（CanvasLayer、layer 128）に、コンテンツとは独立したUIを置く。通常のobjのLayerやSubViewport合成より上に描画する。`Root`以下へGodotのButton、Control、Containerなどを追加できる。Section切り替えでもUIノードは作り直さない。

`Templates/Book.tscn`と`Examples/BookDemo.tscn`には編集可能なUIツリーを含む。既存BookにUILayerがない場合も自動生成する。`Runtime/Godot/UI/UILayer.tscn`はUIの基本構成。

## NOVELICA Seek Bar

- 必須UI。`UILayer/Root/SeekBar`にHSliderとして配置する。
- [Groupの分岐](Interaction.md)は未確定の間だけ仮のSegment数を使う。未確定地点以降でバーを離すと再生位置に戻る。作者指定ジャンプで飛ばしたGroupはその区間だけシークできない。Routeが開くとバーを再分割する。
- 現在のSectionのSegment1〜Nに対応する。Sectionの経路は任意・循環可能なため、Book全体の通し番号にはしない。
- バーの長さをSegment数Nで等分する。Segment1は左端、Segment2は1/N、Segment3は2/Nというように、Segment切り替え時だけ1区間ずつ離散的に進む。Segment内の経過時間やBlock切り替えでは動かない。最後のSegment完了時は右端、Section切り替え時は左端へ移る。
- ドラッグ中はBookの自動進行を一時停止し（BGMとAmbientは流れ続ける）、離した時に選択Segmentの先頭へ移動する。クリックとキーボードによる変更にも対応する。
- ドラッグもSegment境界にスナップし、シーク先は選んだSegmentの先頭。右端を選ぶと最後のSegmentの先頭へ移動する。Segment途中の秒数へのシークは行わない。
- 移動前の演出を停止して、移動先の最初のBlockから再生する。過去のSegmentにも移動できる。Section終了後はNext Section設定に従う。
- BgはSection開始時の状態と先行Blockから復元する。UIはそのSectionへ入った時点の状態に、先行BlockのUI Controlの完了状態を適用して復元する。
- 標準位置は現在のMain TextのWindow上辺に接し、幅をWindowと揃える。初期値は幅1440、高さ24、位置(240, 756)。
- UILayerの`Follow Text Window`で追従を切り替える。`Text Window Label`が空なら最初のMain Text、指定時はそのラベルを使う。本文のSlide／Quakeには追従しない。対象がないBlockでは直前の配置を保つ。
- 高さは`Seek Bar Height`で変更できる。

## シークバーのプレビュー

シークバーをドラッグするかマウスを乗せると、行き先の縮小画像、番号、章名をつまみの上に表示します。全体の長さが分からないよう、総数は表示しません。

内容はSegmentのInspectorの **Seek Bar** で設定します。何も設定しなくても、画像と番号が出ます。

| 項目 | 内容 |
| --- | --- |
| Chapter | ここから始まる章の名前。次にChapterを書いたSegmentまで続く。Sectionが変わると引き継がない |
| Seek Label | 番号の代わりに出す文字。歌の区間なら `Song` など |
| Seek Preview | **Auto** は画像を自動で作る。**Image** は指定した画像を使う。**None** は画像を出さない |
| Seek Image | Imageのときに使う画像 |

- Autoでは、Segmentの最初のBlockを、Inspectorで見たままの配置で描きます。動画とGeneralは描かないので、それが中心の区間には画像を指定してください。
- まだ見ていない区間も表示します。先を見せたくない区間はNoneにします。
- 未確定の分岐の中には移動できないため、番号だけを表示します。
- ChapterとSeek Labelは[翻訳](Translation.md)できます。

UILayerの **Seek Preview** をオフにすると、プレビューを出しません。**Seek Preview Width** で画像の幅を変えられます。枠と文字の見た目は、Themeの `SeekPreview` と `SeekPreviewLabel` で変えます。

## 入力部品（UIキット）

`UILayer/Root` 以下に置きます。使い方と変数に入る値は[インタラクション](Interaction.md#選択肢で入力を受け取る)を参照してください。

| ノード | 役割 |
| --- | --- |
| `NovelicaChoice` | 選択肢 |
| `NovelicaPressButton` | 押す、長押し、連打 |
| `NovelicaSlider` | 数値を選ぶ |
| `NovelicaToggle` | 一つまたは複数のオン／オフ |
| `NovelicaTextInput` | 文字や数値の入力 |
| `NovelicaGauge` | 変数をバーや値で表示する。入力は受け取らない |

Gauge以外は、Wait Inputで待つ間だけ表示します。編集中は配置を確認できるよう常に表示し、プレビューの再生中はゲームと同じ条件で隠します。部品が生成するボタンなどは保存せず、UI Controlsの対象にもなりません。

UI Controlsで親や部品を非表示にすると、答えられないまま待ち続けます。Wait Inputの前にShowかFade Inで戻すか、Time Limitを設定してください。シーンツリーの目のアイコンで隠した部品は、待つ間だけ自動で表示します。Gaugeの表示はUI Controlsで切り替えます。

キーボードでは、矢印キーで最初の項目に移動し、決定キーで答えます。押しっぱなしの決定キーで誤って答えないよう、最初はどの項目も選びません。Textは開いた時点で入力できます。

見た目は [InputTheme.tres](../Runtime/Godot/UI/Kit/InputTheme.tres) が初期値です。変えるには、複製したThemeを編集して `Root` か部品の **Theme** に設定します。設定したThemeにない型は初期値で表示します。

| Themeの型 | 対象 |
| --- | --- |
| `InputButton`・`InputToggle` | ボタンと決定・トグル |
| `InputSlider`・`InputField` | スライダー・入力欄 |
| `InputBar`・`InputTimer` | ゲージと進み具合・残り時間 |
| `InputLabel`・`InputList` | 文字・部品の間隔 |

## 再生の操作部品

プレイヤーが使う部品です。`UILayer/Root` 以下に置くと、スクリプトなしで動きます。2つのスライダーは、Bookのない画面に置いても動きます。文字速度のスライダー、隠すボタン、スキップボタンを除き、新しいBookのテンプレートには最初から入っています。既存の作品には自動で追加しません。

| ノード | 役割 |
| --- | --- |
| `NovelicaPlaybackButtons` | 前のSegment、やり直し、一時停止と再開、次のSegment。使えないボタンは無効になる。**Pause Only** で一時停止だけにできる |
| `NovelicaSpeedSlider` | [再生速度](BookPlayback.md#再生速度と一時停止)を7段階から選ぶ。**Names** で各段階の名前を変えられる |
| `NovelicaTextSpeedSlider` | [文字速度](Settings.md)を選ぶ。右端は一度に表示。**Slowest** と **Fastest** で範囲を変えられる |
| `NovelicaClickMark` | [クリックを待っている](Segment.md#クリックで読み進める)間だけ▼を出す。**Image** で画像に、**Movement** で動く幅を変えられる |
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
