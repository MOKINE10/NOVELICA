# ゲームデータをSDKに渡す

[GodotからSupabase・Firebaseへ直接送るサンプル](BackendTrial.md)

[Supabase・Firebase・PlayFabで1件ずつ試す](BackendWeb.md)

ゲームのシーンで **NovelicaPlayer** の直下に **NovelicaGameData** を一つ追加します。Bookだけで起動する作品では **NovelicaBook** の直下に置きます。Playerに置くと、開始したBookに自動で接続します。設定はシーンに保存されます。

**Enabled** の初期値はオフです。この間は `snapshot()` が空の辞書を返し、通知も届きません。作品側が必要な同意を確認してから有効にしてください。ノード自身は通信、記録、端末の識別、過去のイベントの再送を行いません。

## 何を取り出すか

| Inspector | 指定例 | 受け取る内容 |
| --- | --- | --- |
| Book Variables | `Result`, `S1` | Bookの指定変数を各レコードの `variables` に入れる |
| Player Variables | `play_count` | Playerの共有値を `player_variables` に入れる |
| Inputs | `Survey.rank`, `Question1` | Wait Inputの入力元と任意の欄名。前者はrankだけ、後者は回答全体 |
| Messages | `graded` | Send Messageの名前とPayload全体 |
| Include Text | オン | 現在のBlockのMain Textを話者と本文の配列 `texts` で取得。翻訳・変数展開済みの全文 |

リストは各要素を個別に登録し、大文字と小文字を区別します。InputsはWait InputのInputと同じパスです。フォーム名だけを指定すると自由記述を含む全欄が届きます。欄名を指定するときはフォーム名単体を併記しないでください。変数は存在する文字列、真偽値、有限の数値だけを渡します。選択した変数と本文はすべての通知に付くため、用途別にノードを分けることもできます。

## 受け取り方

次は作品側のNodeから接続する例です。対象をGameDataと命名し、同じ親の下に置きます。

```gdscript
extends Node

@onready var source: NovelicaGameData = $"../GameData"

func _ready() -> void:
    source.event_ready.connect(receive)

func set_consent(allowed: bool) -> void:
    source.enabled = allowed

func current() -> Dictionary:
    return source.snapshot()

func receive(record: Dictionary) -> void:
    if record.event == "message" and record.details.name == "graded":
        var result = record.variables.get("Result")
        if result != null:
            # ここで作品のSDKに渡す。JSONが必要なら JSON.stringify(record)。
            pass
```

通知は同期です。再生を止める重い処理は避け、送信はSDK側で非同期に行います。接続前の通知は届きません。利用者ID、プレイ回数、同意の保存、重複排除、再送は作品側で管理します。

## レコードの読み方

現在値は `version`（1）、`unix_ms`、`platform`、`language`、`speed_level`、`text_speed` を持ちます。Playerでは `screen`、Bookでは `book_id` と `paused`、再生位置が決まると `section_id`、`segment_id`、`rate`（実効倍率）、`block_id` が加わります。未確定の位置は省略します。通知にはさらに `event` と `details` が付きます。

| event | タイミングとdetails |
| --- | --- |
| block_started | Block開始時。segment_idとblock_id。再訪でも届く |
| seek | Bookのシーク受付時。移動先はdetails.segment_id。表示開始は後続のblock_started |
| paused / resumed | 一時停止状態の変化 |
| speed_changed / text_speed_changed | 倍速設定・文字速度の変更 |
| screen_changed | Playerの画面変更。screen |
| input_submitted | 新しい入力を受理した時。input、variable、value。復元やタイムアウトでは届かない |
| message | 指定したSend Messageの実行時。name、payload |
| book_finished | Book完了時。book_id |

回答そのものは `input_submitted` の `details.value` を使います。この時点ではまだ変数への反映前です。採点結果はUpdate Variableの後にSend Messageを置き、該当する `message` の `variables` から取ります。シークでFunctionが再実行されると同じ合図が届く場合があります。
