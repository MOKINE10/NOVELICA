# ページ、ギャラリー、図鑑と、物語から開く画面

- 日付：2026-12-25
- 状態：実装済み。

## 経緯

[今ある画面のデータ化](2026-12-25-game-screens-data.md)に続く、[UIの仕様](../UiSpec.md#実装の順番)の4段目。利用者の「すすめて」で着手した。

## 変更

- `Screens.json` に `Gallery`、`Encyclopedia`、`pages`、`ending_page` を加えた。デザインは各2種類。
- 絵を全画面で見せる `ShowImage` と、Function `Open Screen` を加えた。
- 編集用のシーンに、項目とページの一覧を加えた。
- 画面を開いている間の右クリックで戻れなかった不具合を直した。以前からある画面でも起きていた。削除モードでは、先に削除モードを終える。
- `BookmarkDemoLunch` の最後に、変数 `demo_cleared`（Shared）の更新と `Open Screen` を加えた。GameDemoで解放の条件を試すため。`BookmarkDemo` には図鑑がないので、そのまま進む。

## 判断

- ページを出す場所は `buttons` だけで決める。ページ側にも設定を持つと、二か所で食い違うため。
- 物語の後のページは、既定のボタンから外した。題名のボタンを出すときは `buttons` に書く。
- `actions` は一つだけにした。編集用のシーンで表せない組み合わせがあると、保存時に失われるため。
- 画面がないときに `Open Screen` で止まらないよう、受け手が開くと答えたときだけ待つ。
- `Open Screen` は、ブックマークから再開すると同じ場所でもう一度開く。開いたことは記録しない。

## 確認

Godot 4.6.1のコピー上で、[画面のテスト](../../tests/test_screens.gd)、[編集のテスト](../../tests/editor_screens_review.gd)、[Functionの編集のテスト](../../tests/editor_interaction_review.gd)を含む111件が通りました。以前からある60画面は画素まで一致し、書き出したmacOSのアプリで再生したSuKawaiiの映像と音も変わりません。GameDemoの各画面を2種類のデザインで表示し、エディタの画面と、アプリに書き出したGameDemoのタイトルまでを実際に確認しました。

未確認：マウスでの編集の操作感、ゲームパッドでの操作とスクロール、別のランタイムでの再現。

## 次の作業者へ

- 5段目は `Panel`、`List`、`InputPanel`、`FreeMap`、`Toast`、`Form`。`Gallery` と `Encyclopedia` を `UI.json` の部品にするのもここで扱う。
- `BookmarkDemoLunch` を保存し直したため、`Book.json` と `Windows.json` に内容の変わらない差分がある。
