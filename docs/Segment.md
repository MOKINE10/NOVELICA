# NOVELICA Segment再生（初期実装）

更新日 2026-12-14

Bookシステムの最初の到達点は、Segmentを再生すると、その中のBlockが順番に自動再生されることとする。単一Blockの編集・演出には既存のアルファ版を使用する。

## 試し方

1. `Examples/SegmentDemo.tscn`を開く。
2. ルートの`SegmentDemo`を選択する。
3. 下部の`Segment Playback`で`Play Segment`を押す。Inspectorの`Play Trigger`でも開始できる。
4. エーコとスウの会話がBlock1〜Block5の順に自動再生する。最後のBlockの演出が終わると完了し、その表示を保持する。

このデモは`Autoplay`がオンなので、F6（現在のシーンを実行）でも自動再生する。プロジェクト全体の起動シーンは変更していない。

`Stop`で現在位置に停止し、`Play Segment`で先頭から再再生する。`Reset`は最初のBlockの配置プレビューへ戻す。一覧のBlockを選ぶと、そのBlockの配置プレビューと既存Inspector／Block Timelineで編集できる。Block Timelineの`Play`はSegment再生を止め、選択Blockだけを再生する。

## 構成と編集

```text
Segment（Runtime/Godot/Book/Segment.gd）
├─ Block（Runtime/Godot/Block/Block.gd）
├─ Block
└─ Block
```

SectionのInspectorからSegmentを追加し、SegmentのInspectorで子Blockを編集する。Sceneツリーの子の順序が再生順であり、ノード名やIDの文字列順では決めない。並べ替え・追加・削除やBlock設定の変更は再生を停止し、次の再生で反映する。

Segment直下のBlockノード名は、必ず並び順に`Block1`、`Block2`…とする。読み込み・追加・削除・並べ替え・Undo／Redo後に自動で振り直す。手動で別名に変更しても連番へ戻す。番号は表示用であり、内部のランダムIDは変更しない。`Block1`等はBlock用の予約名とし、同名の補助ノードがある場合は補助ノードに`_Aux`を付けて区別する。

SegmentとBlockは自動生成されたランダム文字列IDを持ち、シーン保存・再読込・並べ替えでも維持する。[BookのTXT保存と再読込](BookTextSync.md)でもIDを維持する。Inspectorの`Add New Block`は新しいIDを発行して直後に複製する。Godot標準の複製は保存済みIDも複製するため、Blockの追加にはこのボタンを使用する。既存の重複IDは黙って修正せず再生前にエラー表示する。

Segment再生前に、Block IDの重複、空のobj、objラベルの空欄・重複、負のLayer・Layer重複を検証する。ラベル・Layerの一意性は各Block内で判定する。既存Blockを単独で編集・再生する場合の同一Layer許容仕様は変更していない。

## SegmentのInspector操作

SceneツリーでSegmentを選ぶと、Book全体のTXT操作の下に追加・コピー・貼り付け・削除の操作が並ぶ。

