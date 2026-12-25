# UIの識別と状態管理

## 対象 ID

| Inspector | Core の target_id |
| --- | --- |
| All UI | `.` |
| Seek Bar | `SeekBar` |
| Custom | `UILayer/Root` からの相対パス。例は `Buttons/決定` |

`Core/UI/UiCommand.gd` が対象 ID、動作、フェード時間、本文ウィンドウとの同期指定、ウィンドウのラベルを値に変換する。Custom の `.` と All UI、Custom の `./SeekBar` と Seek Bar は同じ対象になる。空パス・絶対パス・Root より上へ出るパスは無効。途中のノードが存在するか確認できるよう、正規化で表記が変わった場合は元の文字列を `lookup` に残す。Godot 側は実際の Control を解決し、別名でも同じ Control なら同じ相対パスで Core へ渡す。

対象が存在しない場合や Control 以外の場合、命令による表示変更は行わない。 Block の時間計算は Window 同期と命令時間で決まる。ID はパスに基づくため改名や親の変更には追従しない。変更時は Custom の選択を見直す。

## 状態と再生

`Core/UI/UiState.gd` は UILayer ごとに1つあり、すべての Block で共有する。スナップショットの各値は Control 自身の可視状態と modulate の RGBA。親による非表示や不透明度の継承はレンダラーが扱う。

```json
{
  ".": {"visible": true, "modulate": [1, 1, 1, 1]},
  "SeekBar": {"visible": true, "modulate": [1, 1, 1, 0.5]}
}
```

- `begin()` は初回変更前の値を保持し、対象ごとに最新の命令番号を登録する。Show は表示して不透明度を1にし、Hide は不透明度を維持する。Fade In は0、Fade Out は1から表示を始める。
- `step()` は最新の命令だけを進め、`Core/Block/UiTiming.gd` で不透明度と Fade Out 完了時の非表示を評価する。継続時間0でも開始と最初の更新を区別する。リセットや復元で失効した番号は再利用しない。
- `capture()` は独立した値のコピーを返す。`restore()` は現在のツリーにもある対象だけを復元する。別のツリーへ JSON 経由で復元した後も、`reset()` は復元先の元の状態へ戻す。
- `mark_section()` は先行 Section から受け継いだ状態を記録する。Seek 時は `rewind_section()` でこの状態に戻し、[BookModel](CoreBook.md) が並べた先行命令を終了時刻まで適用してから、移動先の Segment を開始する。
- `Runtime/Godot/Block/CoreData.gd` と `Runtime/Godot/Book/BookCoreData.gd` が編集値を取得する。Block の再生フレームと Seek 命令は対象と動作を含み、適用時に元の Resource 配列を引き直す必要がない。

## Godot との境界

`Runtime/Godot/UI/UILayer.gd` が Control の検索、Color の変換、表示への反映、Seek Bar の入力と配置、エディタの保存通知を受け持つ。`begin_command()` と `step_command()` も値に変換して同じ処理を使う。`capture_state()` は上記の辞書を返す。再生中の命令番号やエディタ状態はスナップショットに含めない。

シーン保存時には `authored()` の結果を一時適用する。TXT同期で保存通知が入れ子になる場合も、最初の保存開始時だけ現在値を取り込み、最後の保存終了時だけプレビューを戻す。

## シークバーのプレビュー

`Core/UI/SeekPreview.gd` が、行き先の区間から番号、文字、章名、画像の種類を求める。章名は通った経路をさかのぼって探す。ポインタの位置と区間の対応、表示位置もここで決める。画像はSegmentの番号で示し、描画はRuntimeが担う。[表示の仕様](../UI.md#シークバーのプレビュー)

[Coreの目次](README.md) · [実装](../../Core/UI/)
