# 失敗するテストの修正

2026-12-23・Claude Code・基準コミット `e892a65`

テストだけを修正しました。Core、Runtime、アドオン、保存形式、作品に変更はありません。

## 変更

| ファイル | 原因 | 対応 |
| --- | --- | --- |
| [test_scenario_composition.gd](../../tests/test_scenario_composition.gd) | `33003d7` で加わった `video` と `video_mute` が、動画機能より前に記録した期待値にない | 2項目が初期値のときだけ比較から除く。[test_scenario_compatibility.gd](../../tests/test_scenario_compatibility.gd) と同じ方式 |
| [editor_audio_review.gd](../../tests/editor_audio_review.gd) | 0.5秒後に鳴るSEを42フレーム後に判定していた。ヘッドレスでは約0.43秒で過ぎる | Segmentの再生時刻が0.7秒になるまで待つ |
| [editor_block_review.gd](../../tests/editor_block_review.gd) | エディタが起動時に自動で開くメインシーンが、テスト対象より後に開くことがある | スキャンが終わり、最初のシーンが開くまで待ってから `_run()` を呼ぶ。上限は10秒 |

最後の問題では、`editor_book_text_review` がコピー内の `Books/SuKawaii.tscn` を書き換えていました。起動時のシーンが開くのは30〜74フレーム目で、各テストの `settle(40)` では間に合わない場合があります。`editor_block_review.gd` はほかのエディタ検証の継承元なので、対応は全体に効きます。

## 確認

macOS、Godot 4.6.1、ヘッドレスで、プロジェクトのコピーを使いました。

- `tests/test_*.gd` 46本がすべて成功
- `tests/editor_*.gd` 30本がすべて成功（4並列で約85秒）

## 未確認

- 実画面でのエディタ検証。画像の保存や音声出力の波形など、ヘッドレスでは省略される判定があります。

## 次の作業者へ

- エディタ検証は作品を保存します。必ずテストごとに別のコピーで実行してください。`addons/` に一時プラグインを作り、対象のテストを `extends` したスクリプトを `project.godot` で有効にして、`godot --headless --editor --path <コピー>` で起動します。`HOME` も一時フォルダに変えると、個人のエディタ設定に影響しません。
- ヘッドレスでは `Parameter "t" is null` が出ます。描画しない環境で画像を取得するためで、判定には影響しません。
- 一部の検証で `Inconsistent redo history` が出ます。判定は成功しており、原因は未調査です。
- 期待値の `tests/fixtures/*_4_6_1.json` は旧版の挙動の記録です。現在の出力で上書きしないでください。
- `Books/InteractionDemo/UI.tscn` と `Examples/InteractionDemo.tscn` の未コミットの差分は、この作業より前からあるものです。
