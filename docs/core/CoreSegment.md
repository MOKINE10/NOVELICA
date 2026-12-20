# Segmentの時間配分

## 境界

| 実装 | 担当 |
| --- | --- |
| `Runtime/Godot/Book/SegmentCoreData.gd` | Node / Resource から Segment ID、順序付き Block ID、obj ラベルと Layer の値データを取り出す |
| `Core/Segment/SegmentModel.gd` | ID の空・重複、空 obj、ラベルの空・重複、Layer の負数・重複を検証 |
| `Core/Segment/SegmentPlayback.gd` | データのスナップショット、現在位置、時計、時間配分、Block 開始・更新・Segment 完了の指示、停止・再開始時の古い指示の無効化 |
| `Runtime/Godot/Book/Segment.gd` | Node の表示切り替え、処理権の切り替え、背景 Texture の引き継ぎ、Block Core への接続、シグナル通知、編集・保存ガード |

CoreとAdapterの間ではID、数値、真偽値、配列、辞書を使う。

## データと進行手順

進行と検証に使う入力の構造を示す。

```text
{
  segment_id: String,
  blocks: [
    { block_id: String, objects: [{ label: String, layer: int }, ...] },
    ...
  ]
}
```

1. `start(data)` が入力を検証・複製し、再生位置を先頭前へ戻す。
2. `next_command()` が `start_block` を1件返す。Adapter は前の Block を停止して次の Block を表示・開始する。
3. Adapter が開始済み Block の `get_playback_duration()` を取得し、`acknowledge(token, duration)` に渡す。この値は Block Core が演出・UI・実効 Bg 時間と末尾のWaitから算出したもの。
4. `next_command()` が `advance_block` と、その Block に適用する delta を返す。Adapter が Block を進め、`acknowledge(token)` で時間消費を確定する。
5. Core は残り時間があれば次の指示を返し、全 Block を処理したら `finished` を1回返す。通常フレームは `begin_frame(delta)` で渡し、指示がなくなるまで同様に処理する。

開始直後にも時間0の更新を行う。0秒 Block は有限回の処理で通過し、最後の Block の画像は Adapter が残す。空 Segment は Block を生成せず完了する。大きな delta のうち全 Block の終了後に余った時間は Segment の経過時間へ加算しない。

## 音声を使う場合

`audio_controls` と `audio_lengths` があれば操作と素材長を検証する。Godot側の `AudioSchedule` が、継承した背景、キャラクターの状態、UIの有無を反映したBlockの演出時間とWaitを取得する。`Core/Audio/AudioPlan.gd` はこれを使い、同期先、開始時刻、完了待ちを解決する。`audio_plan` があるときは `acknowledge` がこの計算済みのBlock尺を採用する。

`AudioState` がSegmentの経過時間に沿って各トラックの状態を更新する。先行Segmentの終了時のBGMとAmbientを次の初期値とし、同じ再生を識別する番号も渡す。`AudioSession` は番号が変わったトラックだけを作り直す。シークはセッションを作り直して曲中位置から開始する。[音声操作の仕様](../Audio.md)を参照。

## Block 開始時に継続時間を確定する理由

同じ背景画像なら Bg の待ち時間は0になる。また UI が存在しない場合、UI 命令は再生時間に加わらない。前の Block の背景を引き継いで、Block Core を開始してから、その実効時間を Segment Core に渡すことで、実際の待ち時間が進行に反映される。

Segment Core は Texture の同一性や UI Node の有無を判断しない。現在は Block ごとの演出スナップショットも各 Block の開始時に作る。

## イベント中の停止・再開始

1フレームの全遷移を先に計算して通知すると、途中の `object_started` や `block_started` の受け手が Stop / Play を呼んでも、古い予定が流れ続ける恐れがある。そのため、指示は1件ずつ実行・確認する。

- 指示の token は停止・再開始・プレビューで無効化する。古い token、二重の acknowledge は受け付けない。
- Adapter は Core の generation をイベント呼び出し前後で照合する。
- Block 初期化中に停止した場合、古い `block_started` をその後に通知しない。
- Block 更新中に停止した場合、すでに描画へ適用した Block の時間は戻さず、未確定の Segment の時間は加算しない。
- `segment_finished` の受け手が再開始した場合、新しい再生に古い delta を繰り越さない。
- 指示実行中の再入 `begin_frame()` は無視し、処理中の時間を置き換えない。Stop / Play による再入は可能。

`playing`、`completed`、`current_index`、`elapsed` はSegmentノードからも参照できる。再生制御は`play()` / `stop()` / `preview_block()` / `advance()` を通す。

[Coreの目次](README.md) · [実装](../../Core/Segment/)
