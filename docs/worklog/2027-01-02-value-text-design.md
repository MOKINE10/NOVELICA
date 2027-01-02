# Value Textと、部品どうしの値の受け渡し

2027-01-02、Claude Code。設計を利用者と決めてから実装した。前半が設計、[実装と確認](#実装と確認)が結果。

## 目的

場面選び（`ScenePicker`）は、絵、文、スライダー、順位のボタン、番号の記録を1つに固めている。順位のボタンは部品の中で作られ、位置も、つなぎも変えられない。元のA01（Unity）は、スライダー、ボタン、Textを別々に置き、ボタンのOnClickでスライダーの値をTextに書いている。同じように、普通の部品をEventsでつないで組めるようにする。

利用者との合意：番号に応じて絵と文を出すスライダーは専用の部品でよい。その入出力は汎用のイベントで扱う。値を受け取って覚える部品の名前は **Value Text** とする。

## 足すもの

### 1. Value From：ほかの部品の値を読む

つなぎに、値を読む相手の道筋 `from` を足す。省くと今までどおり、`value` はイベントの値。書くと、`value` はその部品の今の値になる。

```json
{"target": "Rank1", "do": "SetValue", "from": "Scenes", "value": "value"}
```

- `value` の式、`text` の `{value}`、`when`、変数への `expression` のすべてで同じ意味になる。
- 読めるのは、`Slider`、`Toggle`、`TextInput`、`Dropdown`、`Press`、ボタンのない `ScenePicker`、`ValueText`。
- 相手に値がまだないときは、そのつなぎを飛ばす。警告は出さない。
- Inspectorでは、Valueの上に **Value From** を出す。初めは `This Event`。ノードの名前を変えても付いていくよう、`target` と同じ形で保存する。

### 2. 場面スライダー：ボタンのないScenePicker

- `buttons` を空にできるようにする。空なら順位のボタンを出さず、値は今の番号（1から）になる。見た場面がまだなければ、値はない。
- `value_changed` が番号を出し、`SetValue` で番号を受け取ってその場面へ動く。範囲の外は端に合わせる。
- `answer_name` を付ければ、番号がそのまま答えになる。
- ボタンのあるときの動き、答え、保存は変えない。今は出ない `value_changed` は、ボタンのあるときは出さないままにし、仕様の表をそれに合わせて直す。

### 3. Value Text：値を受け取って見せ、覚える文字

| 設定 | 内容 | 初期値 |
| --- | --- | --- |
| `answer_name` **Answer Name** | `InputPanel` の中での答えの名前。空なら見せるだけ | 空 |
| `required` **Required** | 答えが要るか。Answer Nameがあるときだけ出る | オン |
| `format` **Format** | 見せ方。`{value}` が値になる | `{value}` |
| `empty_text` **Empty Text** | 値がない間の文字 | 空 |

- 基本機能は `SetValue`、`AddValue`（数だけ。値がなければ0から）、`Reset`（値をなくす）。イベントは `value_changed`。
- 値は数、文字、真偽。数は数のまま変数に入る。
- 値がないことと、空の文字は区別する。必須の答えは、値がない間だけ足りない。
- 窓の `Reset` や、入力のやり直しで値はなくなる。ほかの入力部品と同じく、しおりには残さない。
- フォント、大きさ、色、揃えは、今のTextと同じ欄で決める。Textと同じくLabelを元にし、スタイルの番号は持たない。
- FormatとEmpty Textは翻訳の対象にする。
- `shown_changed`、`hovered`、`unhovered` は出さない。
- 編集中は、値の代わりにFormatの文字をそのまま見せる。

## A01での組み方

各ページに、場面スライダーを1つ、ボタンを3つ、Value Textを3つ置く。

| 部品 | 設定 |
| --- | --- |
| `Scenes` | Buttonsを空、Answer Nameを空 |
| `Button1`（1位） | **Pressed** → `Rank1` の **Set Value**、Value Fromは `Scenes`、Valueは `value` |
| `Rank1` | Answer Nameは `fun_1`、Requiredはオフ |

今の答えの名前も `fun_1` から `fun_3` なので、変数の名前は変わらない。

## 変わること、できないこと

- 同じボタンをもう一度押しても取り消されない。元のUnity版も同じ。
- 「どれか1つは必須」は書けない。必須はValue Textごとに決める。A01は任意なので影響しない。

## 保存と互換性

- 既存作品の表示、答え、保存は変わらない。
- `from`、`ValueText`、空の `buttons` を使った `UI.json` は、前の版では読めない。

## 実装の順と確認

1. `Core/UI/UiLinks.gd` に `from` を足し、`Links.gd` とEventsの欄で扱う。
2. `ScenePicker` のボタンなしと、Value Text。`UI.json`、翻訳、**+ New UI** にも加える。
3. テスト：つなぎ、答え、リセット、ページ送り、`UI.json` の往復、取り消し、Controllerのプレビュー。
4. A01のコピーでアンケートの1ページを組み、元の画面、答えの変数と比べる。

## 実装と確認

設計から足した決まり。

- `from` は、値を使う機能（`value`、`text`、`expression` のあるもの）を選んだときだけInspectorに出す。値を使わない機能に替えると消える。
- ボタンのない `ScenePicker` は、作り直しても番号を保つ。これまでは見えるたびに1へ戻っていて、ステップをめくると答えが変わってしまうため。ボタンのあるものは前のまま。
- `InputPanel` を空に戻すとき、`answer_name` のない `ValueText` とボタンのない `ScenePicker` も空に戻す。見せるだけの番号が前の回のまま残らないようにするため。
- `InputPanel` の中で `answer_name` のない `ScenePicker` は、`Slider` などと同じく **Is Shown** をオンにしないと出ない。
- `FormRules` に、値をそのまま答えにする種類 `Value` を足した。`Form` の質問の種類には入れていない。

確認。

- 自動テストに、`from` の検査と道筋の往復、式・文字・変数での働き、場面スライダーと `ValueText` の答え、空の文字、リセット、ステップ送り、翻訳の対象、`UI.json` の往復、Inspectorの欄、取り消し、名前の変更、Controllerのプレビューを足した。
- 全テストは184本中183本が通過。残る `editor_inspector_review` は部品の種類の数を46と決めていたため。47に直し、単独で通過を確かめた。
- A01のコピーで「おもしろかったブロック」の1ページを、場面スライダー、ボタン3つ、`ValueText` 3つで組んだ。番号は元と同じくボタンの下に出た。7番と40番を選んで最後まで答えると、`survey_fun_1` が7、`survey_fun_2` が40になり、変数の名前は今と同じ。めくって戻っても残り、閉じると空になる。
- ボタンの段がなくなったぶんスライダーが下がり、ボタンに重なった。部品の下の余白を70から217にすると元の位置に揃った。
- ボタンのある今のA01も、新しいエンジンで `test_forms.gd` と `test_quiz.gd` が通った。

未確認。

- Inspectorの見た目と操作感を、人の目で。実機。
- A01本体には入れていない。入れるときは4ページとも組み直し、`tools/a01/forms.py` と `test_forms.gd` も直す。
