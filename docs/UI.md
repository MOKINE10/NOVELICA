# UI Layer / NOVELICA Seek Bar

2026-12-14 更新

## UIレイヤー

Book直下の`UILayer`（CanvasLayer、layer 128）に、コンテンツとは独立したUIを置く。通常のobjのLayerやSubViewport合成より上に描画する。`Root`以下へGodotのButton、Control、Containerなどを追加できる。Section切り替えでもUIノードは作り直さない。

`Templates/Book.tscn`と`BookDemo.tscn`には編集可能なUIツリーを含む。既存BookにUILayerがない場合も自動生成する。`Runtime/Godot/UI/UILayer.tscn`はUIの基本構成。

## NOVELICA Seek Bar

- 必須UI。`UILayer/Root/SeekBar`にHSliderとして配置する。
- 現在のSectionのSegment1〜Nに対応する。Sectionの経路は任意・循環可能なため、Book全体の通し番号にはしない。
- バーの長さをSegment数Nで等分する。Segment1は左端、Segment2は1/N、Segment3は2/Nというように、Segment切り替え時だけ1区間ずつ離散的に進む。Segment内の経過時間やBlock切り替えでは動かない。最後のSegment完了時は右端、Section切り替え時は左端へ移る。
- ドラッグ中はBookの自動進行を一時停止し、離した時に選択Segmentの先頭へ移動する。クリックとキーボードによる変更にも対応する。
- ドラッグもSegment境界にスナップし、シーク先は選んだSegmentの先頭。右端を選ぶと最後のSegmentの先頭へ移動する。Segment途中の秒数へのシークは行わない。
- 移動前の演出を停止して、移動先の最初のBlockから再生する。過去のSegmentにも移動できる。Section終了後は従来のNext Section設定に従う。
- BgはSection開始時の状態と先行Blockから復元する。UIはそのSectionへ入った時点の状態に、先行BlockのUI Controlの完了状態を適用して復元する。
- 標準位置は現在のMain TextのWindow上辺に接し、幅をWindowと揃える。初期値は幅1440、高さ24、位置(240, 756)。
- UILayerの`Follow Text Window`で追従を切り替える。`Text Window Label`が空なら最初のMain Text、指定時はそのラベルを使う。本文のSlide／Quakeには追従しない。対象がないBlockでは直前の配置を保つ。
- 高さは`Seek Bar Height`で変更できる。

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
| Text Window Label | 同じBlockのMain Textを選択。既定の [First Main Text] は最初のMain Text |

**Blockの開始時にUIを消す**には、対象を選び、`Action`を`Hide`、`Sync Text Window Appearance`をオフにする。次のBlockでも非表示は続く。戻したいBlockに`Show`または`Fade In`を設定する。

同期先の候補がなければ`(None)`、以前指定した名前が見つからなければ`(Missing)`と表示する。別のラベルを選ぶまでは保存値を保持する。

親ControlへのShow／Hide、アルファ変更はGodotの階層に従って子孫へ反映する。子自身がHideなら親のShowだけでその設定は解除しない。同期なしはBlock開始時に実行する。Fadeは線形、Fade Inは0→1、Fade Outは1→0で最後にHideする。同一対象への命令は、後から開始した命令を優先する。同時開始なら配列の後の命令を優先する。

同期時の開始時刻は`Main Text Offset + Window Fade Duration`。Window Fadeが無効ならOffset時点で実行する。本文Fadeの完了には依存しない。WindowがFade Outする場合や対象Main Textがない場合は、完全表示の条件を満たさないためその命令は実行しない。UI Fadeの完了時刻もBlockの再生時間に含める。

BookのStopはその時点の表示で停止する。Play Book／ResetはUIの編集時の初期状態に戻す。Bookの下にあるBlockはBlock Timelineからの単独再生でもUIを操作できる。Bookを含まない単独のBlock／Segmentシーンには対象UIレイヤーがないためUI Controlは実行しない。

Block単独再生では、そのBlockが属するSegmentの位置に固定表示する。実行画面でシークするとBlock単独再生を終了し、指定SegmentからのBook再生へ切り替わる。Godotの2D編集画面はUI入力を受けるゲーム画面ではないため、Block Timelineでは表示・演出の確認を行い、スライダーの直接操作はF6などの実行画面で行う。

## サンプルと検証

BookDemoのBell → Segment1 → Block1には、Seek BarをHideしてからWindow Fade完了後に0.2秒でFade Inするサンプルを設定している。BookDemoをF6、またはBook Playbackから再生する。

`tests/test_ui.gd`で同期時間、親子表示、シーク、複製を検証する。`tests/editor_ui_review.gd`は隔離したエディタでInspector、ターゲット選択、保存、プレビューを検証する。

`tests/test_ui_runtime.gd`は実行画面へのマウス入力で前後のシーク、ドラッグ中の一時停止、シーク後のBook完了を検証する。エディタで再生途中に保存した場合も、その時点のUIアルファや一時的なHideを初期設定として保存しない。
