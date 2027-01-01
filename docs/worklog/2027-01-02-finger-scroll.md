# 一覧の指でのスクロールと未入力の知らせ

2027-01-02・Claude Code。起点は `e399d41` と[つかめる範囲](2027-01-02-grab-height.md)。Androidの実機で、A01のアンケートの `You` を入力しても未入力扱いになって進めない、という利用者の報告を調べた。

## 見つけたもの

- **指でスクロールできない**　Godotのボタンは指の動きを親に渡さないので、`Dropdown` の一覧をなぞっても動かなかった。A01の学年は15項目あり、初めに見えない項目を指で選べなかった。なぞっても何も選ばれず、一覧は開いたまま残る。
- **知らせが消えない**　`missing_element` は、答えがそろっても、次へ進むまで出たままだった。
- **答えが見えない**　A01の `Style.json` の不足で、選んだ直後の文字が白地に白だった。A01側で直した。作品のスタイルで `normal` の文字色だけを変えると、`focus` は共通のスタイルの色のままになる。

値そのものが失われる状況は、マウス、模擬のタップ、キー、エディタのControllerのどれでも再現しなかった。

## 変更

- `FingerScroll.gd` を加えた。`KitControl._button()` と `DropdownBox` のボタンが、`ScrollContainer` か `NovelicaList` の中に入ったときだけ、`mouse_filter` を `PASS` にし、`scroll_deadzone` を20にする。スクロールの外のボタンは変えない。
- `NovelicaList` は、20pxを超えて動いたら `NOTIFICATION_SCROLL_BEGIN` を送り、指の下のボタンを押したことにしない。
- `NovelicaInputPanel` は、知らせを出している間だけ答えを毎フレーム調べ、そろったら消す。
- `DropdownBox` の一覧を閉じた直後に二つ目の押下が届いたときの、スクリプトのエラーを防いだ。

[互換性の記録](../CorePortingLog.md#指でのスクロール)

## 確認

- `test_finger_scroll` を加えた。変更前のエンジンでは失敗する。
- A01のコピーで、1600×720、gl_compatibility、模擬のタップにより、スクロールした先の学年を選んで次のページへ進めた。
- `test_export_files` を除く140本がすべて通った。

## 未確認

- Androidの実機。
- `Form`、`BookmarkList`、`BookList`、`Gallery`、`Encyclopedia` は同じ仕組みだが、指の操作を個別には試していない。
