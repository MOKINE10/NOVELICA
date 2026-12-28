# Inspectorの整理

- 担当：Claude Code
- ブランチ：`claude/novelica-player`

## 目的

部品の一覧を利用者と見直したところ、同じものの呼び名が違う、シークバーを選んでも設定が見つからない、一覧から加えられない部品がある、という点が見つかりました。利用者の方針は次の4つです。今後の設定も、これに沿って置き場所を決めます。

1. 同じものは同じ名前で呼ぶ。
2. 必要がない限り、部品の見た目と機能は、その部品で変える。
3. 上の階層にも要る設定は、ObjのノードとBlockのように同期する。
4. Bookの階層と同じように、部品ごとに変えるものと、全体から変えるものを分ける。

## 変更

- **呼び名**：Inspectorに出る `Design` を **Style** に揃えました（Sizing、確認の窓、スライド）。Wait Inputの **New** は **PressButton** と **TextInput**、出入りの秒数は **Fade Duration**、窓は **Motion Duration** です。保存上の名前は変えていません。
- **部品へ移したもの**：シークバーの設定は `SeekBar` に出ます。値は `UI` のノードが持ったままで、`UI.json` では前から `SeekBar` の設定でした。ClickMarkとSpeedSliderの絵や色、Sizing、Press Soundは **Look** に入れました。
- **Press Sound**：部品の設定と **Look** のLayoutの2か所にあったものを1つにしました。スタイルの音を見せ、部品の音を選ぶと●が付きます。すでに `changes` に音がある部品では、Layoutの行も残ります。
- **一覧**：`UI` とゲームの画面に **Elements** を付けました。**Is Shown** は部品と同じ値を直接読み書きします。
- **+ New UI**：置ける部品を全部、8つの分類で出します。ゲームの画面にも付けました。出す種類は `UiFile.gd` の `ON_SCREENS` と `ONLY_ON_SCREENS` で決まります。
- **並び**：どの部品も、Is Shown、その部品だけの設定、Events、位置、Look、Godotの設定の順です。
- `docs/Game.md` に残っていた、以前のボタンの **Steps** の説明を、今のボタンに直しました。

- **種類の名前と説明**（統合後の追加）：Inspectorの一番上に `NOVELICA UI - 種類` を出し、マウスを重ねると説明を見せます。Godotのクラス名の見出しは、同じ内容なので隠しました。名前と日英の説明は `ElementNames.gd` にまとめ、一覧と **+ New UI** でも使います。部品の種類を増やしたら、ここにも加えてください。
- **訳さない**（統合後の追加）：日本語のエディタでは、Godotが知っているStyleやButtonなどの語だけを訳し、呼び名が混ざっていました。NOVELICAがInspectorに加える項目は、`_put` で自動の翻訳を切ります。
- **修正**（統合後の追加）：Blockの項目、UI Control、スライドのようなResourceを選ぶと、`type_of` の型のエラーが出ていました。最初の統合（`0f71f40`）に入り、A01にも入った不具合です。試験は通っていましたが、ログの `SCRIPT ERROR` を見落としていました。

## 次の作業者への注意

- Godotには、スクリプトの設定の後に部品を挟む口がありません。`Heading.gd` が、Godotの最初のクラスの見出しを、加えた部品の下へ移します。見出しが見つからない版では何もせず、順番だけが崩れます。
- `PropertyRows.gd` は、別のノードが持つ設定も同じ形で出せます。
- `EditorInspector.instantiate_property_editor` は、作りかけのInspectorの部品を消すことがあります。行は `_ready` の後で作ってください。

## 確認

Godot 4.6.1のコピーで確かめました。

- `tests/` の127本のうち126本が通りました。残る `editor_design_review` は、`UI` にもシークバーのスタイルの入口があることを確かめていたためで、入口を `SeekBar` だけにした今の形に直し、単独で通りました。
- 新しい[Inspectorのテスト](../../tests/editor_inspector_review.gd)で、並び順、一覧とIs Shownの同期、シークバーの設定と取り消し、Press Sound、全種類の部品の追加と書き出しを見ます。
- `editor_look_review` は、5本を同時に動かした最初の1回だけ「Undo of that」で落ち、その後の3回は通りました。0.25秒ごとの表示の更新を待つ時間が短いためと見ていますが、確かめていません。
- 画面を表示したエディタで、`UI`、`SeekBar`、SpeedSlider、ClickMark、ButtonのInspectorと、**+ New UI** の一覧を見ました。
- A01のコピーで198個の部品の一覧を出し、Bookと画面を保存しました。Bookのデータは変わらず、`Screens.json` の差は、前の版で決めた `area` から `design: 0` への置き換えだけでした。

統合後の追加も、同じようにコピーで確かめました。

- 日本語のエディタを別に用意し、種類の名前、ホバーの日本語の説明、項目が英語のまま揃うことを画面で見ました。英語の説明は試験で確かめています。
- `tests/` の127本がすべて通りました。ログに `SCRIPT ERROR` がないことも確かめました。

未確認：手での操作感、MacBook Air。実物のA01での操作。
