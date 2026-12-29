# インタラクションと分岐

## サンプル「放課後スキップ」を再生する

[InteractionDemo.tscn](../Examples/InteractionDemo.tscn)（Codex作）を開き、**F6** で再生します。初回は素材のインポートが終わるまで待ちます。[MP4](Block.md#video)を開けない場合はGodotを再起動してください。

1. 放課後の教室でBGMと時計の音が始まります。ボタンの動画が流れ、「クリックで進む」が出たら本文をクリックします。
2. 「押す」「押さない」が出たら、選ぶ前にシークバーを右端まで動かして離します。未確定の分岐があるので、つまみが元の位置に戻ります。
3. 左上の総区間数は仮の8から、「押す」で5、「押さない」で4に変わります。「押す」では効果音が鳴り終わってから教室が暗くなります。どちらも最後の画面を保ったままBGMと時計の音が2秒で消え、翌朝に合流します。
4. シークバーで選択の前に戻ると、もう一度選べます。違う方を選ぶとルートと総区間数が切り替わります。右上の「最初から」で全体をやり直せます。

[台本](../Assets/Books/InteractionDemo/放課後スキップ.txt)のGroup `Bell` に分岐条件があります。直前のSegmentの **Wait Input** が選択を `skip` に記録します。[スクリプト](../Examples/InteractionDemo.gd)は案内文と区間数の表示、「最初から」だけを担当します。**Book Playback → Play Book** で[Controller](#controller)が開きます。**Click** で最初の待ちを解除し、次の待ちで選択肢のボタンを押します。

## 自分のBookに二つのルートを作る

1. ツリーで分岐の直前にあるSegmentを選び、Inspectorの **Add Group** を押します。SectionやRouteのInspectorでも、一覧から挿入位置の直前のSegmentを選んで **Add Group** を押せます。
2. 最初のGroupは `Group1` と表示されます。配下の `RouteA` と `RouteB` の各 `Segment1 → Block1` に別の台詞を入れ、**Wait** を2秒にします。RouteAの **Condition** は `choice`、RouteBは空欄です。
3. 分岐直前のSegmentを選び、**+ Add Function · On End → Wait Click** を追加します。
4. 保存し、**Book Playback → Play Book** で再生します。入力待ちでControllerの **Variables** にある **Name** に `choice`、**Value** に `true` を入れて **Set**、**Click** を押すとRouteAへ進みます。もう一度Play Bookで開始し、値を `false` にするとRouteBへ進みます。

新しいBlockの演出時間もWaitも0なら即座に次へ進みます。シークバーの操作はBook再生のControllerやゲーム実行画面で試せます。

## 選択肢で入力を受け取る

選択肢やスライダーなどの入力部品は、スクリプトなしで使えます。[InputKitDemo.tscn](../Examples/InputKitDemo.tscn)（Claude Code作）を **F6** で再生すると、全種類を順に試せます。

1. 分岐直前のSegmentを選び、**+ Add Function · On End → Wait Input** を追加します。
2. **New** から部品の種類を選ぶと、`UI/Root` に作られて入力先に設定されます。**Edit** で内容、位置、大きさを編集します。
3. **Variable** に変数名を入れ、Routeの **Condition** で使います。点数の計算や本文への表示は[変数の使い方](Variables.md)を参照してください。

隠れている部品はWait Inputで待つ間だけ現れ、答えると消えて、入力も空に戻ります。[Is Shown](UI.md#表示と非表示を切り替える)を入れた部品は、待つ前から使え、答えた後も残ります。待つ前に押したボタンは、答えになりません。エディタでは[Controller](#controller)で回答します。

| 種類 | 操作 | 変数に入る値 | 条件の例 |
| --- | --- | --- | --- |
| Choice | 選択肢から一つ選ぶ | 選んだ値 | `answer == "押す"` |
| Button · Press | 押す | true | `answer` |
| Button · Hold | 押し続ける | 0〜1の割合。最後まで押すと1 | `power >= 0.5` |
| Button · Repeat | 連打する | 押した回数 | `taps >= 20` |
| Slider | 動かして決定する | 数値 | `energy > 50` |
| Toggle | オン／オフを選んで決定する | 項目が一つならtrue／false。複数なら[項目ごとの変数](#トグルの書き方) | `item_book` |
| Text | 文字を入力して決定する。**Lines** を2以上にすると複数行 | 文字列。**Numeric** がオンなら数値 | `answer == 42` |
| Dropdown | 一覧を開いて一つ選び、決定する | 選んだ値 | `country == "jp"` |
| Free Map | 絵の上の場所を選ぶ | 場所の **Value**。空欄なら **Label** | `place == "駅"` |
| Form | ページごとの質問に答えて決定する | [質問ごとの変数](#フォームを作る) | `quiz_q1 == 1` |
| Input Panel | 窓の中のボタンを押す | ボタンの **Submit** の値 | `reply` |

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

**Toggles** に `表示 | キー` を1行ずつ書きます。行頭に `[x]` を付けると最初からオンです。キーには英数字とアンダースコアを使います。表示の途中で改行したい所には `\n` と書きます。`Form` の `Choice` と `Toggle` でも使えます。

```text
[x] かさ | umbrella
本 | book
```

Variableが `item` なら、`item_umbrella` と `item_book` に真偽値、`item` にオンの数が入ります。

### フォームを作る

プロフィール、アンケート、テストのように、複数の質問をまとめて聞くときに使います。

1. Wait Inputの **New** から **Form** を選び、**Edit** を押します。
2. **Pages** に `NovelicaFormPage` を、その **Questions** に `NovelicaFormQuestion` を加えます。編集中に見るページは **Preview Page** で選びます。
3. 質問の **Name** に英数字の名前、**Type** に種類、**Options** に選択肢を入れます。答えなくてもよい質問は **Required** をオフにします。

Variableが `quiz`、質問の名前が `q1` なら、答えは `quiz_q1` に入ります。四択テストでは、選択肢を `144 | 1`、`124 | 0` のように書いて値を点数にし（同じ点数が複数あっても構いません）、`quiz_q1 + quiz_q2` のような式を **Update Variable** で合計します。前のページに戻って答えを直せます。

- 読んできた場面から選ばせるには、質問の **Type** を **Scene** にし、**Options** に `1位`、`2位`、`3位` のように1行ずつ書きます。答えは `quiz_質問_1` のように入る場面の番号です。**Sections** にSectionの名前を書くと、そこから選ぶ場面だけに絞れます。
- 送る前に確かめるには、**Confirmation** の **Confirm Text** を書きます。**Sent Text** は送った後の知らせです。
- 答えずに出るボタンは、**Cancel** の **Cancel Text** を書くと付きます。出たかどうかは `quiz_cancelled` で分かります。

### 地図から選ぶ

**New** から **FreeMap** を選び、**Background** に絵を、**Spots** に `NovelicaMapSpot` を加えます。2D画面でボタンをドラッグすると位置が変わります。場所の **Condition** が真になるまでの見え方は、**While Locked** で決めます。場所の **Answers** をオフにすると答えにはならず、地図の **Spot Pressed** の[Events](UI.md#部品をつなぐ)だけを行います。

### 制限時間

**Time Limit** に秒数を入れると残り時間のバーが出ます。0なら制限はありません。時間が切れると **Timeout Value** を回答にします。`true`、`3`、文字列などを書けます。空欄ならその時点の値を使い、選択肢のように途中の値がない部品ではfalseになります。シークバーをドラッグしている間、時間は止まります。

### 変数を画面に表示する

`UI/Root` に **NovelicaGauge** ノードを追加し、**Variable** に変数名を入れます。**Display** でバーと値の表示を選び、**Min Value**、**Max Value** でバーの範囲を、**Format** で `{value}点` のような書式を決めます。文字列の変数も値として表示できます。**Reveal** を **Shuffle** にすると、表示されたときに数字が入れ替わり、**Reveal Seconds** の後に本当の値で止まります。バーは数字が止まってから伸びます。**Count Up** は最小値から数え上げます。

### もう一度入力を求めるか

Wait Inputの **Save Answer** で選びます。回答は一回の再生の間だけ記録し、Play Bookで最初から再生すると消えます。

| Save Answer | 巻き戻しやジャンプで同じ入力に戻ったとき |
| --- | --- |
| オン（初期値） | 前の回答を変数に入れ直して、待たずに進む |
| オフ | もう一度入力を待つ。回答が変わると、同じSectionの後ろにあるGroupと、ほかのSectionのGroupを未確定に戻し、条件を評価し直す。同じ回答なら開いたRouteを維持する |

オフでも、答えずにシークバーで先へ進むと前の回答と経路のまま再生します。変数だけを書き換えても確定済みのRouteは変わりません。

## SegmentのFunction

Inspectorの **On Start** と **On End** では、横線で各Functionを区切ります。番号から次の区切りまでが、そのFunctionの設定です。

**On Start** は最初のBlockとその音声が始まる前、**On End** は最後のBlockとWaitの後に実行します。上から順に進み、未完了の項目で待ちます。矢印で移動、×で削除できます。待ち時間はBlockや音声のタイムラインに加算しません。

| Function | 動作 |
| --- | --- |
| Wait Click | UIが消費しなかった左クリックまたはタッチを待つ。[Enter、Space、ホイール](Segment.md#クリックで読み進める)でも進む |
| Wait Button | GodotのInput Mapアクション名（初期値 `ui_accept`）か、UIのRootからのボタンのパス（例 `Choices/Yes`）を指定 |
| Wait Input | [入力部品](#選択肢で入力を受け取る)を表示し、回答をVariableの名前で記録する |
| Wait Timer | Secondsの秒数を待つ |
| Wait Until | Expressionが真になるまで再評価する |
| Send Message | MessageとPayload（JSONオブジェクト）を一度送る。応答を待つには続けてWait Untilを置く |
| Open Screen | [ゲームの画面](UiSpec.md#物語から開く)（セーブ、ギャラリー、図鑑、自分で作った画面など）を開き、閉じるまで待つ。その画面がないとき、Bookだけを再生しているときは待たずに進む |
| Show Toast | [短い知らせ](UI.md#短い知らせを出す)を出す。`{変数}` を使える。待たずに進む |
| Update Variable | Expressionの値で変数を[更新](Variables.md#変数を更新する)する |
| BGM Stop / Ambient Stop | [曲や環境音を止める](Audio.md#入力に合わせて曲を止める)。Wait for Completionで停止を待つか選ぶ |
| Fade | 今の画面に[絵や色を重ねる](#画面を絵や色で覆う) |
| Call Segment | [Functional Segment](#functional-segment)を、値を渡して呼び出す |
| Set Next Segment | このSegmentの完了後の移動先を予約する。複数ある場合は最後の指定を使う |

### Controller

**Play Segment**、**Play Section**、**Play Book** で、エディタ内に操作盤が開きます。タイトルをドラッグすると移動し、位置は個人のエディタ設定に残ります。**×** で閉じても再生は続きます。再生パネルの **Controller** でもう一度開けます。**Stop** か再生終了で閉じます。Block TimelineのPlayは対象外です。

- 上部で現在のSection、Segment、Block、経過秒数と待ちの内容を確認します。Functional Segmentの呼び出し中は呼び出し先を、**Preview With** では指定した引数で再生中の写しを操作します。
- **Click** で読み進め、**Press …** でWait Buttonに応じます。飛ばせる動画では **Skip** が出ます。Wait Inputの選択肢はボタンを押し、文字とスライダーは入力して **Answer** を押します。そのほかの部品には回答例と **Custom…** があります。
- **Pause / Resume** で一時停止・再開します。**Previous**、**Restart**、**Next** とシークバーは、どの再生パネルから始めても、同じSection内の確定した経路をSegment単位で移動します。一時停止中に移動した場合も移動先から再生します。
- **Speed** はBook再生専用です。**Text** は文字の速さ、言語欄の **Original** は原文です。速度、文字の速さ、言語は停止時に戻ります。
- **Screen Controls** には表示中の部品が名前で並びます。部品の表示や条件に応じて押せる項目が変わります。画面を開く、スイッチを切り替える、ページを送るなどのEventsは再生用のUIで試せます。2D画面のクリックは引き続きノード選択に使えます。
- ページ付きのInput Panelでは **Screen Controls** からページを進めます。Scene Pickerはスライダーで場面を選び、順位ボタンで記録します。同じ順位に同じ場面をもう一度選ぶと解除します。ボタンのTextが空欄の場合、Screen ControlsとWait Inputの回答候補には **Button** と表示します。
- 再生中のGaugeは **Shuffle** と **Count Up** を表示します。通常の編集時は静止表示です。
- **Variables** で[変数](Variables.md)を1つずつ変更できます。呼び出しの引数は読み取り専用です。

再生中の操作はシーンやBookに保存されません。作者のスクリプトやEventsの **Call**、外部リンク、ゲームの終了、NovelicaPlayer専用の機能は実行しません。独自処理や実際の押し心地はゲームで確認してください。

手動で移動しても自動再生の範囲は変わりません。**Play Segment** では移動先の1本が終わると停止し、**Play Section** ではそのSectionの中で再生が続きます。Inspectorの選択は移動せず、もう一度Playすると選択した箇所から始まります。別SectionへのジャンプはBook再生で確認します。

Route内のSegmentから始めると、そのRouteを開いた状態で移動できます。未確定のGroupはシークできません。**Preview With** は物語の経路から独立しているため、渡した引数で一時停止・再開・やり直しを試せます。前後移動とシークは使えません。

### 画面を絵や色で覆う

**Fade** は、今の画面から指定した絵や色へ、**Duration** の秒数で切り替えます。背景、人物、文字がまとめて覆われ、シークバーなどのUIは残ります。

| To | 使いどころ |
| --- | --- |
| Picture | 任意の絵に切り替える |
| Color | 黒で暗転、白でホワイトアウト |
| Current Background | 人物と文字だけを消し、背景を残す |

覆った画面は、次のBlockが始まるまで残ります。次のBlockの背景は、そこから **Bg** の **Fade Duration** で切り替わります。たとえばOn Endで黒くし、次のSegmentの最初のBlockのFade Durationを1秒にすると、暗転から1秒で明けます。シークで通り過ぎたFadeは見せませんが、次の背景は同じ所から始まります。

## Functional Segment

決まった形のSegmentを一つ作り、絵や声だけを変えて何度でも呼び出します。章の見出しやアイキャッチに向いています。[FunctionalDemo](../Examples/FunctionalDemo.tscn)（Claude Code作、声の代わりに自作の合成音を使用）で試せます。

### 作って呼び出す

1. 呼び出したいSegmentで **+ Add Function · On End → Call Segment** を追加し、**New** を押します。Bookの下に `Functional` ができ、その中にSegmentが入ります。ツリーで分かりやすい名前に変えます。
2. **Edit** で開き、普通のSegmentと同じようにBlock、音声、Functionを作ります。
3. 変えたい所を引数にします。絵は **Bg Image** などの横の **⇐**、音はAudio Controlの **⇐** から **New Argument** を選びます。文字と数は **+ Add Argument** で加え、本文に `{名前}` と書きます。式の中でも使えます。
4. 呼び出し元のCall Segmentに引数が並ぶので、値を入れます。入れなければ **Initial Value** を使います。**↺** で初期値に戻ります。

引数にできるのは、背景、Image、話者とウィンドウの画像、音声ファイル、文字、数です。一つの引数を、いくつもの所につなげます。引数を削除すると、つないでいた所には初期値がそのまま残り、呼び出し元の値は消えます。Undoで戻せます。

### 編集中の見え方

画面とタイムラインは初期値で表示します。初期値のない音は、長さ0で名前だけを出します。**Segment Playback** の **Preview With** で呼び出し元を選ぶと、その値で再生します。

### 再生のきまり

- 番号とシークバーは呼び出し元のものです。Functional Segmentは数に入りません。
- 「>>」は次のSegmentへ、「<<」やブックマークからの再開は呼び出し元の先頭へ進みます。
- シークで通り過ぎた呼び出しは再生しません。背景、BGM、UI Controlsの結果は、通して見たときと同じになります。中の **Update Variable** は、ほかのFunctionと同じく実行しません。
- 引数はその呼び出しの中だけの値です。Bookの変数は変えません。中のUpdate Variableで引数は書き換えられません。
- 中の[Wait Input](#もう一度入力を求めるか)の回答は、呼び出しごとに記録します。
- [台詞の履歴](UI.md#台詞の履歴を見せる)には、呼び出したときに中の全文が残ります。
- Functional Segmentから、別のFunctional Segmentは呼べません。

## ゲーム連携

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

この例ではAutoplayをオフにし、ゲームの選択ボタンから `choose(true)` または `choose(false)` を呼びます。再生中は同じ辞書のキーを更新してください。変数は同じBookインスタンスで保持されます。初期値に戻す方法やほかの窓口は[変数の使い方](Variables.md#ゲームから使う)を参照してください。

## GroupとRoute

Groupの番号は[親ごとに振り直します](Section.md#sectionからの編集操作)。たとえば「放課後スキップ」の `[Group Bell]` はツリーで `Group1 Bell` と表示されます。**Label** を変更しても、ジャンプ先に指定したSegmentのIDは変わりません。

SectionとRouteの子にはSegmentとGroupを並べられます。Groupの子には **Add Route** でRouteを追加します。各Routeに最低一つ、直接または入れ子のGroup経由でSegmentを入れます。ツリーの上から最初に条件を満たしたRouteを選びます。空欄は常に成立するので通常は末尾に置きます。一致がなければその場で待ち、変数が変わると再判定します。

Routeが終わると、最後の画面で[Groupの音声フェードアウト](Audio.md#group終了時のフェードアウト)を待って外側の列に戻ります。Sectionの末尾ならSection終了です。合流後はBg、キャラクター、ウィンドウ、UI、継続音を初期状態から構築します。必要な演出は合流後の先頭で指定します。変数と確定した分岐は維持します。

### シークとジャンプ

- 未確定Groupには **Seek Length Mode** で仮の区間数を割り当てます。AverageはRoute長の平均を四捨五入、Randomは最短〜最長の整数を選んで再生中は固定、FixedはFixed Lengthを使います。
- 未確定Group以降へバーを動かして離すと元の位置に戻ります。Group到達時に選択したRouteを展開し、総区間数を更新します。入れ子も同じ規則です。
- 巻き戻しても一度開いたRouteは維持されます。選び直せるようにするには[Save Answer](#もう一度入力を求めるか)をオフにします。Play Bookで最初から再生すると選択履歴を初期化します。シークで飛ばしたSegmentのFunctionは実行しません。再び入ったSegmentのFunctionは再実行するため、ゲーム側で一度だけ受け取りたいイベントは処理済みフラグを管理してください。
- **Set Next Segment → Target** はBook全体の階層から選びます。未確定Group内の指定ならその経路を開きます。飛び越えた未確定Groupは仮の幅を保ち、その区間だけシークできません。後から順番にそこへ到達すれば条件を評価します。
- **Jump Priority** は初期値がオフです。確定したRouteと衝突した場合や対象が見つからない場合は **Fallback** を試します。Skipまたは代替先も無効なら通常進行です。オンなら指定先に合わせて確定済みRouteも切り替えます。時間が進まないジャンプの循環は停止してエラーを表示します。
- `book.seek_segment(index)` はシークバー左端を0とした区間番号を受け取ります。仮の区間や範囲外ならfalseを返します。通常のシークで分岐は変わりません。
