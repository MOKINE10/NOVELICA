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

`AudioState` がSegmentの経過時間に沿って各トラックの状態を更新する。先行Segmentの終了時のBGMとAmbientを次の初期値とし、同じ再生を識別する番号も渡す。`AudioSession` は番号が変わったトラックだけを作り直す。シークでは同じ曲だけを残し、ほかは曲中位置から開始する。[音声操作の仕様](../Audio.md)を参照。

## 再生速度

`next_rate` は現実の1秒あたりに進む作品の時間で、[PlaybackSpeed](../../Core/Book/PlaybackSpeed.gd)が段階から求める。`start_block` を返す時点の値をそのBlockの `rate` とし、途中では変えない。`fixed_speed` がtrueのBlock（動画を含むもの）は常に1とする。

`begin_frame` に渡すのは現実の時間、`advance_block` の `delta` と `elapsed` は作品の時間。`on_start` と `on_end` の待ちは現実の時間で進む。`total_elapsed` は使った現実の時間で、親のSectionが余りを次へ回すために使う。

`AudioState` も `rate` を持つ。Voiceの位置は作品の時間、BGM、Ambient、SEの位置は現実の時間で進み、開始時刻と音量のフェードは作品の時間に従う。1以外の速度を使った後は、BGMの位置が事前の計画とずれるため、次のSegmentでは計画の初期値ではなく実際の位置を引き継ぐ。

別のSegmentへ移動するときは、`carry()` でBGMとAmbientを預かり、`adopt(plan)` で移動先が使わない曲を外す。残った曲は次の `start(plan)` で位置と識別番号を保ち、音量だけを計画に合わせる。以後は上と同じく実際の位置を引き継ぐ。

ループする曲は `loop_start` と `loop_end`（秒）を持つ。先頭から `loop_end` まで進んだあと、`loop_start` へ戻る。`AudioPlan` が省略時の0をファイル末尾に直すので、`AudioState` では常に実際の秒数になる。

声の伸縮は[TimeStretch](../../Core/Audio/TimeStretch.gd)が担う。約0.03秒の断片を重ねて並べ直し、前後0.008秒の範囲から波形が最もよくつながる位置を探す（WSOLA）。入出力はチャンネルごとの数値配列で、全チャンネルを同じ位置で切る。

## クリックで読み進める

Segmentの `click` がtrueなら、最後のBlockの終わりでクリックを待つ。途中のBlockは時間で進む。Blockの `hold` は、そのBlockの終わりで待つ印で、Adapterが最後のBlockと `Wait For Click` のBlockに付ける。`read` は、読者の文字速度で出す本文を持つ印で、`rate` を1とする。

Adapterは `acknowledge(token, duration, texts, settled)` で、`read` のBlockの各本文の `start`（Block先頭からの秒数）と `plan` を渡す。`plan` は[Typing](../../Core/Text/Typing.gd)が作る、各文字が出る時刻である。[Reading](../../Core/Text/Reading.gd)が、出した文字数を決める。`settled` は、文字送りと音を除いた演出が終わる時刻で、これと本文がそろえばクリックで次へ進める。

- 待つBlockの時計は終わりの直前で止まり、その後の時間は `wait_elapsed` に入る。`advance_block` の `held` がその時間で、Adapterは `AudioState.hold(held)` でBGMとフェードを進める。
- 途中の `click()` は、次のフレームで、待つBlockの終わりまで `hurried` 付きの `advance_block` を続けて返す。間のBlockも順に始めるので、UIや変数の結果は時間で進んだ場合と同じになる。Adapterは `AudioState.skip_to(elapsed, -1, true)` で、話している声だけを残す。
- `skip` を持つオブジェクトのあるBlockでは、そこで止まる。
- 待っているときの `click()` は、`skipped` 付きの `advance_block` で残りを一度に進め、Blockを出る。Adapterは `AudioState.skip_to(elapsed)` で声を止め、鳴る前のSEを除く。
- どちらも `total_elapsed` は増えない。
- `AudioPlan` は、待つBlockより後のBlockに付いた音を、そのBlockが終わる前には鳴らさない。

自動で進むBlockの文字送りは[BlockPlayback](../../Core/Block/BlockPlayback.gd)が扱う。`typing` に開始時刻と長さを渡すと、Blockの尺に含め、`typed` に0〜1の進み具合を返す。

## 動画を飛ばす

各オブジェクトの `skip` は条件の式で、動画だけが持つ。飛ばせない動画は空文字、いつでも飛ばせる動画は `"true"`。Coreは動画を知らず、`skip` を持つオブジェクトがすべて成り立つBlockを「飛ばせる」とみなす。

- `can_skip()` は、Block開始から0.5秒が過ぎ、クリックを待つ本文がなく、条件が今の変数で成り立つときにtrueを返す。
- `skip()` の後の最初のフレームで、`skipped` 付きの `advance_block` が残りを一度に進める。`total_elapsed` は増えない。
- この指示にはBlock開始時刻の `cut_from` が付く。Adapterは `AudioState.skip_to(elapsed, cut_from)` で、声と、その時刻以降に始まったSEを止める。次のBlockに先行して鳴る声は残す。
- `skip_to` は、飛ばした時間の分だけ音量のフェードを進め、BGMの再生位置は進めない。聞こえている曲は途切れないため。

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
