# Blockの時計と演出評価

## 責務

| 実装 | 担当 |
| --- | --- |
| `Runtime/Godot/Block/CoreData.gd` | Godot の編集用 Resource を数値・真偽値・文字列・配列・Dictionary へ変換 |
| `Core/Block/BlockPlayback.gd` | 入力のスナップショット、再生時計、Offset 開始、obj ごとの経過時間、演出時間、UI 命令の開始順、Bg 進行率 |
| `Core/Effects/ObjectEffects.gd` | Fade / Slide / Quake / Main Text Window Fade の時刻評価と演出時間 |
| `Core/Effects/QuakeMotion.gd` | 指数減衰・正弦波・ゼロ交差終了計算 |
| `Core/Block/UiTiming.gd` | Window 出現同期、UI 命令の継続時間、UI Fade 値 |
| `Runtime/Godot/Block/Block.gd` | Godot Adapter と編集用 Node。素材・表示 Node の生成、Core への入力、結果の反映、シグナル通知 |
| `Runtime/Godot/Obj/NodeObj.gd` / `Runtime/Godot/Block/MainTextObj.gd` | `apply_effect_state()` で Core の結果を適用。本文・Window・Speaker の合成構造を維持 |
| `Runtime/Godot/UI/UILayer.gd` | UI の実体・NodePath の解決、Core の可視状態と RGBA の反映 |

Core の実装は `RefCounted` を利用する GDScript であり、まだ Godot なしで実行するライブラリではない。Core の入出力には Node、Resource、Texture2D、PackedScene、Tween、NodePath を渡さない。Core から Adapter や Editor を参照しない。

## 入出力

`BlockPlayback.start(data)` は以下の Dictionary を複製して保持する。編集用データと再生中の状態は共有しない。

- `block_id` は再生対象のBlockを識別する。
- `objects` は`CoreData.entry_data()` の結果の配列。空欄は `null` として元の配列位置を保持する。各要素はユニークラベル、Offset、Layer、種類、演出設定を持つ。
- `bg_duration` はAdapter が同一画像かどうかを判定した後の実効遷移時間。
- `wait` は末尾の保持秒数。省略時は0。最後の演出、同期 UI、背景がすべて終わる時刻 `hold_start` に一度だけ足す。Timeline は同じ計算から `entry_durations` と演出のない区間 `gaps` を取得する。
- `changes` は新しいキャラの配列位置から直前の配列位置への対応。`Core/Block/CharacterTransition.gd` がラベル、CID、素材の同一性、Transform、手動 Fade を確認する。Godot 側は同じ画像を指す別名を解決し、旧絵を合成・解放する。
- `ui_commands` は対象 ID、Action、Fade Duration、Window 同期指定、Window ラベル。UI が存在しない Block では空配列。

素材、本文、フォント、General Scene、Window レイアウトの編集データはAdapter の Resource スナップショットに残す。`objects` は完全なコンテンツ形式ではなく、Block 再生に必要な演出データである。Layer の描画順への適用も Adapter が担当する。

`advance(delta)` は `elapsed`、`bg_progress`、`started`、`objects`、`transitions`、`ui` を返す。

- `transitions` は Offset から新絵の Fade In（0〜0.2秒）と旧絵の Fade Out（0.15〜0.25秒）の不透明度と終了を返す。Timeline の表示は0.3秒。再生時計は0.25秒を使う。直前のキャラが退場済みなら旧絵を作らない。

- `started` はBlock ID＋obj ラベル、互換用の配列 index、指定 Offset。同時開始は元の配列順を保つ。
- `objects` は開始済み obj の位置パラメータ、Scale、Rotation、Flip、Alpha、Window Alpha、Quake の X/Y 変位、演出中フラグ。
- `ui` は元の命令 index、開始フレームか、命令の経過時間。時刻順、同時刻なら元の配列順。

返却した演出状態を変更しても内部状態は変化しない。負数・非有限の delta は時計を変更せず空 Dictionary を返す。`duration` は上位の Segment が参照する。単独 Block は演出時間を過ぎても完了や自動非表示を発行せず、最後の表示を維持する。

## 動画の時計

[Video](../Block.md#video) はAdapterから素材長 `video_duration` を秒で受け取る。CoreはStart Offsetからの経過時間を動画の長さまでに制限した `video_position` と、終了を表す `video_finished` を返す。動画と演出の所要時間の最大値をオブジェクトの尺とする。BlockのWaitや後続の音声操作の同期時刻にもこの尺を使う。

動画の比率は `PictureFit.shown` で計算し、表示範囲と余白を同じ描画領域で合成してから演出を掛ける。

Godot側は `VideoStreamPlayer` をNodeObjの描画領域に置き、再生開始時と時計のずれが0.12秒を超えたときに再生位置を合わせる。終了時は最終フレームを保つ。動画の音声は映像の再生に従い、SegmentのChannelを消費しない。WebMは消音して1回更新し、一時停止で先頭を保持する。終了時に巻き戻される場合は末尾から少しずつ手前に戻って表示できるフレームを探す。MP4では拡張の0秒シークが非同期のため、先頭フレーム内の正の時刻を指定し、消音した状態で1回だけ読者を更新してプレビューを作る。終了時も同じ方法で最終フレームを表示する。

## 表示と寿命

表示対象の Block にだけ描画ノードを作る。初回表示と再表示で VP を1回更新し、その後は表示中のみ更新する。非表示の Block で `get_object()` が null になる場合がある。編集データには `objects` を使う。Main Text の本文 Fade は話者名と話者画像にも適用し、Window Fade は合成後に1回掛ける。

## 演出の境界

- 開始時刻ちょうどではFadeは初期の不透明度、Slideは保存された配置を使う。経過時間が正になると補間値を適用する。0秒のFadeも最初の正の更新で完了する。
- Quakeは軸ごとに終了し、位置に加えた変位を0に戻す。Jitterは更新ごとに乱数を使う。
- 演出状態を表示に反映した後に `object_started(index, offset)` を通知する。

[Coreの目次](README.md) · [実装](../../Core/Block/)
