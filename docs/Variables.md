# 変数の使い方

変数は、点数、選んだ答え、主人公の名前のように、再生中に変わる値を名前を付けて覚えておくものです。同じBookの中なら、どのSectionからでも同じ値を使えます。

## どこで使うか

| したいこと | 使う場所 |
| --- | --- |
| 使う変数を前もって決める | BookのInspectorの **+ Add Variable**、または[Variables.yaml](#variablesyaml) |
| 選択肢や入力欄の答えを入れる | Segmentの **Wait Input** の **Variable** |
| 足し算などで値を変える | Segmentの **Update Variable** |
| 台詞、話者名、Sub Textに出す | 本文に `{score}` と書く |
| ゲージや数値を画面に出し続ける | UIの[NovelicaGauge](Interaction.md#変数を画面に表示する) |
| 値によって話を分ける | Routeの **Condition** |
| 値によって立ち絵を変える | Character Settingsの[Condition](Block.md#素材を条件で変える) |
| 値が条件を満たすまで待つ | Segmentの **Wait Until** |
| ゲームのスクリプトとやり取りする | [ゲームの窓口](#ゲームから使う) |

## 例：点数で結末を変える

二択に正解すると10点が入り、点数に応じて最後の台詞が変わる例です。

1. Bookを選び、**+ Add Variable** を押します。Nameを `score`、TypeをNumber、Initial Valueを0にします。
2. 問題を出すSegmentの **+ Add Function · On End** から **Wait Input** を追加し、**New** でChoiceを作ります。Variableは `answer` です。Choiceの **Options** には次の2行を書きます。

   ```text
   4 | true
   5 | false
   ```

3. 同じSegmentのInspectorで **Add Group** を押し、直後に分岐を作ります。RouteAのConditionを `answer` にし、RouteBは空欄にします。
4. RouteAのSegmentの **On Start** に **Update Variable** を追加し、Variableを `score`、OperationをAdd、Expressionを `10` にします。
5. Groupの後ろにあるSegmentの本文に `{score}点だったよ。` と書きます。正解なら「10点だったよ。」、不正解なら「0点だったよ。」と表示されます。
6. 結末を分けるには、その後ろにもう一つGroupを作り、RouteAのConditionを `score >= 10` にします。

On Startの計算はBlockが現れる前に終わるので、同じSegmentの本文にも計算後の値が出ます。

再生パネルから[Controller](Interaction.md#controller)を開くと **Variables** に今の値が並びます。**Name** と **Value** を入力して **Set** を押すと、その変数だけを変更できます。文字列を数や真偽値と区別するには `"123"` のように引用符で囲みます。再生中はそのBook、Section、Segmentの再生にだけ反映され、作品には保存されません。Functional Segmentの引数は読み取り専用です。

## 変数の一覧

作品で使う変数を前もって決めておく表です。型はNumber、Text、Boolです。普段はInspectorの表だけで編集できます。

**Save In** で、値をどこに残すかを選びます。

| Save In | 最初から始めると | ブックマークを読むと | 例 |
| --- | --- | --- | --- |
| **Bookmark**（初期値） | 初期値に戻る | 保存したときの値に戻る | 点数、選択、物語の中で入力した名前 |
| **System** | 残る | 変わらない | 動画を見たか、クリア回数 |
| **Shared** | 残る | 変わらない | ほかのBookでも使う値。最初の作品を読み終えたか |

Sharedは、[NovelicaPlayer](Game.md)にまとめた複数のBookで同じ値を使うための設定です。それぞれのBookに、同じ名前と型でSharedとして登録します。登録していないBookには届きません。画面で使う値は、[プレイヤーの変数](Game.md#画面で変数を使う)にも同じ名前で登録します。初期値がBookごとに違うときは、プレイヤーの値、次に先に開いたBookの値を使います。型が違うBookでは、共有の値を変えずに警告を出します。

- 登録した変数には、型の合わない値を入れられません。元の値が残り、エラーになります。
- 本文や条件で使っているのに、登録も代入もされていない名前は一覧の下に表示します。**Add Missing Variables** でまとめて登録できます。ゲームだけが値を入れる変数なら、表示されたままでも再生できます。
- 登録しない変数も使えます。型の確認と初期値がないだけです。
- 名前には英数字とアンダースコアを使います。先頭に数字は使えません。

SectionやSegmentだけの再生でも、Bookの一覧の初期値を使います。

### Variables.yaml

一覧は、作品の保存フォルダの `Variables.yaml` に保存します。変数が増えたときは、テキストエディタでまとめて書くこともできます。

```yaml
# ブックマークごとに残す
bookmark:
  score: 0        # 点数
  met_eiko: false

# ゲーム全体で残す
system:
  song_seen: false

# ゲームのすべてのBookで共有する
shared:
  cleared_first: false
```

- `bookmark:`、`system:`、`shared:` はSave Inの値です。使わないものは省けます。型は値で決まり、`0` はNumber、`false` はBool、`"スウ"` はTextです。以前の `reset:` と `keep:` も同じ意味で読み、一覧を編集したときに新しい名前へ変わります。数字を文字として扱うには `"85"` と書きます。
- 外で編集したら、Inspectorの **Reload TXT** で読み込みます。書き間違いは行番号付きで知らせます。
- `#` のコメントと空行は、Inspectorで編集して保存しても残ります。変数を消すと、同じ行のコメントも消えます。
- 使えるのは上の書き方だけです。リスト、入れ子、複数行の文字列など、YAMLのほかの機能には対応しません。
- 変数のない作品にはファイルを作りません。

## 本文に表示する

`{score}` と書いた場所が値に置き換わります。値はBlockが現れる時点で決まり、表示中は変わりません。書き方の一覧は[変数と上付き文字](Block.md#変数と上付き文字)を参照してください。

## 変数を更新する

Update Variableの **Operation** で計算を選びます。以前の名前はSet Variableです。古い作品もそのまま使えます。

| Operation | 結果 |
| --- | --- |
| Set | Expressionの値に置き換える |
| Add、Subtract、Multiply、Divide | 今の値にExpressionの値を足す、引く、掛ける、割る |

**Run Again** は、巻き戻してもう一度通ったときの動作です。

| Run Again | 動作 |
| --- | --- |
| オフ（新しく追加したときの初期値） | 最初に計算した結果を入れ直す。Addを何度通っても一回分だけ足される |
| オン | 通るたびに計算し直す |

オフでも、Set Next Segmentで前に戻る繰り返しでは、一周ごとに計算します。前にあるWait Inputの回答が変わったときも計算し直します。記録は一回の再生の間だけ残ります。Run Againの項目がない以前の作品は、これまでどおり通るたびに計算します。

## 条件と計算式

ConditionとExpressionでは次のものを使えます。

| 種類 | 書き方 |
| --- | --- |
| 値 | 変数名、`10`、`0.5`、`true`、`false`、`"正解"` |
| 計算 | `+` `-` `*` `/` `%` と丸括弧 |
| 比較 | `==` `!=` `<` `<=` `>` `>=` |
| 組み合わせ | `and`、`or`、`not` |
| 関数 | `min(a, b)`、`max(a, b)`、`clamp(値, 最小, 最大)`、`round`、`floor`、`ceil`、`abs` |

例は `score >= 3 and answer == "正解"` です。

- 条件は真偽値のtrueで成立します。
- 値のない変数はfalseとして扱い、大小の比較や計算には使えません。数値の変数は[一覧](#変数の一覧)に登録してください。
- 整数どうしの割り算は小数を切り捨てます。割合は `100.0 * correct / total` のように小数を混ぜて計算します。`%` は整数の余りです。
- メソッド呼び出し、プロパティ参照、添字アクセスには対応しません。

## 値が残る範囲

- 最初から再生すると、Bookmarkの変数は初期値に戻ります。Systemの変数と、一覧にない変数は、Bookがある間ずっと残ります。[NovelicaPlayer](Game.md)で作品を最初から始めたときは、一覧にない変数も消えます。
- 再生の前にゲームから値を入れる変数は、Systemにします。Bookmarkのままだと再生の開始時に初期値へ戻ります。
- Systemの変数は、巻き戻しやブックマークから同じUpdate VariableやWait Inputをもう一度通っても、値を変えません。Run Againがオンの計算は毎回行います。
- `restore_variables()` で戻した値と、停止中にControllerの **Variables** で入れた値は、次の再生に一度だけそのまま使います。
- シークバーで飛ばしたSegmentのUpdate Variableは実行しません。
- Shared以外の変数はBookごとに別です。複数のBookをまとめたゲームでも、同じ名前の値はほかのBookに引き継ぎません。Sharedの値は、巻き戻しや最初からの再生ではSystemと同じ扱いです。
- [NovelicaPlayer](Game.md)を使うと、SystemとSharedの変数はゲームを閉じても残り、Bookmarkの変数はブックマークに入ります。Bookだけのゲームでは、閉じると消えます。残すには下の窓口の結果をゲーム側で保存します。

## ゲームから使う

```gdscript
@onready var book = $Book

func _ready() -> void:
	book.variable_changed.connect(_on_variable_changed)
	book.set_variable("player", "スウ")
	book.play()

func _on_variable_changed(variable: String, value: Variant) -> void:
	if variable == "score": print("点数：", value)
```

この例ではBookのAutoplayをオフにし、`player` のSave InをSystemにします。

| 窓口 | 働き |
| --- | --- |
| `set_variable(名前, 値)` | 型を確かめて入れる。合わなければfalseを返し、理由を `last_error` に残す |
| `get_variable(名前, 代わりの値)` | 値を読む。なければ代わりの値を返す |
| `evaluate(式)` | Conditionと同じ式を今の値で計算する。計算できなければnullを返す |
| `reset_variables()` | Save Inに関係なく、すべて初期値に戻す |
| `capture_variables()`、`restore_variables(状態)` | すべての値を辞書で取り出す、戻す |
| `capture_system_variables()`、`restore_system_variables(状態)` | SystemとSharedの変数だけを取り出す、戻す |
| `play_new()` | 一覧にない変数も消して、最初から再生する |
| シグナル `variable_changed(名前, 値)` | ゲームと作品のどちらが変えても一度ずつ届く。変数が消えたときの値はnull |

`book.variables.score = 10` のような直接の代入も使えます。型は確認しません。作品側からゲームに知らせて返事を待つ方法は[ゲーム連携](Interaction.md#ゲーム連携)を参照してください。