- `Add New Segment` は、選択中のSegmentのすぐ後ろに、全Blockを元の順番で複製する。通常クリックは `Objects Only` で、各Blockの配置とBg画像を保ち、演出・タイミングを初期化する。演出ごと複製する場合は隣の ▾ で `Duplicate All` を選ぶ。詳細は[複製範囲](Block.md#複製範囲)を参照。Segmentと全Blockに新しいIDを発行し、ノード名を連番に振り直す。Segment単体のシーンルートではこのボタンは無効。空のBlock1から始める場合は[SectionのAdd Segment](Section.md#sectionからの編集操作)を使う。
- `Copy` はAutoplay、Clip Contentsと、順番を含めた全Blockの設定をコピーする。Bg、obj、演出、UI Controls、Wait、Inspectorの表示順も含む。Block用とは別に保持し、コピー後に元の設定を編集してもコピー内容は変わらない。
- `Paste` は別のSectionでも使える。確認画面で対象名とBlock数の変化を確認し、`Overwrite` で上書きする。貼り付け先のSegment IDと位置を維持する。Blockは先頭から順に既存のIDを使い、不足分に新しいIDを発行し、余った末尾のBlockは削除する。キャンセル時は変更しない。
- `Delete` は確認画面で対象のパスと配下のBlock数を表示する。`Delete` でSegmentを全Blockごと削除し、残りを連番に振り直す。`Cancel` では変更しない。削除後は次のSegment、末尾なら前のSegment、最後の1件なら親Sectionを選択する。シーンルートでは削除ボタンは無効。

追加・貼り付け・削除はそれぞれ1回のUndoで元に戻せる。Redoでも発行済みのIDを維持する。

## 自動進行

Blockの所要時間は次のように決める。[Waitの使い方](Block.md#wait)も参照。

```text
max(
  背景遷移時間,
  各表示objの Start Offset + 有効な演出の最長時間,
  実行するUI命令の開始時刻 + 所要時間
) + Block末尾のWait
```

- Fade・Slide・Quake・Main TextのWindow Fadeと[キャラの自動切り替え](Block.md#キャラの自動切り替え)を対象とする。自動切り替えの0.25秒も最長時間の計算に含める。
- Quakeは減衰なしの停止時刻補正を含む実際の時間を使用する。
- Bgは直前のBlockの画像から現在の画像へ遷移する。同一画像（両方空の場合も含む）なら遷移時間は0とする。
- 指定秒数に達すると次のBlockを開始する。長いフレームで余った時間は次のBlockへ引き継ぐ。
- 演出もOffsetも背景遷移もWaitもないBlockは0秒で処理し、入力待ちや暗黙の読書時間を追加しない。空のSegmentも即座に完了する。
- 一般objのシーン内部の独自アニメーション時間は自動検出しない。NOVELICA側で指定された演出時間のみを使う。
- 最後のBlockで`segment_finished(segment_id)`を1回通知する。最後の表示は保持する。
- クリック／決定入力による進行・演出スキップは今回の仕様に含めない。

Block自体は他のBlockを呼ばない。SegmentがBlockの共通時計を進め、完了を判断する。既存の単一Block再生では演出完了後も表示・再生状態を保持する。

キャラの切り替えは、連続再生ではSegment境界やBookのNext Sectionを越えて直前のBlockの確定設定を参照する。空のSegmentは飛ばし、キャラのいないBlockを挟んだときは引き継がない。BlockやSegmentの単独再生、シークでは、同じSection内で直前にあるBlockの設定を使う。Sectionの先頭から単独再生するときは前回終了時のキャラを持ち込まない。

各Blockのobjは毎回設定し直す。Bgの遷移元は直前のBlockから自動取得し、同じ画像なら再フェードを省く。先頭Blockは透明から開始し、再再生時も前回の最終Bgを持ち込まない。Bg Imageが空のBlockは「前の画像を維持」ではなく透明への切り替えとして扱う。

## Book側への接続

Segment間は任意条件で進み、デフォルトは自動進行とする。[Section](Section.md)で複数Segmentの選択・自動呼び出しに対応した。条件評価は今後の開発対象とし、現段階ではSectionのAuto Advanceをオフにして外部からnext_segment()を呼ぶための入口を用意している。

TXT／JSON入出力、Section／Book階層の編集、Window Settings、キャラ内Size／Posプリセット参照はまだこの再生器に接続していない。[Book仕様書](Book.md)の設計と、今回の実装範囲を区別する。

## 検証

`tests/test_segment.gd`で順次再生、余剰時間、Offset、本文／Window Fade、Quake、背景のみ、0秒・空Segment、停止・再再生、ID保存、並べ替え、重複検証、編集中断を確認する。

`tests/editor_segment_review.gd`は隔離コピーに一時EditorPluginとして登録する。エディタ内の再生、Stop／Reset、Block選択、既存Inspector／Timelineとの連携、並べ替えを確認する。通常のプラグインには登録しない。
