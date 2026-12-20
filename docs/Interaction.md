# インタラクションと分岐

## サンプル「放課後スキップ」を再生する

[InteractionDemo.tscn](../Examples/InteractionDemo.tscn)（Codex作）を開き、**F6** で再生します。初回は素材のインポートが終わるまで待ちます。[MP4](Block.md#video)を開けない場合はGodotを再起動してください。

1. 放課後の教室でBGMと時計の音が始まります。ボタンの動画が流れ、「クリックで進む」が出たら本文をクリックします。
2. 「押す」「押さない」が出たら、選ぶ前にシークバーを右端まで動かして離します。未確定の分岐があるので、つまみが元の位置に戻ります。
3. 左上の総区間数は仮の8から、「押す」で5、「押さない」で4に変わります。「押す」では効果音が鳴り終わってから教室が暗くなります。どちらも最後の画面を保ったままBGMと時計の音が2秒で消え、翌朝に合流します。
4. シークバーで戻ると同じルートを通ります。選び直すときは右上の「最初から」を押します。

[台本](../Books/InteractionDemo/放課後スキップ.txt)のGroup `Bell` に分岐条件があります。[ゲーム側のUI](../Examples/InteractionDemo.gd)は選択を `skip` に記録し、`decided` で **Wait Until** を解除します。エディタの **Book Playback** では **Click** で最初の待ちを解除し、次の待ちで **Variables** に `{"decided":true,"skip":true}` または `{"decided":true,"skip":false}` を入れて **Apply** を押します。

## 自分のBookに二つのルートを作る

1. ツリーで分岐の直前にあるSegmentを選び、Inspectorの **Add Group** を押します。SectionやRouteのInspectorでも、一覧から挿入位置の直前のSegmentを選んで **Add Group** を押せます。
2. 最初のGroupは `Group1` と表示されます。配下の `RouteA` と `RouteB` の各 `Segment1 → Block1` に別の台詞を入れ、**Wait** を2秒にします。RouteAの **Condition** は `choice`、RouteBは空欄です。
3. 分岐直前のSegmentを選び、**+ Add Function · On End → Wait Click** を追加します。
4. 保存し、**Book Playback → Play Book** で再生します。入力待ちで **Variables** に `{"choice": true}` を入れて **Apply**、**Click** を押すとRouteAへ進みます。もう一度Play Bookで開始し、`{"choice": false}` にするとRouteBへ進みます。

新しいBlockの演出時間もWaitも0なら即座に次へ進みます。シークバーの操作はゲーム実行画面で試せます。

## SegmentのFunction

**On Start** は最初のBlockとその音声が始まる前、**On End** は最後のBlockとWaitの後に実行します。上から順に進み、未完了の項目で待ちます。矢印で移動、×で削除できます。待ち時間はBlockや音声のタイムラインに加算しません。

| Function | 動作 |
| --- | --- |
| Wait Click | UIが消費しなかった左クリックまたはタッチを待つ |
| Wait Button | GodotのInput Mapアクション名（初期値 `ui_accept`）か、UILayerのRootからのボタンのパス（例 `Choices/Yes`）を指定 |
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
- 巻き戻しても一度開いたRouteは維持されます。Play Bookで最初から再生すると選択履歴を初期化します。シークで飛ばしたSegmentのFunctionは実行しません。再び入ったSegmentのFunctionは再実行するため、ゲーム側で一度だけ受け取りたいイベントは処理済みフラグを管理してください。
- **Set Next Segment → Target** はBook全体の階層から選びます。未確定Group内の指定ならその経路を開きます。飛び越えた未確定Groupは仮の幅を保ち、その区間だけシークできません。後から順番にそこへ到達すれば条件を評価します。
- **Jump Priority** は初期値がオフです。確定したRouteと衝突した場合や対象が見つからない場合は **Fallback** を試します。Skipまたは代替先も無効なら通常進行です。オンなら指定先に合わせて確定済みRouteも切り替えます。時間が進まないジャンプの循環は停止してエラーを表示します。
- `book.seek_segment(index)` はシークバー左端を0とした区間番号を受け取ります。仮の区間や範囲外ならfalseを返します。通常のシークで分岐は変わりません。
