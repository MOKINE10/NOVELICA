# 場面選びのSizingの保存

2027-01-02、Claude Code。[仕様](../UiSpec.md)・[互換性](../CorePortingLog.md#sizingの保存)

A01のアンケートを元のUnity版に合わせる中で見つかった3件のうちの1件。

## 変更

- **Sizingの保存**　`sizing` のスクリプト上の初期値は `Fit Node` で、場面選びなどは `_init()` で `Design` に変えている。Godotは初期値と同じ値をシーンに書かないので、`Fit Node` が消えていた。初期値を変えると既存作品の部品すべてに影響するため、その場合だけ書かれる `fits_node` を `KitControl` に加えた。初めから `Design` の部品は、`_init()` で `begin_designed()` を呼ぶ。Inspectorで選べるのは場面選びと起動スライドだけで、ほかの部品（Form、Toastなど）では普段の操作では起きない。

## 保留

選んだ番号を順位のボタンの下に出す件は、利用者が「根本的な課題がある気がする」として保留にした。元のUnity版は、ボタンのイベントから `SetBlockNum` を呼び、スライダーの値を下のTextへ直接書いている。検討した案は、専用の番号欄、窓の中の文字に `{answer_名前}` と書く形、番号を選んだときのイベントからSet Textへつなぐ形の3つ。場面選びは `value_changed` を出すことになっているが、`current_value()` が空のままなので実際には出ない。これも番号の件と一緒に決める。

## 確認

`tools/run_tests.sh` は通過 180 / 184。落ちた4本（`editor_player_review`、`test_screen_elements`、`test_ui_data`、`test_story_parts`）は、新しい `fits_node` が「UI.jsonに入らない値」の一覧に出ていたため。`UiElements` の一覧から外し、4本と、UIに関わるテストを走らせ直して通った。直した後の全体の再実行はしていない。

A01のコピーで、`Books/A01.tscn` を保存して開き直しても、4つの場面選びは `Fit Node` のままだった。

未確認：実機。A01の本体にはまだ入れていない。
