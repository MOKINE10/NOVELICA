# インタラクションと分岐

## サンプル「放課後スキップ」を再生する

[InteractionDemo.tscn](../Examples/InteractionDemo.tscn)（Codex作）を開き、**F6** で再生します。初回は素材のインポートが終わるまで待ちます。[MP4](Block.md#video)を開けない場合はGodotを再起動してください。

1. 放課後の教室でBGMと時計の音が始まります。ボタンの動画が流れ、「クリックで進む」が出たら本文をクリックします。
2. 「押す」「押さない」が出たら、選ぶ前にシークバーを右端まで動かして離します。未確定の分岐があるので、つまみが元の位置に戻ります。
3. 左上の総区間数は仮の8から、「押す」で5、「押さない」で4に変わります。「押す」では効果音が鳴り終わってから教室が暗くなります。どちらも最後の画面を保ったままBGMと時計の音が2秒で消え、翌朝に合流します。
4. シークバーで選択の前に戻ると、もう一度選べます。違う方を選ぶとルートと総区間数が切り替わります。右上の「最初から」で全体をやり直せます。

[台本](../Books/InteractionDemo/放課後スキップ.txt)のGroup `Bell` に分岐条件があります。直前のSegmentの **Wait Input** が選択を `skip` に記録します。[スクリプト](../Examples/InteractionDemo.gd)は案内文と区間数の表示、「最初から」だけを担当します。エディタの **Book Playback** では **Click** で最初の待ちを解除し、次の待ちで **Answer** から選びます。

## 自分のBookに二つのルートを作る

1. ツリーで分岐の直前にあるSegmentを選び、Inspectorの **Add Group** を押します。SectionやRouteのInspectorでも、一覧から挿入位置の直前のSegmentを選んで **Add Group** を押せます。
2. 最初のGroupは `Group1` と表示されます。配下の `RouteA` と `RouteB` の各 `Segment1 → Block1` に別の台詞を入れ、**Wait** を2秒にします。RouteAの **Condition** は `choice`、RouteBは空欄です。
3. 分岐直前のSegmentを選び、**+ Add Function · On End → Wait Click** を追加します。
4. 保存し、**Book Playback → Play Book** で再生します。入力待ちで **Variables** に `{"choice": true}` を入れて **Apply**、**Click** を押すとRouteAへ進みます。もう一度Play Bookで開始し、`{"choice": false}` にするとRouteBへ進みます。

新しいBlockの演出時間もWaitも0なら即座に次へ進みます。シークバーの操作はゲーム実行画面で試せます。

## 選択肢で入力を受け取る

選択肢やスライダーなどの入力部品は、スクリプトなしで使えます。[InputKitDemo.tscn](../Examples/InputKitDemo.tscn)（Claude Code作）を **F6** で再生すると、全種類を順に試せます。

1. 分岐直前のSegmentを選び、**+ Add Function · On End → Wait Input** を追加します。
2. **New** から部品の種類を選ぶと、`UILayer/Root` に作られて入力先に設定されます。**Edit** で内容、位置、大きさを編集します。
3. **Variable** に変数名を入れ、Routeの **Condition** で使います。

部品はWait Inputで待つ間だけ現れ、答えると消えます。エディタの再生パネルでは **Answer** から代表的な回答を選ぶか、**Custom…** で値を入力します。

| 種類 | 操作 | 変数に入る値 | 条件の例 |
| --- | --- | --- | --- |
| Choice | 選択肢から一つ選ぶ | 選んだ値 | `answer == "押す"` |
| Button · Press | 押す | true | `answer` |
| Button · Hold | 押し続ける | 0〜1の割合。最後まで押すと1 | `power >= 0.5` |
| Button · Repeat | 連打する | 押した回数 | `taps >= 20` |
| Slider | 動かして決定する | 数値 | `energy > 50` |
| Toggle | オン／オフを選んで決定する | 項目が一つならtrue／false。複数なら[項目ごとの変数](#トグルの書き方) | `item_book` |
| Text | 文字を入力して決定する | 文字列。**Numeric** がオンなら数値 | `answer == 42` |

ボタンの種類は **Mode** で選びます。Holdは途中で離すと最初からやり直しです。**Submit On Release** をオンにすると、離した時点の割合で答えます。Repeatの **Press Count** を0にすると、目標なしで[制限時間](#制限時間)まで数えます。

### 選択肢の書き方

**Options** に1行ずつ書きます。`表示 | 値` の形で、条件に使う値を分けられます。

| 書き方 | 変数に入る値 | 条件の例 |
| --- | --- | --- |
| `押す` | 文字列 `押す` | `answer == "押す"` |
| `押す \| true` | 真偽値 | `answer` |
| `三つ \| 3` | 数値 | `answer >= 3` |
| `三 \| "3"` | 文字列 `3` | `answer == "3"` |

### トグルの書き方

**Toggles** に `表示 | キー` を1行ずつ書きます。行頭に `[x]` を付けると最初からオンです。キーには英数字とアンダースコアを使います。

```text
[x] かさ | umbrella
本 | book
```

Variableが `item` なら、`item_umbrella` と `item_book` に真偽値、`item` にオンの数が入ります。

### 制限時間

**Time Limit** に秒数を入れると残り時間のバーが出ます。0なら制限はありません。時間が切れると **Timeout Value** を回答にします。`true`、`3`、文字列などを書けます。空欄ならその時点の値を使い、選択肢のように途中の値がない部品ではfalseになります。シークバーをドラッグしている間、時間は止まります。

### 変数を画面に表示する

`UILayer/Root` に **NovelicaGauge** ノードを追加し、**Variable** に変数名を入れます。**Display** でバーと値の表示を選び、**Min Value**、**Max Value** でバーの範囲を、**Format** で `{value}点` のような書式を決めます。文字列の変数も値として表示できます。

### もう一度入力を求めるか

Wait Inputの **Ask Again** で選びます。回答は一回の再生の間だけ記録し、Play Bookで最初から再生すると消えます。

| Ask Again | 巻き戻しやジャンプで同じ入力に戻ったとき |
| --- | --- |
| オフ（初期値） | 前の回答を変数に入れ直して、待たずに進む |
| オン | もう一度入力を待つ。回答が変わると、同じSectionの後ろにあるGroupと、ほかのSectionのGroupを未確定に戻し、条件を評価し直す。同じ回答なら開いたRouteを維持する |

オンでも、答えずにシークバーで先へ進むと前の回答と経路のまま再生します。変数だけを書き換えても確定済みのRouteは変わりません。

## SegmentのFunction

**On Start** は最初のBlockとその音声が始まる前、**On End** は最後のBlockとWaitの後に実行します。上から順に進み、未完了の項目で待ちます。矢印で移動、×で削除できます。待ち時間はBlockや音声のタイムラインに加算しません。

| Function | 動作 |
| --- | --- |
| Wait Click | UIが消費しなかった左クリックまたはタッチを待つ |
| Wait Button | GodotのInput Mapアクション名（初期値 `ui_accept`）か、UILayerのRootからのボタンのパス（例 `Choices/Yes`）を指定 |
| Wait Input | [入力部品](#選択肢で入力を受け取る)を表示し、回答をVariableの名前で記録する |
| Wait Timer | Secondsの秒数を待つ |
| Wait Until | Expressionが真になるまで再評価する |
| Send Message | MessageとPayload（JSONオブジェクト）を一度送る。応答を待つには続けてWait Untilを置く |
| Set Variable | Expressionの値をVariableの名前で記録する |
| Set Next Segment | このSegmentの完了後の移動先を予約する。複数ある場合は最後の指定を使う |

再生パネルの **Click** または **Press …** で入力を代行できます。**Variables** は再生スコープの変数をJSONで置き換えます。SceneやTXTに保存されません。Segment単独再生はそのSegmentまで、Section単独再生は同じSection内のジャンプまでを確認できます。別SectionへのジャンプはBook再生で確認します。

### 条件とゲーム連携

ConditionとExpressionでは英数字とアンダースコアの変数名、数値、真偽値、ダブルクォートの文字列、丸括弧、四則演算、比較、`and`、`or`、`not` が使えます。例は `score >= 3 and answer == "正解"` です。変数名の先頭には数字を使えません。未定義変数はfalseです。条件は真偽値のtrueで成立します。メソッド呼び出し、プロパティ参照、添字アクセスには対応しません。

ゲーム側でBookの変数とシグナルを使う例です。On EndにSend Message（Messageは `question`、Payloadは `{"id": 1}`）、続けてWait Until（`answered`）を置きます。RouteAのConditionを `choice` にします。

```gdscript
@onready var book = $Book

func _ready() -> void:
	book.game_message.connect(_on_message)
	book.play()

func _on_message(message: String, payload: Dictionary) -> void:
	if message == "question":
		book.variables.answered = false
		print(payload.id)
		$Choices.show()

func choose(yes: bool) -> void:
	book.variables.choice = yes
	book.variables.answered = true
	$Choices.hide()
```

この例ではAutoplayをオフにし、ゲームの選択ボタンから `choose(true)` または `choose(false)` を呼びます。再生中は同じ辞書のキーを更新してください。変数は同じBookインスタンスで保持されます。初期化する場合はPlay前に `book.variables.clear()` を呼びます。

## GroupとRoute

Groupの番号は[親ごとに振り直します](Section.md#sectionからの編集操作)。たとえば「放課後スキップ」の `[Group Bell]` はツリーで `Group1 Bell` と表示されます。**Label** を変更しても、ジャンプ先に指定したSegmentのIDは変わりません。

SectionとRouteの子にはSegmentとGroupを並べられます。Groupの子には **Add Route** でRouteを追加します。各Routeに最低一つ、直接または入れ子のGroup経由でSegmentを入れます。ツリーの上から最初に条件を満たしたRouteを選びます。空欄は常に成立するので通常は末尾に置きます。一致がなければその場で待ち、変数が変わると再判定します。

Routeが終わると、最後の画面で[Groupの音声フェードアウト](Audio.md#group終了時のフェードアウト)を待って外側の列に戻ります。Sectionの末尾ならSection終了です。合流後はBg、キャラクター、ウィンドウ、UI、継続音を初期状態から構築します。必要な演出は合流後の先頭で指定します。変数と確定した分岐は維持します。

### シークとジャンプ

- 未確定Groupには **Seek Length Mode** で仮の区間数を割り当てます。AverageはRoute長の平均を四捨五入、Randomは最短〜最長の整数を選んで再生中は固定、FixedはFixed Lengthを使います。
- 未確定Group以降へバーを動かして離すと元の位置に戻ります。Group到達時に選択したRouteを展開し、総区間数を更新します。入れ子も同じ規則です。
- 巻き戻しても一度開いたRouteは維持されます。選び直せるようにするには[Ask Again](#もう一度入力を求めるか)をオンにします。Play Bookで最初から再生すると選択履歴を初期化します。シークで飛ばしたSegmentのFunctionは実行しません。再び入ったSegmentのFunctionは再実行するため、ゲーム側で一度だけ受け取りたいイベントは処理済みフラグを管理してください。
- **Set Next Segment → Target** はBook全体の階層から選びます。未確定Group内の指定ならその経路を開きます。飛び越えた未確定Groupは仮の幅を保ち、その区間だけシークできません。後から順番にそこへ到達すれば条件を評価します。
- **Jump Priority** は初期値がオフです。確定したRouteと衝突した場合や対象が見つからない場合は **Fallback** を試します。Skipまたは代替先も無効なら通常進行です。オンなら指定先に合わせて確定済みRouteも切り替えます。時間が進まないジャンプの循環は停止してエラーを表示します。
- `book.seek_segment(index)` はシークバー左端を0とした区間番号を受け取ります。仮の区間や範囲外ならfalseを返します。通常のシークで分岐は変わりません。
