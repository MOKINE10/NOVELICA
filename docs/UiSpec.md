# UIの仕様

> **状態：[実装の順番](#実装の順番)の5段目まで実装済みです。** 部品の配置と見た目を `Style.json` で変え、作品のUIを `UI.json` に、ゲームの画面を `Screens.json` に保存できます。[スマホのひな形](#スマホ)と、`Gallery`、`Encyclopedia` を `UI.json` の部品として使うことは未実装です。書くと、読み込むときに名前を挙げて止まります。
>
> 部品の動きは[UIとシークバー](UI.md)、[インタラクション](Interaction.md)、[ゲームの画面](Game.md)を参照してください。

NOVELICAのUIを、特定のゲームエンジンに頼らないデータとして決めるための仕様です。`Assets` のデータがあれば、この仕様に対応したどのランタイムでも、UIの見た目と機能を再現できるようにします。

## 分担

| 決めること | 担当 |
| --- | --- |
| 部品の種類、[枠組み](#枠組みと配置ルール)、設定項目、動き方 | この仕様 |
| どの部品をどこに置き、中をどう並べ、どう見せるか | 作品のデータ（`Assets`） |
| 描画、入力の受け取り、部品の作り方 | ランタイム |

再現の基準は次のとおりです。

- **一致させる**：部品の種類、並び、位置と大きさ、色、画像、表示する条件、操作の結果、変数に入る値。
- **差を認める**：文字の輪郭と太さ、改行位置の細かなずれ、画像の拡大縮小の質、文字入力や読み上げなどOSの機能。

### 対象外

この仕様にない独自のUIは、プラットフォームとしてサポートしません。作者がランタイムを拡張して作り、ほかのランタイムへの移植も作者が行います。パズルやミニゲームがこれにあたります。

複数の作品で必要になったものは、基本の部品の組み合わせで作れるかを先に確かめ、作れなければ仕様への追加を検討します。

## ファイル

```text
Assets/
  UI/
    Style.json          標準の見た目
    Screens.json        ゲームの画面の構成と中身
    Translations/en.json  ゲームの画面の訳
    *.png               UIの画像
  Books/<Book名>/
    UI.json             作品のUI
    Style.json          作品だけの見た目（標準から変える項目だけ）
```

- 素材の場所は、ほかの作品データと同じく `UI/button.png` のように `Assets` から見た形で書きます。
- `UI.json` と `Screens.json` の先頭に `"ui_version": 2`（[部品だけの見た目](#部品だけの見た目)を使うときは3）、`Style.json` に `"ui_version": 1` を書きます。項目の追加では番号を変えず、以前のデータの意味が変わるときだけ上げます。[以前の版](#以前の版)も読めます。
- 知らない部品や機能があれば、ランタイムは再生前に名前と場所を知らせます。黙って省きません。

## 部品の書き方

```json
{
  "ui_version": 2,
  "events": {"pause_changed": [{"target": "Menu", "do": "SetShown", "value": "value"}]},
  "elements": [
    {
      "name": "Menu",
      "type": "Button",
      "place": {"from": "top_left", "distance": [32, 32], "size": [200, 64]},
      "settings": {"text": "メニュー"},
      "events": {"pressed": [{"target": "Phone", "do": "Show"}]}
    }
  ]
}
```

| 項目 | 内容 |
| --- | --- |
| `name` | 同じ親の中で重ならない名前。`Phone/Messages` のように親からの道筋で指す |
| `type` | [部品](#部品)の種類 |
| `place` | [位置と大きさ](#部品の位置) |
| `min_size` | 最小の `[幅, 高さ]` |
| `visible` | 最初に表示するか。初期値は `true`。窓と入力の部品は、代わりに `settings` の `start_open` を使う |
| `opacity` | 不透明度。0～100で、初期値は100。中の部品にも掛かる。表示、フェード、窓の動きは、この濃さを上限に進む |
| `settings` | 種類ごとの設定 |
| `enabled` | 操作できるか。初期値は `true`。`settings` に書く |
| `events` | [イベントとつなぎ](#イベントとつなぎ)。`elements` と同じ段に書くと、UI全体のイベントになる |
| `children` | 中に置く部品。後に書いたものを手前に描く |

### 部品の位置

```json
{"name": "Config", "type": "Button", "place": {"from": "top_right", "distance": [40, 30], "size": [160, 80]}}
{"name": "Caption", "type": "Text", "place": {"from": "bottom", "stretch": "x", "margin": [60, 60], "distance": [0, 40], "size": [0, 120]}}
```

| 項目 | 内容 |
| --- | --- |
| `from` | 親の枠のどこから測るか。`top_left`（省いたとき）、`top`、`top_right`、`left`、`center`、`right`、`bottom_left`、`bottom`、`bottom_right`、`text_window` |
| `distance` | そこから、部品の同じ側までの `[横, 縦]`。中央なら中央どうしの差で、右と下が正 |
| `size` | `[幅, 高さ]`。伸ばす向きの値は使わない |
| `stretch` | `x`、`y`、`both`。その向きは、親の枠に合わせて伸びる |
| `margin` | 伸ばす向きの両端の空き。`x` は `[左, 右]`、`y` は `[上, 下]`、`both` は `[左, 上, 右, 下]` |
| `rotation` `scale` `pivot` | 回転（度）、`[横, 縦]` の倍率、その中心（大きさに対する割合）。初期値なら書かない |

- 単位は、[基準の大きさ](#画面の大きさ)の中でのpxです。
- `text_window` は、画面の形が変わったとき本文のウィンドウと一緒に動きます。距離は左上から測り、`stretch` は使えません。物語の部品だけに書けます。
- 9つの点に当てはまらない位置は、`anchor` と `offset` で書きます。どちらも左、上、右、下で、辺の位置は「`anchor` × 親の大きさ + `offset`」です。どの書き方もこの形に直せるので、ランタイムはこの計算だけを備えれば足ります。計算は[ScreenPlace](../Core/Layout/ScreenPlace.gd)にあります。
- `Row`、`Column`、`Grid`、`List` の中では、並べ方に従うため位置は使わず、大きさだけを最小の大きさとして使います。
- 縦横比が違う画面での見せ方は、`Screens.json` の [`display`](#画面の大きさ)で決めます。

## フレームとスタイル

UIを、構造と動きを決める**フレーム**と、見た目を決める**スタイル**に分けます。フレームはNOVELICAが用意し、作者は増やせません。スタイルは作者が自由に変え、`Style.json` に保存します。フレームの種類を絞ることで、どのランタイムでも同じUIを再現できます。

小さなフレームは4種類、大きなフレームは2種類のスタイルを持ちます。名前は `Button1` のように番号を付けます。

| フレーム | スタイルの数 | 作品側で決めること | 状態 |
| --- | --- | --- | --- |
| `Button` | 4 | 番号、位置、文字、押したときの動き | 対応済み |
| `Toggle` `Slider` `TextInput` `Gauge` | 各4 | 番号、位置、文字、初期値 | 対応済み |
| `Choice` | 2 | 番号、位置、選択肢の文字と値 | 対応済み |
| `PlaybackButtons` `SeekBar` | 各2 | 番号、位置、文字。シークバーは長さと太さも | 対応済み |
| `BookList` `BookmarkList` `Dialog` | 各2 | 番号、一覧を出す範囲、案内文 | 対応済み |
| `Slides` `Gallery` `Encyclopedia` `Page` | 各2 | 番号、項目、文章。[ゲームの画面](#ゲームの画面)で使う | 対応済み |
| `Dropdown` | 4 | 番号、位置、選択肢の文字と値 | 対応済み |
| `FreeMap` | 2（一つの中でボタンの見た目は1種類） | 背景画像、ボタンの座標と文字、選んだときの値 | 対応済み |
| `Form` | 2 | 番号、ページと質問、ボタンの文字 | 対応済み |
| `Panel` `Toast` | 各2 | 番号、中の部品、動きと秒数 | 対応済み |
| `Log` | 2 | 番号、位置、残す数 | 対応済み |
| `Scene` | 2 | 番号、位置、順位のボタンの文字。部品の種類は `ScenePicker` | 対応済み |

- スタイルはフレームごとに独立しています。`Button1` を変えても選択肢は変わりません。例外は決定ボタンなど、フレームの中に付くボタンです。`Button1`〜`Button4` のどれを使うかをスタイルで選びます。
- 大きさはスタイルが決めます。作品は、部品の中心を置く位置と中身だけを決めます。選択肢の数が変わっても、一つずつの大きさは同じです。一覧は置いた枠の中に出し、入りきらない分をスクロールします。
- 長い文字は幅の中で折り返し、入りきらなければ高さが伸びます。
- 作品ごとに変えるときは、そのフレームのスタイルだけを作品の `Style.json` に書きます。

ふだんは選択肢などのまとまったフレームをそのまま使います。ボタンなどの小さなフレームを組み合わせて画面を作ることもできます。

### 部品の設定

| 設定 | 内容 |
| --- | --- |
| `sizing` | `Design` はスタイルの大きさで、置いた枠の中央に出す。`Fit Node` は枠いっぱいに広げる、以前の作品の動き |
| `design` | スタイルの番号。小さなフレームは1から4、大きなフレームは1か2。ボタンのフレームは0も書け、[スタイルなし](#部品だけの見た目)になる |

`Fit Node` では、選択肢とトグルの向きを `vertical`、一覧の列数と絵の高さを `columns` と `picture_height` で作品側が決めます。`Design` ではどれもスタイルが決めます。

### 部品だけの見た目

部品に `changes` を書くと、その部品だけ見た目が変わります。書き方は `Style.json` の1つのスタイルと同じで、違う項目だけを書きます。

```json
{"name": "Next", "type": "Button", "settings": {"text": "つぎへ", "design": 1},
 "changes": {"button": {"look": {"font_size": 60, "normal": {"color": "#204060"}}}}}
```

- 重ねる順は、ランタイムの初期値、共通の `Style.json`、作品の `Style.json`、部品の `changes` です。重ね方は作品の `Style.json` と同じで、後の項目が前の同じ項目だけを置き換えます。色を書いて画像を書かなければ、前の画像は消えます。
- 長さは、`Style.json` と同じく短い辺が1080の画面の単位です。
- `Style.json` のスタイルを持つ部品と `SeekBar` に書けます。`Text`、`Image`、`Box` は、これまでどおり `settings` に書きます。
- `design` が0のボタンは**スタイルなし**です。次の値から始めて `changes` を重ねます。大きさは `sizing` によらず `place` に従います。
  - `button` の `look`：`font` は共通の `Button1` と同じ。`font_size` は40、`text_align` は `center`、`padding` は0、`text_color` と `normal` の `color` は `#ffffff00`。
  - `bar` と `timer`：`hidden`。
- 見えない文字は場所を取りません。何も見えないボタンは、キーボードの選択から外します。
- 0は `Style.json` には書けません。

計算は[UiStyle](../Core/UI/UiStyle.gd)の `none` と `merged`、確認は `problem_of` にあります。

## 用意するフレーム

作者が部品を一つずつ並べなくて済むよう、よく使うまとまりをフレームとして用意します。

### 今あるものを揃える

| まとまり | フレーム |
| --- | --- |
| 物語への入力 | 選択肢、押す・長押し・連打、スライダー、トグル、文字入力 |
| 物語中の表示 | ゲージ、クリック待ちの印 |
| 再生の操作 | シークバーとプレビュー、前後と一時停止、再生速度、隠す、スキップ |
| ゲーム全体 | 話の一覧、ブックマークの一覧、起動画面、読み込み中、確認とお知らせの窓 |
| 設定の項目 | 音量、文字速度、言語、オン／オフ |

本文のウィンドウは[Block](Block.md)の一部で、設定はすでに作品のデータにあるため、ここには含めません。

### 新しく加える

| フレーム | 内容 | 今の代わり |
| --- | --- | --- |
| `PageText` | [画面を作る部品](#画面を作る部品)。スクロールする長い文章と絵。スタッフ、遊び方、規約に使う | なし |
| `Form` | [フォーム](#form)。複数の質問を一画面に並べる。ページの前後移動、未入力の確認、まとめての決定ができる。プロフィール、アンケート、テストに使う | Wait Inputを一問ずつ続ける |
| `Phone` | スマホの枠、ホーム、メッセージ、通話、写真。[ひな形](#スマホ)として作る | なし |
| `Encyclopedia` | [図鑑](#encyclopedia)。左の目次から選ぶと、右の窓に題名、絵、文章が出る | なし |
| `Gallery` | [ギャラリー](#gallery)。サムネイルか文字のボタンを格子に並べ、押すと移る | なし |
| `FreeMap` | 背景の好きな位置にボタンを置く。[地図や部屋の探索](#freemap)に使う | なし |
| `Toast` | 少しの間だけ出て消える知らせ。「メッセージが届いた」など | Sub Textで作る |

一覧から一つ選ぶ `Dropdown`、複数行の `TextInput`、外部のページを開く `LinkButton` もあります。`Phone` 以外は実装済みです。

#### Panel、List、InputPanel

`Panel` は中に部品を入れ、まとめて開閉する窓です。`children` に中の部品を書きます。

| 設定 | 内容 |
| --- | --- |
| `background` | 窓の背景を描くか |
| `blocks_clicks` | 何もない所のクリックを、後ろの物語に通さない |
| `start_open` | 最初から開いておく。Inspectorでは **Is Shown** |
| `closable` | 窓の外のクリック、右クリック、キャンセルキーでも閉じる |
| `close_after` | 読者が開いてから、中の部品を使わないままこの秒数がたつと閉じる。初期値は0で、閉じない。中を押している間は数えない |
| `motion` `duration` | 出入りの動きと秒数。`None`、`Fade`、`Up`、`Down`、`Left`、`Right`（その方向から出て、同じ方向へ戻る） |

- `Panel` は物語を止めません。読者が開いている間だけ物語を止める窓は、`StoryPanel` にします。設定は `Panel` と同じです。UI Controlsで開いたときは止めません。読者が開いた窓ごとに停止の理由を管理し、手動停止やほかの窓などの理由がすべてなくなると再開します。
- 変数や一時停止に合わせて開く窓は、[UIのイベント](#イベント)から `SetShown` へつなぎ、`closable` を `false` にします。
- 後に書いた窓が手前に出ます。外のクリックやキーで閉じるのは、一番手前の窓です。
- `InputPanel` は、[Wait Input](Interaction.md#選択肢で入力を受け取る)の入力先にする窓です。中の `Button` から[つないだ](#イベントとつなぎ) `Submit` が答えになります。[複数の入力をまとめる](#inputpanelで複数の入力をまとめる)こともできます。
- `List` は中の部品を `direction` の向きに並べ、はみ出せばスクロールします。`begins_at` を `End` にすると、メッセージのように最後から見せます。見た目を持たないので、スタイルの番号はありません。
- `List` とスクロールする部品（`Dropdown` の一覧、`Form`、`BookmarkList` など）は、中のボタンの上からでも指でスクロールできます。20pxまでの動きは押したものとして扱います。

#### InputPanelで複数の入力をまとめる

決まった並びの `Form` では足りないときに、入力部品を好きな位置に置き、答えを一度に受け取ります。

- `InputPanel` の中の `TextInput`、`Dropdown`、`Toggle`、`Slider`、`ScenePicker`、`ValueText` に `answer_name` を書くと、部品ごとの決定ボタンは出ず、`InputPanel` が開いている間は常に使えます。
- `Submit` の `value` を省くと、すべての答えをまとめて渡します。変数の名前と値の決まりは[フォーム](#form)と同じで、`変数名_answer_name` に入ります。
- `required` の初期値は `true` です。必須の答えが足りない間は渡さず、同じイベントの後のつなぎも行いません。
- `missing_element` に `InputPanel` の中の部品の道筋を書くと、答えが足りないまま進もうとしたときに、その部品を表示します。足りない答えがなくなると消えます。
- `paged` を `true` にすると、直下の `Panel` をステップとして一つずつ見せます。`NextPage` と `PreviousPage` でめくります。次へ進むには、そのステップの必須の答えが要ります。戻るときは要りません。`Submit` で前のステップの答えが足りなければ、そのステップに戻ります。
- ステップのある `InputPanel` の中では、文字の `{page}`、`{pages}` と、式の `page`、`pages` に、今のステップと数が入ります。窓の `page_changed` からボタンの `SetShown` へ `"value": "page == pages"` とつなぐと、最後のステップだけのボタンになります。

`ScenePicker` は、スライダーで選んだ場面を、`buttons` に書いた順位のボタンに入れる部品です。`Form` の質問の `Scene` と同じ規則で、`sections` で範囲を絞れます。`shown_text` を `All` にすると、場面の最初の文章だけでなく、すべての文章を空白でつないで見せます。このとき、文を画面に残すために出し直しただけのBlockは飛ばします。同じウィンドウ、同じ話者で、直前のBlockまでに出ていた文（書き足した分を含む）と同じ文がそれに当たります。空白と改行の違いは問いません。間に別の文や、文のないBlockが入れば、同じ台詞でも見せます。`lines` は文章に空ける行数で、入りきらない文章は `…` で終わります。初期値は3です。

`buttons` を空にすると、順位のボタンのないスライダーになります。

- 値は今の場面の番号（1から）です。見た場面がまだなければ、値はありません。
- `answer_name` を書くと番号そのものが答えになります。書かなければ、ほかの入力部品と同じく `start_open` を `true` にして表示し、[`from`](#イベントとつなぎ)で番号を読みます。
- `SetValue` で番号の場面へ動きます。範囲の外は端の場面になります。
- ステップをめくっても番号は残り、`InputPanel` を空に戻すと1に戻ります。
- ボタンの段がなくなるので、`Fit Node` ではスライダーの位置が下がります。部品の高さで合わせます。

ボタンのある `ScenePicker` は、値を持たず、`value_changed` も出しません。答えは順位ごとの番号です。

#### ValueText

[つなぎ](#イベントとつなぎ)で渡された値を見せて、覚える文字です。`InputPanel` の中では、答えの一つにできます。

| 設定 | 内容 | 初期値 |
| --- | --- | --- |
| `answer_name` | 答えの名前。空なら見せるだけ | 空 |
| `required` | 答えが要るか | `true` |
| `format` | 見せ方。`{value}` が値になる | `{value}` |
| `empty_text` | 値がない間の文字 | 空 |

- 値は数、文字、真偽です。数は数のまま変数に入ります。空の文字も値で、値がないこととは区別します。
- `AddValue` は数だけを足します。値がなければ0から数えます。
- `Reset` で値がなくなります。`InputPanel` を空に戻すときも、`answer_name` の有無によらずなくなります。ブックマークには残りません。
- 文字の見た目は `Text` と同じ `settings`（`align`、`wrap`、`font`、`font_size`、`color`、`outline`、`outline_color`）で決めます。スタイルの番号はありません。
- `format` と `empty_text` は翻訳の対象です。

```json
{"name": "Button1", "type": "Button", "settings": {"text": "1位"}, "events": {"pressed": [
  {"target": "Survey/Rank1", "do": "SetValue", "from": "Survey/Scenes", "value": "value"}
]}},
{"name": "Rank1", "type": "ValueText", "settings": {"answer_name": "fun_1", "required": false}}
```

#### Form

```text
Form
└ form            窓
  ├ title         ページの題名
  ├ questions     中身（はみ出せばスクロールする）
  │ ├ text        説明
  │ ├ picture     絵
  │ └ question    質問一つ
  │   ├ label     質問文
  │   └ options（option）、dropdown、field、lines、control（value と slider）のどれか。
  │              場面選びは scene（picture、text、control、ranks（rank））
  ├ missing       未入力の知らせ
  └ buttons（cancel、back、progress、next）
```

```json
{
  "name": "Profile",
  "type": "Form",
  "settings": {
    "pages": [
      {"title": "あなたについて", "questions": [
        {"name": "agree", "label": "同意しますか？", "options": "はい | true\nいいえ | false"},
        {"name": "country", "type": "Dropdown", "label": "国", "options": "日本 | jp\nほか | other"},
        {"name": "free", "type": "Text", "label": "感想", "lines": 4, "required": false}
      ]}
    ]
  }
}
```

- 質問の `type` は `Choice`（省いたとき）、`Toggle`、`Dropdown`、`Text`、`Slider`、`Scene` です。`options` の書き方は[入力部品](Interaction.md#選択肢の書き方)と同じです。
- `required` の質問に答えるまで、次のページへ進めません。前のページにはいつでも戻れ、答えは残ります。
- 最後のページの決定で、すべての答えをまとめて返します。Wait Inputの変数が `profile` なら、`profile_country` のように質問の `name` が付きます。`Toggle` は `profile_質問_キー` です。
- `Scene` は、読んできた場面をスライダーで選びます。選んでいる場面の絵、章名、最初の文章を見せ、`options` の1行（`1位` など）ごとに置いたボタンを押すと、その場面の番号を答えにします。同じボタンをもう一度押すと取り消します。答えは `profile_質問_1` のように、行の番号か `1位 | first` の `first` が付きます。1行だけなら `profile_質問` です。番号は、選べる場面の中での順番で、1から数えます。選べるのは、通ってきた場面のうち今より前のものです。`sections` にSectionの名前を1行に一つずつ書くと、そのSectionだけから選びます。
- `confirm_text` を書くと、送る前に確認の窓（`yes_text` と `no_text`）を出します。断っても答えは残ります。`sent_text` を書くと、送った後に知らせを出し、`close_text` で閉じます。
- `cancel_text` を書くと、答えずに出るボタンが付きます。必須の質問が空でも押せ、`cancel_question` を書けば確認します。このときは `profile_cancelled` だけが `true` になります。答えて出たときは `false` です。
- 答えなかった質問の変数は変えません。
- 未回答の質問があるまま次へ進もうとすると、その質問の題を `missing` の文字色にし、最初の一つが見える所までスクロールします。知らせる文は `missing_text`、数値欄に数字以外が入っているだけのときは `number_text` です。
- `Choice` と `Dropdown` は、点数のように同じ値の選択肢を複数持てます。印は選んだ一つだけに付けます。
- 日本語入力の変換中に欄の外を押したら、変換中の文字も答えに含めます。

#### Toast

短い知らせを出し、`seconds` が過ぎると消します。`most` を超えると古いものから消えます。Function `Show Toast` か機能の `Toast` から出します。部品を置かない作品では、画面の右上に出ます。シークすると消えます。

#### Log

読んだ台詞を上から古い順に並べます。物語の部品だけで、ゲームの画面には置けません。

| `settings` | 内容 |
| --- | --- |
| `max_entries` | 残す数。初期値は300 |
| `show_speaker` | 話者名を出すか |
| `open_with_wheel` | 物語の途中でホイールを上に回すと、親をたどって最初の窓を開く。ほかの窓や画面が出ている間は開かない |
| `keep_speaker_space` | 話者のいない文でも話者の行を空け、文の高さを揃える。初期値は `false` |
| `hide_others` | 窓が開いている間、本文の窓と、その窓より後ろの部品を描かない。`Never`（初期値）、`Opened with Wheel`（ホイールで開いたときだけ）、`Always`。表示の状態は変えないので、ブックマークやつないだ機能には影響しない |

記録は部品ではなく[ReadingLog](../Core/Text/ReadingLog.gd)が持ち、数は置いた `Log` の `max_entries` の最大です。`Log` がなければ記録しません。

- On Startを終えて最初のBlockを始めるときに、SegmentのすべてのMain Textを、Blockの順に記録します。Offsetは見ません。途中で次へ飛ばしても残ります。変数値もその時のものを使います。前のBlockから同じ話者と文が残っているだけなら加えません。`append` で続けた文は、続ける相手がそのウィンドウの最後の項目なら、Segmentが違ってもその項目に足し、違えば新しい項目にします。
- 文そのものではなく、Segment、ウィンドウの名前、BlockのIDと、文にある変数の値を持ちます。見せるときに、今の言語の文を探します。Blockが消えていれば、その文を省きます。
- Segmentを始めるとき、最後の項目が同じSegmentのものなら、これから読むBlockの分を消します。やり直しでは重ならず、ほかの場面を挟めば続きに加わります。
- ブックマークの `log` に入れます。省かれていれば空として扱います。
- Main Textの `show_in_log` が `false` なら加えません。
- 開くと一番下から始まります。
- `body` の `padding` は一覧の中身に付き、一緒にスクロールします。件数が少なくて場所が余るときは、`body` の `align` の縦が `start` なら上、`end` なら下に寄せます。
- `scroll_bar` は、中身が入りきらないときに右端に出します。幅は `min_size` の1つ目です。`hidden` が `true` なら、出さずにスクロールだけできます。
- `Style.json` に `Log` のない作品では、`Toast` の見た目を借ります。

#### Encyclopedia

図鑑、用語集、人物紹介などに使います。目次と内容を一つの画面に並べ、選び直しても画面は移りません。

```text
Encyclopedia
├ index           左の目次（はみ出せばスクロールする）
│ ├ category      分類の見出し（分類がなければ出ない）
│ └ entry         項目の名前
└ page            右の窓（はみ出せばスクロールする）
  ├ title         題名
  ├ picture       絵（なければ出ない）
  └ text          文章
```

```json
{
  "name": "Words",
  "type": "Encyclopedia",
  "settings": {
    "items": [
      {"name": "ねこ", "category": "動物", "picture": "Img/cat.png", "text": "よく寝る。", "condition": "met_cat"}
    ],
    "while_locked": "Unknown"
  }
}
```

- 開いたときは、選べる最初の項目を表示します。
- `title` を書くと、目次の名前と違う題名を出せます。
- 目次の幅、絵の大きさ、間隔、見た目は[スタイル](UI.md#スタイルを編集する)で変えられます。
- [ゲームの画面](#ゲームの画面)に置けます。`UI.json` の部品として物語に重ねる使い方は、まだできません。`Gallery` も同じです。

#### Gallery

ボタンの格子です。内容の表示は持たず、押すと項目の `on_press` に従って移ります。

```text
Gallery
└ cards           ボタンの並び（はみ出せばスクロールする）
  └ card          ボタン一つ
    ├ picture     サムネイル
    └ label       文字
```

```json
{
  "name": "Pictures",
  "type": "Gallery",
  "settings": {
    "pictures": [
      {"picture": "Img/beach.png", "label": "海", "condition": "seen_beach"},
      {"label": "登場人物", "on_press": "Open Screen", "screen": "Encyclopedia"}
    ],
    "while_locked": "Disabled"
  }
}
```

- `picture` と `label` のどちらか、または両方を書きます。
- `on_press` は押したときの動きです。`Show Image`（初期値）は `image` の絵を全画面で開き、押すと戻ります。`image` を省くと `picture` を見せます。`Open Screen` は `screen` の画面を開きます。`Open Link` は、確認してから `link` のページを外部で開きます。ほかの[機能](#機能付きの部品)とは組み合わせられません。

#### 解放の条件

`Encyclopedia`、`Gallery`、`FreeMap` の項目には `condition` を付けられ、真になるまで選べません。その間の見え方は `while_locked` で決めます。`Unknown` は「？？？」、`Disabled` は暗く表示、`Hidden` は出しません。「？？？」の文字は `unknown` で変えられます。

作品を最初から始めても残したい解放の状態には、[Save In](Variables.md#変数の一覧)がSystemかSharedの変数を使います。

#### FreeMap

背景の絵と、好きな位置に置いたボタンの組み合わせです。

```text
FreeMap
├ background      背景
└ spots
  └ spot          ボタン一つ
    ├ picture     画像（なければ文字だけ）
    └ label       文字
```

```json
{
  "name": "Town",
  "type": "FreeMap",
  "settings": {
    "background": "Bg/town.png",
    "spots": [
      {"label": "駅", "position": [0.25, 0.6], "value": "station"},
      {"label": "神社", "position": [0.7, 0.3], "value": "shrine", "condition": "heard_rumor"}
    ]
  }
}
```

- `position` は背景の左上を0、右下を1とした、ボタンの中心です。背景の大きさを変えても、絵の同じ場所に付いていきます。
- `fit` が `Contain` なら背景の全体を収め、`Cover` なら置いた枠いっぱいに広げます。
- Godotでは、背景の上でボタンをドラッグして置けます。
- [Wait Input](Interaction.md#選択肢で入力を受け取る)の入力先にすると、選んだ場所の `value` が答えになります。省くと `label` が答えです。選択肢と同じように、続きをGroupとRouteで分けられます。場所の `answers` を `false` にすると答えにならず、`spot_pressed` のイベントだけを出します。`value` にその場所の値が入ります。`always_shown` を `true` にすると、始めから出ます。Inspectorでは **Is Shown** です。

### 用意しないもの

既読スキップとオート再生の操作、会員登録とログイン、アンケートなどの送信、開発用のメニューは用意しません。送信が必要な作品は、Functionの[Send Message](Interaction.md#ゲーム連携)か部品のシグナルで受け取り、作者が実装します。

## ゲームの画面

ゲームの画面は、どれも[部品](#部品の書き方)の並びです。題名もボタンも一覧も部品で、画面を開くのは `OpenScreenButton` です。画面の数、名前、移り方は作者が決めます。NOVELICAは、次の名前の画面だけを自分で開きます。

| 名前 | 開くとき |
| --- | --- |
| `Startup` | 最初。なければ `Title` から始まる |
| `Title` | `Startup` の後、`TitleButton`、物語の終わり |
| `Menu` | 物語の途中で、Escを押したとき。`story_right_click` が `Open Menu` なら右クリックでも開く |
| `Loading` | Bookの読み込みが間に合わない間 |

```text
Startup → Title ⇄ ボタンで開く画面（Books、Load、Gallery、Config など）
            ↓
          物語 ⇄ Menu ⇄ ボタンで開く画面（Save、Load、Config など）
            ↓
          ending_screen（書いたとき）→ Title
```

### 画面の項目

| 項目 | 初期値 | 内容 |
| --- | --- | --- |
| `elements` | `[]` | 部品の並び。後に書いたものを手前に描く |
| `role` | `Screen` | `Screen` はボタンで開く画面。`Story` は、ほかの画面が出ていない間だけ物語に重ねる。`ui_scale` が効き、`OpenScreenButton` では開けない |
| `events` | `{}` | [画面のイベント](#イベント) |
| `over` | `false` | `true` なら、下の画面や物語を隠さずに重ねる。下に見えている画面は操作できない |
| `background` | なし | 画面を埋める背景の絵 |
| `music` `music_volume` | なし、100 | この画面と、ここから開いた画面で流す曲 |
| `press_twice` | `false` | 一度目の押下でボタンを選び、二度目で決まる |
| `icons` `icon_size` | `[]`、`[96, 96]` | 選んだボタンの左に、その中の一つをでたらめに出す |
| `select_sound` | なし | 一度目に鳴る音。二度目にはボタンの音が鳴る |

### 画面を作る部品

書き方は[UI.json](#部品の書き方)と同じです。

```json
{
  "screens": {
    "Title": {
      "background": "Bg/classroom2.png",
      "elements": [
        {"name": "Glow", "type": "Effect", "settings": {"appear": 1.0}, "children": [
          {"name": "Logo", "type": "Text", "place": {"from": "top", "distance": [0, 120], "size": [1320, 180]}, "settings": {"text": "題名", "font_size": 110, "outline": 6, "outline_color": "#d0407a"}}
        ]},
        {"name": "Start", "type": "StartButton", "place": {"from": "bottom", "distance": [0, 190], "size": [400, 90]}, "settings": {"text": "はじめから", "music_fade": 1.5, "transition": 0}}
      ]
    }
  }
}
```

| 項目 | 内容 |
| --- | --- |
| 使える部品 | `Group`、`Row`、`Column`、`Grid`、`List`、`Effect`、`Text`、`Image`、`Box`、`Button`、`SegmentButton` を除く[機能付きのボタン](#機能付きの部品)、`Panel`、`SpeedSlider`、`TextSpeedSlider`、`VolumeSlider`、`SettingToggle`、`LanguageButtons`、`HideButton`、`BookList`、`BookmarkList`、`Choice`、`Press`、`Slider`、`Toggle`、`TextInput`、`Dropdown`、`Form`、`FreeMap` |
| 画面だけの部品 | `Slides`、`Gallery`、`Encyclopedia`、`PageText`、`UiScaleSlider`。物語の `UI.json` には書けない |
| つなぎ | 同じ画面の中の部品と、[プレイヤーの変数](#保存)。`ShowToast` と `Submit` は使えない |

画面だけの部品は、`settings` に中身の並びを持ちます。

| 部品 | 主な設定 |
| --- | --- |
| `Slides` | `slides`（`text`、`picture`、`picture_fit`、`se`、`se_volume`、`se_offset`、`design`）、一枚の秒数 `seconds`、現れて消える `fade`、終わった後の `next_screen` |
| `Gallery` | `pictures`（`label`、`picture`、`condition`、`on_press`、`image`、`screen`、`link`）、`while_locked`、`unknown` |
| `Encyclopedia` | `items`（`name`、`title`、`category`、`picture`、`text`、`condition`）、`while_locked`、`unknown` |
| `PageText` | `text`、`parts`（`picture`、`text`。両方書けば絵が上） |
| `UiScaleSlider` | なし。80〜130% |

- `OpenScreenButton` の `screen` に、ない画面の名前を書くと警告になります。読み込みは続け、押しても何も起きません。
- 画面を閉じると、中の `Panel`、`Slides`、入力の部品、選んだボタン、つなぎで変えた文字や表示は最初の状態に戻ります。変数の値は残ります。
- 画面の入力の値を残すときは、`value_changed` か `submitted` から変数へつなぎます。
- `Save` だけを使い `Load` を省く構成は、保存しても開けません。`Load` だけなら、自動保存から再開できます。
- 画面の名前に `.`、`:`、`@`、`/`、`%`、`"`、`|` は使えません。

### 物語から開く

「ここで図鑑を開く」「章の終わりにセーブを出す」といった場面のために、画面を開くFunction [Open Screen](Interaction.md#segmentのfunction)を使います。開けるのは、`role` が `Screen` で、`Startup`、`Title`、`Books`、`Load`、`Config`、`Menu`、`Loading` 以外の画面です。閉じると物語の続きへ進みます。Bookを単独で再生しているときや、その画面を使わないゲームでは、何もせず進みます。再開したブックマークの位置から `Open Screen` を通れば、もう一度開きます。`Save` を開く場所は、Segmentの始まりではなく終わりが向いています。

選択肢やフリーマップのように場面ごとに変わるものは、ゲームの画面ではなく作品の `UI.json` に置きます。

### 保存

`Assets/UI/Screens.json` に保存します。ゲームを増やすときは、別のフォルダに別の名前で置けます。

```json
{
  "ui_version": 2,
  "variables": [{"name": "visits", "type": "Number", "initial": 0}],
  "books": [{"book": "SuKawaii", "title": "作品の題名", "picture": "Img/cover.png"}],
  "ending_screen": "Staff",
  "screens": {
    "Title": {
      "background": "Bg/title.png",
      "music": "Audio/title.ogg",
      "elements": [
        {"name": "Start", "type": "StartButton", "place": {"from": "center", "distance": [0, 0], "size": [520, 84]}, "settings": {"text": "はじめから"}},
        {"name": "Album", "type": "OpenScreenButton", "place": {"from": "center", "distance": [0, 104], "size": [520, 84]}, "settings": {"text": "思い出", "screen": "Album"}}
      ]
    },
    "Album": {
      "elements": [
        {"name": "List", "type": "Gallery", "place": {"stretch": "both", "margin": [60, 140, 60, 140]}, "settings": {"pictures": [{"picture": "Img/beach.png", "label": "海", "condition": "seen_beach"}]}},
        {"name": "Back", "type": "BackButton", "place": {"from": "bottom", "distance": [0, 36], "size": [440, 84]}, "settings": {"text": "戻る"}}
      ]
    },
    "Staff": {"elements": [{"name": "Text", "type": "PageText", "place": {"stretch": "both", "margin": [60, 60, 60, 60]}, "settings": {"text": "脚本　…"}}]}
  },
  "dialog": {"design": 1, "yes": "はい", "no": "いいえ"},
  "autosave": true,
  "transition": 0.6
}
```

- `variables` は、プレイヤーが持つ変数です。画面のつなぎで変え、画面の文字に `{visits}` のように書いて出します。物語を始めても画面を移っても戻らず、ゲームを閉じても残ります。同じ名前を[Shared](Variables.md#変数の一覧)で登録したBookとは、同じ値を使います。
- `ending_screen` は、物語の終わりに見せる画面です。閉じるとタイトルへ戻ります。
- `story_right_click` は、物語の途中の右クリックの働きです。`Open Menu`（初期値。`Menu` を開く）、`Hide Interface`（本文とUIを隠し、次のクリックで戻す）、`Nothing` から選びます。画面や窓を開いている間は、値によらず前に戻るか閉じます。キャンセルキーは、値によらず `Menu` を開きます。
- `transition` は物語と画面の間の暗転の秒数です。
- 訳は `Assets/UI/Translations/<言語>.json` に置きます。`entries` の `source` が元の文字、`text` が訳です。画面の文字が `source` と同じなら `text` に差し替え、なければ元の文字を出します。`{value}` は表示する直前の値に置き換えます。作り方は[ゲームの画面を翻訳する](Translation.md#ゲームの画面を翻訳する)を参照してください。
- `books` の `scene` は、GodotがBookのシーンを探すためだけの項目です。`Books/<Book名>.tscn` にあれば省けます。ほかのランタイムは `book` の名前で `Assets/Books` を探します。
- 使える項目と、省いたときの値は[UiScreens](../Core/UI/UiScreens.gd)にすべて書いてあります。知らない項目があれば、名前を挙げて止まります。
- 画面はBookの外にあるので、`condition` やつなぎの式には、プレイヤーの変数と[Shared](Variables.md#変数の一覧)の変数を使います。

### 画面の大きさ

`Screens.json` の `display` に、初期値と違うものだけを書きます。

```json
{"display": {"size": [1920, 1200], "fit": "Responsive", "ui_scale": 110, "widest": [21, 9], "bars": "#224466"}}
```

| 項目 | 初期値 | 内容 |
| --- | --- | --- |
| `size` | `[1920, 1080]` | 作品の[基準の大きさ](Game.md#画面の大きさを決める)。Bookの大きさは `Book.json` の `screen_size` にあり、違えばこの中に収める |
| `fit` | `Contain` | `Contain`、`Cover`、`Stretch`、`Responsive`。違いは[ゲームの画面](Game.md#画面の大きさに合わせる)を参照 |
| `pictures` | `Zoom` | `Responsive` で基準より縦に長いときの絵。`Zoom` か `Show More` |
| `ui_scale` | 100 | 物語に重ねる本文のウィンドウ、UI、`role` が `Story` の画面の倍率（%）。50〜200 |
| `narrowest` `widest` | 横長なら `[4, 3]` `[12, 5]`。基準がその外なら、基準まで広げる | `Responsive` で合わせる縦横比の範囲 |
| `bars` `bars_image` | `#000000`、なし | 帯の色と画像 |
| `bars_image_mode` | `Cover` | Coverは中央基準で全面を覆う。Tileは画面左上から原寸で反復し、帯ごとに起点を変えない |
| `bars_image_tint` | `#ffffffff` | 画像に乗算するRGBA。単色の帯に重ねる |
| `min_window` | `[640, 360]` | 窓の最小の大きさ |

計算は[ScreenFit](../Core/Layout/ScreenFit.gd)にあります。窓の大きさから、ゲームの単位での広さ、窓の中の位置、倍率を返します。ゲームの広さが基準の大きさを下回ることはありません。

- **絵**　`Cover` は基準の枠ごと拡大し、はみ出しを切ります。`Responsive` は高さを基準に拡大し、横幅だけを画面に合わせます。人物は画面の下端に立ったままになります。`pictures` が `Show More` なら拡大せず、基準の枠を縦の中央に置き、背景と動画だけを画面全体に広げます。基準より横に長い画面では、どちらも同じです。
- **本文とUI**　部品は大きさを保ち、`place` に書いた所からの距離で置きます。本文のウィンドウの `Auto` は、画面を縦横それぞれ三つに分け、部品の中心がある所の端か中央を選びます。再生中に推測するのは、本文のウィンドウだけです。
- **倍率**　離れていた部品が重なるか、画面の外に出る場合は、そうならない所まで下げます。作者と読者の倍率を掛けた値が上限です。

### 独自の画面

Godotでは、画面に[Godotだけの部品](Game.md#完全カスタマイズ)も置けます。推奨はせず、画面の機能は `Screens.json` にだけ加えます。書けない部品は `Screens.json` に入らず、ほかのランタイムでは出ません。その画面を選ぶと、Inspectorに **Only in Godot** と名前が出ます。

## 部品

### 基本

| 種類 | 役割 | 主な設定 | 今の実装 |
| --- | --- | --- | --- |
| `Panel` | 部品をまとめる枠。開閉できる | 開閉の動き | `NovelicaPanel` |
| `Image` | 画像 | 画像、収め方 | Godotのノード |
| `Text` | 文字。`outline`（px）と `outline_color` で縁取りを付けられる。`答え {score}` のように書くと変数の今の値を表示する。値のない名前は書いたまま残る | 文字、揃え方 | Godotのノード |
| `Button` | 押したことを[イベント](#イベント)で知らせる。`design` を0にすると何も描かず、`place` の範囲全体で押下を受け取る。キーボードでは選べない | 文字 | `NovelicaButton` |
| `Effect` | 中の部品を、出るたびに薄い状態から現す。または明るさをゆっくり往復させる。自分では何も描かない | `appear`（現れる秒数）、`delay`（始めるまでの秒数）、`pulse_from`、`pulse_to`（濃さ。0〜1）、`pulse_seconds`（往復の秒数） | `NovelicaEffect` |
| `Row` `Column` `Grid` | 横、縦、格子に並べる | 間隔、列数 | Godotのノード |
| `List` | 同じ形の項目を並べ、はみ出せばスクロールする | 向き、間隔、最初に見せる端 | `NovelicaList` |

### 入力

表示していれば、いつでも操作できます。部品は物語を知らず、値と「決定した」という知らせだけを持ちます。

- `settings` の `start_open` を `true` にすると、始めから表示します。初期値は `false` です。
- [Wait Input](Interaction.md#選択肢で入力を受け取る)は、部品を表示して物語を止め、決定した値を変数に入れます。その後、始めに隠れていた部品は、隠してから入力を空に戻します。窓が動きながら閉じるときは、消え終わってから空にします。始めから出ていた部品は、表示も入力も変えません。
- 待つ前に決定した値は、答えになりません。待つ前に入れた文字やつまみの位置は、そのまま使えます。
- 窓や `Form` の中の入力は、窓と一緒に開閉し、まとめて答えます。

| 種類 | 答え | 今の実装 |
| --- | --- | --- |
| `Choice` | 選んだ値 | `NovelicaChoice` |
| `Press` | 押した、押し続けた割合、連打の回数 | `NovelicaPressButton` |
| `Slider` | 数値 | `NovelicaSlider` |
| `Toggle` | オン／オフ | `NovelicaToggle` |
| `TextInput` | 文字か数値 | `NovelicaTextInput` |
| `InputPanel` | つないだ `Submit` が渡した値か、[中の入力部品の答え](#inputpanelで複数の入力をまとめる)。スマホの返信などに使う | `NovelicaInputPanel` |
| `ScenePicker` | 選んだ場面の番号。`InputPanel` の中で使う。`buttons` が空ならスライダーだけ | `NovelicaScenePicker` |
| `ValueText` | つなぎで渡された値。`InputPanel` の中で `answer_name` を書いたとき。[詳細](#valuetext) | `NovelicaValueText` |
| `Dropdown` | 一覧から選んだ値 | `NovelicaDropdown` |
| `FreeMap` | 選んだ場所の値 | `NovelicaFreeMap` |
| `Form` | すべての質問の答え | `NovelicaForm` |

### 再生と設定

| 種類 | 役割 | 今の実装 |
| --- | --- | --- |
| `SeekBar` | 区間の表示と移動、プレビュー。`number_place` を `Center` にすると、ドラッグ中だけ番号を画面の中央に大きく出す。`picture_place` を `Top Left` にすると、画像と章名を左上に固定する。どちらも省くと `Knob` で、つまみと一緒に動く。読者がボタンかシークバーで移動すると、移動先の番号だけを `number_place` の位置に0.2秒出し、0.1秒で薄れさせる。`knob_zoom` に1より大きい倍率を書くと、つまんでいる間、つまみが0.083秒で増える分の62.5%まで、0.5秒でその倍率まで大きくなる。`grab_height` は[つかめる範囲の高さ](UI.md#つかめる範囲を広げる)で、初期値は96。`Slider`、`SpeedSlider`、`TextSpeedSlider`、`VolumeSlider`、`UiScaleSlider` にもあり、初期値は48。初期値のときは書き出さない | `UILayer/Root/SeekBar` |
| `PlaybackButtons` | 前、やり直し、一時停止、次。並び順はスタイルの `order` で決める | `NovelicaPlaybackButtons` |
| `SpeedSlider` `TextSpeedSlider` | 再生と文字の速さ。`SpeedSlider` の `icons` は7段階それぞれの絵。`hide_after` に秒数を書くと、ボタンだけを見せ、押すとスライダーが出て、使わないまま時間がたつと消える。`knob_icon` を `true` にすると絵がつまみになり、`name_place` を `Knob` にすると、名前がつまみの下に付いて動く | 同名の部品 |
| `ClickMark` | クリック待ちの印。`place_at` を `Text End` にすると、最後の文字の右に `gap` だけ離して出す。`image_last` は、次のクリックで本文の窓が替わるときの絵で、省くと `image` のまま。`pulse_from` と `pulse_to` で、`period` ごとに濃さを往復させる | `NovelicaClickMark` |
| `HideButton` `SkipButton` | 絵だけにする、動画を飛ばす | 同名の部品 |
| `Gauge` | 変数をバーや値で見せる。`reveal` で、出たときに数え上げるか、でたらめな数を見せてから止める。でたらめな数の間、バーは空のままにし、止まってから伸ばす。`reveal_sound` は止まったときに鳴る音 | `NovelicaGauge` |
| `Toast` | 短い知らせを出す場所 | `NovelicaToast` |
| `Log` | [読んだ台詞の一覧](#log) | `NovelicaLog` |
| `VolumeSlider` `SettingToggle` `LanguageButtons` | 音量、設定、言語 | 同名の部品 |
| `BookList` `BookmarkList` | 話とブックマークの一覧 | 同名の部品 |
| `Slides` | 起動画面を順に見せる | `NovelicaSlides` |

どの部品にも `press_sound`（押したときの音）を書けます。省くとスタイルの `sound` が鳴ります。

設定項目と細かな動きは、実装するときに今の部品から一つずつ書き写し、ここから参照できるようにします。

## 枠組みと配置ルール

選択肢やブックマーク一覧は、ボタンを一つずつ並べて作るものではありません。部品が枠組みと動きを持ち、作者は中身と配置ルールだけを決めます。HTMLとCSSの関係に近い分け方です。

| Webでの役割 | NOVELICAでの担当 |
| --- | --- |
| HTML（構造） | 仕様が部品ごとに決める。中の各部に決まった名前が付く |
| CSS（並べ方と見た目） | `Style.json`。各部の名前に対して書く |
| 動き | 仕様が決め、ランタイムが実装する |

### 枠組み

部品の中の名前です。標準の値は [Assets/UI/Style.json](../Assets/UI/Style.json) にすべて書いてあります。

```text
BookmarkList
└ body            全体の並び
  ├ guide         案内文
  └ cards         枠の並び（はみ出せばスクロールする）
    └ card        枠一つ（削除するときは delete_card で描く）
      ├ main
      │ ├ picture 場面の画像
      │ └ info
      │   ├ name    番号と題名
      │   ├ chapter 章名
      │   └ time    保存した日時
      └ text      台詞
```

| フレーム | 各部の名前 | 使う部品 |
| --- | --- | --- |
| `Button` | `body`（`button`、長押しの `bar`）、`timer` | `Press`、`HideButton`、`SkipButton`、`Button` |
| `Toggle` | `options`（`option`、`submit`）、`timer` | `Toggle`、`SettingToggle`、`LanguageButtons` |
| `Slider` | `body`（`control` の中に `value` と `slider`、`submit`）、`timer` | `Slider`、`SpeedSlider`、`TextSpeedSlider`、`VolumeSlider`、`UiScaleSlider` |
| `TextInput` | `body`（`field`、`submit`）、`timer` | `TextInput` |
| `Gauge` | `body`（`name`、`bar`、`value`） | `Gauge` |
| `Choice` | `options`（`option`）、`timer` | `Choice` |
| `PlaybackButtons` | `body`（`previous`、`restart`、`pause`、`next`） | `PlaybackButtons` |
| `SeekBar` | `bar`、プレビューの `preview`（`picture`、`number`、`chapter`）、中央の `center_number` | `SeekBar` |
| `BookList` | `body`（`cards` の中に `card`。`card` は `picture`、`name`、`text`） | `BookList` |
| `BookmarkList` | 上の図 | `BookmarkList` |
| `Dialog` | `window`（`text`、`buttons` の中に `button`） | 確認とお知らせの窓 |
| `Slides` | `page`（`text`） | `Slides` の一枚 |
| `Page` | `body`（`text` と `picture` の並び） | `PageText` |
| `Gallery` | `cards`（`card` の中に `picture` と `label`） | `Gallery` |
| `Encyclopedia` | `body`（`index` の中に `category` と `entry`、`page` の中に `title`、`picture`、`text`） | `Encyclopedia` |
| `Dropdown` | `body`（`button`、`submit`）、開いた一覧の `list`（`item`）、`timer` | `Dropdown` |
| `Panel` | `panel`、`timer` | `Panel`、`InputPanel` |
| `Form` | [上の図](#form)と `timer` | `Form` |
| `FreeMap` | `card`（`picture`、`label`）、`timer` | `FreeMap` |
| `Toast` | `toasts`（`toast` の中に `text`） | `Toast` |
| `Log` | `body`（`entry` の中に `speaker` と `text`）、`scroll_bar` | `Log` |

`timer` は残り時間です。設定用の部品には `submit` と `timer` が出ません。設定のスライダーは `control` だけを並べます。

枠組みは作品から変えられません。いらない部分は、配置ルールの `hidden` で隠します。別の構造が必要なら、基本の部品で組むか、[対象外](#対象外)の独自UIになります。

### 配置ルール

`Style.json` の `designs` に、スタイルの名前、各部の名前、ルールの順に書きます。

| 項目 | 内容 |
| --- | --- |
| `direction` | `row`（横）、`column`（縦）、`grid`（格子） |
| `columns` | 格子の列数 |
| `gap` | 項目の間隔。`[横, 縦]` とも書ける |
| `align` | 余った場所での寄せ方。`start`、`center`、`end`、`stretch`。`[横, 縦]` とも書ける |
| `align_self` | その部分だけの寄せ方 |
| `grow` | 余った長さを分け合う割合。0なら最小の長さ |
| `min_size` | 最小の `[幅, 高さ]` |
| `size` | `sizing` が `Design` のときの `[幅, 高さ]`。この部分は伸ばさず、並びの中央に置く |
| `padding` | 内側の余白。一つの数か `[左, 上, 右, 下]` |
| `hidden` | その部分を表示しない |
| `design` | フレームの中に付くボタンが使う `Button` の番号。`Form` の中の部品では、それぞれ `Slider`、`Toggle`、`TextInput`、`Dropdown` の番号。`size` を省くか0にすると、大きさもそのスタイルに従う。`arrow`、`arrow_size`、`knob_zoom`、`placeholder_italic` は、いつも借りたスタイルのものを使う |
| `marks` | トグルの文字の前に付ける印。`[オフ, オン]` |
| `mark_images` `mark_size` | トグルの文字の前に付ける絵 `[オフ, オン]` と、その幅の上限。0なら絵の大きさのまま |
| `paused_design` | `PlaybackButtons` の `pause` だけ。一時停止の間に使う `Button` の番号 |
| `arrow` `arrow_size` | `Dropdown` の `button` だけ。右端に置く矢印の絵と、その高さ。絵を書かなければ `▼`、高さが0なら文字と同じ大きさ |
| `knob_zoom` | `Slider` の `slider` だけ。つまんでいる間のつまみの倍率。1で変えない。大きいつまみが出ている間、元のつまみは描かない。シークバーは部品の `knob_zoom` で決める |
| `placeholder_italic` | `TextInput` の `field` だけ。`true` で案内文だけを斜体にする |
| `corner` | `SeekBar` の `preview` だけ。`picture_place` が `Top Left` のときの左上の位置。初期値は `[48, 48]` |
| `sound` | 押したときに鳴る音。`Audio/Tap.wav` のように書く。押せる部分だけに書ける。中に付くボタンは、省くと使うスタイルの音になる。作品の `Style.json` に空の文字を書くと、標準の音を消す |
| `order` | 中の部分の並び順。`["next", "pause", "restart", "previous"]` のように名前を並べる。使える部分と初期の順は[UiStyle](../Core/UI/UiStyle.gd)の `ORDERS` にある。書かなかった部分は後ろに続く |
| `look` | [見た目](#見た目) |

```json
{
  "ui_version": 1,
  "designs": {
    "Choice1": {
      "options": {"direction": "column", "gap": 24},
      "option": {"size": [720, 96], "look": {"font_size": 30}}
    },
    "BookmarkList1": {
      "cards": {"columns": 3, "gap": 16},
      "picture": {"min_size": [256, 144]},
      "chapter": {"hidden": true}
    }
  }
}
```

書くのは変えたい所だけです。何も書かなければ標準の配置になります。選択肢が2個でも5個でも、同じルールで並びます。

並び順を選べる部分には、`{"designs": {"PlaybackButtons1": {"body": {"order": ["next", "pause", "restart", "previous"]}}}}` のように `order` を書けます。

部品を画面のどこに置くかは、スタイルではなく部品の[`place`](#部品の位置)に書きます。

`sizing` が `Fit Node` の部品には、`Style.json` の `fit_node` に部品の名前ごとに書いたルールを、スタイルに重ねます。`size` は使いません。以前の作品のための設定なので、新しく変える必要はありません。

CSSそのものは採用しません。すべてのランタイムで同じ結果にするため、項目を上の表と[見た目](#見た目)に絞り、並べ方の計算もこの仕様で決めます。計算は `Core/` に置き、結果を対応の確認に使います。

## イベントとつなぎ

部品は、起きたことを**イベント**で知らせ、外から頼めることを**基本機能**として持ちます。イベントから、部品の基本機能か変数の操作へつなぐものが**つなぎ**です。ここに書いた範囲は、どのランタイムでも同じに動きます。

```json
{"name": "Plus", "type": "Button", "settings": {"text": "＋"}, "events": {"pressed": [
  {"target": "Level", "do": "AddValue", "value": "1"},
  {"do": "SetVariable", "variable": "count", "operation": "Add", "expression": "1"}
]}}
```

| 項目 | 内容 |
| --- | --- |
| `target` | 相手の部品。UIの一番上からの道筋で書く。同じ `UI.json` か、同じ画面の中だけ |
| `do` | [基本機能](#基本機能) |
| `from` | 値を読む部品。`target` と同じ書き方。省くとイベントの値を使う |
| `value` `expression` | [式](Variables.md#条件と計算式)。文字列は `"\"はい\""` のように書く |
| `when` | 式が真のときだけ行う。省くといつも行う |
| `at` | `reached` と `dropped` だけ。境目の数 |

- 上から順に行います。
- `from` を書くと、`value`、`text` の `{value}`、`when`、`expression` の `value` が、イベントの値ではなく、その部品の今の値になります。読めるのは `Slider`、`Toggle`、`TextInput`、`Dropdown`、`Press`、ボタンのない `ScenePicker`、`ValueText` です。まだ値がなければ、警告を出さずにそのつなぎを飛ばします。
- 式の `value` はイベントの値、`story_paused` は一時停止の間だけ真、ほかの名前は変数です。画面では、プレイヤーの変数です。
- つなぎで値が変わったときも `value_changed` を出します。同じ値なら出しません。つなぎが輪になって止まらないときは、フレームをまたぐ値・変数・一時停止の通知も含め、同じ連鎖を32段で打ち切って警告を出します。新しい操作は別に数えます。
- 計算できない式と、ない部品への道筋は警告になり、そのつなぎだけを飛ばします。

### イベント

| イベント | 出す部品 | 起きたとき | `value` |
| --- | --- | --- | --- |
| `pressed` `released` | `Button` と機能付きのボタン | 押した、離した | |
| `value_changed` | `Press`、`Slider`、`Toggle`、`TextInput`、`Dropdown`、`Form`、ボタンのない `ScenePicker`、`ValueText` | 値が変わった | 今の値 |
| `submitted` | 入力の部品と `InputPanel` | 決定した | 答え |
| `reached` `dropped` | `Slider` | 値が `at` 以上になった、以下になった | 今の値 |
| `turned_on` `turned_off` | `Toggle` | オンにした、オフにした | 項目の値 |
| `spot_pressed` | `FreeMap` | 場所を押した | 場所の値 |
| `page_changed` | `InputPanel`、`Form` | ページが変わった | 番号 |
| `deleting_changed` `can_delete_changed` | `BookmarkList` | 削除モード、消せるものの有無が変わった | 真か偽 |
| `shown_changed` | すべて（`ValueText` を除く） | 表示が変わった | 真か偽 |
| `hovered` `unhovered` | すべて（`ValueText` を除く） | 指した、外れた | |
| `started` | UI | Bookが始まった | |
| `pause_changed` | UI | 一時停止が変わった | 真か偽 |
| `variables_changed` | UI、画面 | 変数が変わった | |
| `opened` `closed` | 画面 | 開いた、閉じた | |

`Text`、`Image`、並べる枠、`Effect`、`SeekBar` はイベントを出しません。UIのイベントは、シークとロードの後にも、今の変数と一時停止で一度ずつ出します。このときは動きを付けず、Bookの `SetVariable` も行いません。復元による `shown_changed` や、次のフレームで伝わる `value_changed` など、その後のつなぎにもこの扱いを引き継ぎます。独自スクリプトの処理は作者が管理します。

### 基本機能

| 機能 | 持つ部品 | 内容 |
| --- | --- | --- |
| `Show` `Hide` `ToggleShown` `SetShown` | すべて | 表示する、隠す、切り替える、`value` が真なら表示する |
| `SetEnabled` | 操作できる部品 | `value` が真なら操作できる |
| `SetValue` | `Slider`、`Toggle`、`TextInput`、`Dropdown`、`ScenePicker`、`ValueText` | 値を `value` にする |
| `AddValue` | `Slider`、`ValueText` | `value` を足す |
| `ToggleValue` | `Toggle` | オンとオフを反転する |
| `Reset` | 入力の部品、`InputPanel`、`ValueText` | 初期値に戻す。`ValueText` は値をなくす |
| `SetText` | `Text`、`Press`、ボタン | 文字を `text` にする。`{value}` と `{変数}` を使える |
| `SetImage` | `Image` | 画像を `image` にする |
| `Submit` | `InputPanel` | `value` を答えにする。省くと、[中の入力部品の答え](#inputpanelで複数の入力をまとめる)をまとめて渡す |
| `NextPage` `PreviousPage` | `InputPanel`、`Form` | ページを進める、戻す |
| `ToggleDeleting` | `BookmarkList` | 削除モードを切り替える |
| `ShowToast` | `Toast` | `text` を[知らせ](#toast)として出す。`target` を省くと標準の場所に出す |
| `SetVariable` | 変数 | `variable` を `expression` で更新する。`operation` はUpdate Variableと同じ |

### 機能付きの部品

NOVELICAの機能が付いた部品です。何が起きるかはこの仕様で決め、ランタイムが実装します。ボタンは、`pressed` のつなぎを先に行い、最後に自分の機能を行います。

| 種類 | 押すと | 設定 |
| --- | --- | --- |
| `StartButton` | 先頭のBookを最初から始める | `music_fade`（画面の曲を小さくする秒数。終わってから始める）、`transition`（暗転の秒数。0なら暗転せず、−1ならゲームの設定） |
| `ContinueButton` | 一番新しいブックマークから続ける。なければ押せない | |
| `OpenScreenButton` | 画面を開く | `screen`、`needs_bookmark`（データがない間は押せない） |
| `BackButton` `TitleButton` `QuitButton` | 一つ前の画面へ戻る、タイトルへ戻る、ゲームを終える | |
| `SegmentButton` | Segmentへ移る。`UI.json` だけで使える | `segment`（ID） |
| `LinkButton` | URLを見せて確かめてから開く | `link`。`https://`、`http://`、`mailto:` だけ。`{変数}` は値に置き換える |
| `ResetSettingsButton` | 設定を最初に戻す | |
| `ImageButton` | 絵を全画面で見せ、押すと戻る | `picture` |
| `StoryPanel` | 読者が開いている間、物語を止める窓 | `Panel` と同じ |

どのボタンにも `question` を書けます。書くと、機能の前に確認の窓を出し、その間は物語を止めます。画面を移るボタンは、Bookを単独で再生しているときは出ません。

[再生と設定](#再生と設定)の部品、`Gallery`、`Encyclopedia`、`Slides`、`BookList`、`BookmarkList`、`ScenePicker` も機能付きの部品です。

### 作者が決めること

NOVELICAが保証するのは、部品と、この節のつなぎの動きです。何を表示し、いつ隠すかは作者が決めます。必要なボタンを隠したり、テンプレートのつなぎを消したりすると、その画面は使えなくなります。

Godotでは、自作スクリプトのメソッドにもつなげます。`UI.json` には入らず、保存後に **Only in Godot** として名前が出ます。

### 以前の版

2との違いは、`changes` と、スタイルなしの `design: 0` です。2までの `"area": true` は `design: 0` に置き換え、`"area": false` は捨てます。

`ui_version` が1のファイルは、読み込むときに次の形へ置き換えます。

| 以前の形 | 今の形 |
| --- | --- |
| `Button` の `actions` | つなぎか、機能付きのボタン |
| `condition`（`Panel` と `Button`） | 始めは隠し、UI、画面、`InputPanel` のイベントから `SetShown` |
| `pauses_story` が真で、ボタンから開く `Panel` | `StoryPanel` |
| `FreeMap` の場所の `actions` | `spot_pressed` のつなぎ |
| `PlaySound` | 部品の `press_sound` |
| `SendMessage` | なくなった。置き換えずに警告を出す |

イベントも新しい種類の部品もない `UI.json` は、これまでどおり1で保存します。

## 見た目

各部の `look` に書きます。並びだけを決める部分（`body` など）には書けません。

```json
{
  "ui_version": 1,
  "designs": {
    "Button1": {
      "button": {
        "look": {
          "font": "Font/NotoSansCJKjp-Black.otf",
          "font_size": 34,
          "padding": [28, 14, 28, 14],
          "normal": {"color": "#0d172beb", "border": 2, "border_color": "#ffffff59", "radius": 12, "text_color": "#ffffff"},
          "pressed": {"image": "UI/SystemButtonPushed.png", "slice": [16, 16, 16, 16]}
        }
      }
    }
  }
}
```

| 描くもの | 状態 |
| --- | --- |
| ボタン、選択肢、一覧の枠 | `normal`、`hover`、`pressed`、`focus`、`disabled` |
| トグル | `normal`、`hover`、`on`、`on_hover`、`focus`、`disabled` |
| 文字、窓 | `normal` |
| 入力欄 | `normal`、`focus`。`placeholder_color`、`caret_color`、`caret_width`、`selection_color` も書ける |
| ゲージ、残り時間 | `track`、`fill` |
| スクロールバー（`Log` の `scroll_bar`） | `track`、`handle`、`handle_hover`、`handle_pressed` |
| スライダー、シークバー | `track`、`fill`、`fill_hover`、`knob`、`knob_hover`、`knob_disabled`。つまみの直径は `size`。つまみが画像のときは `size` を使わず、`knob_image_size` に長い辺のpxを書く。縦横の比は保ち、0か省略なら画像の大きさのまま描く。シークバーの線の位置は変わらない。`knob_offset` は、つまみを線から下げるpx（負なら上げる） |

- 状態に書いていない項目は `normal` を使います。`on_hover` は `on`、`fill_hover` は `fill`、つまみは `knob`、`handle_hover` は `handle`、`handle_pressed` は `handle_hover` を使います。
- `text_align` は文字の寄せ方で、`start`、`center`、`end` です。`vertical_align` は、文より高い場所での縦の位置で、`start`（上）、`center`、`end`（下）、`auto` です。文字だけに書けます。省くか `auto` にすると、その部品の普段の位置（長い文章は上、短い文字は中央）になります。`Log` とシークバーには効きません。`radius` は一つの数か、左上から時計回りの4つの数です。
- ボタン、トグル、文字、入力欄には `outline`（縁取りのpx）と `outline_color` を書けます。
- 同じ4つには `letter_spacing`（字間に足すpx。負なら詰める）も書けます。`line_spacing`（行間に足すpx。負なら詰める）は文字だけです。省くと、字間は0、行間は3です。
- `SeekBar` の `frame` は、プレビューの画像を囲む枠です。`padding` の分だけ画像の外側に広がります。
- 背景は、色と枠で描くか、画像を使うかを選びます。`slice` は、伸ばさずに残す画像の端の幅（左、上、右、下）です。
- 一覧の枠と窓の中身は、`padding` の分だけ内側に置きます。
- 探す順は、作品の `Style.json`、標準の `UI/Style.json`、ランタイムの初期値です。項目ごとに重ねます。
- ゲーム全体の画面には、標準の見た目を使います。

## ひな形

よく使うUIは、基本の部品と機能を組み合わせたひな形として配ります。作品に入れると普通の `UI.json` の中身になり、自由に変えられます。ランタイムにひな形専用の処理は要りません。

### スマホ

| 画面 | 組み立て |
| --- | --- |
| 本体 | `Panel` と画像。`Show` と `Hide` で出し入れする |
| ホーム | `Grid` に並べた `Button`。未読の印の `Image` は、UIの `variables_changed` から `SetShown` へつなぐ |
| メッセージ | `List` に吹き出し。返信は `InputPanel` の中の `Button` と `Submit` |
| 通話 | `Panel` に `Image` と `Text`。応答と拒否は `Submit` |
| 写真 | `Grid` の `Button` から、大きな `Image` の `Panel` を開く |

返信や応答は変数に入るので、続きは[GroupとRoute](Interaction.md#groupとroute)で分けられます。

## 状態の扱い

| 状態 | シーク | ブックマーク |
| --- | --- | --- |
| [UI Controls](UI.md#blockのui-controls)による表示 | 今と同じく復元する | 保存する |
| [UIのイベント](#イベント)からのつなぎ | 今の変数と一時停止で決め直す | 変数から決まる |
| `Panel` の開閉、ほかのつなぎで変えた表示、文字、画像 | 最初に戻す | 最初の状態から始める |
| 入力の途中の値 | そのまま残す | 残さない |
| `List` の位置 | 残さない | 残さない |

物語の途中で必ず開いて見せたい `Panel` は、読者の操作に任せず、UI Controlsで表示します。

## Godotでの編集

- これまでどおり、Sceneツリーと2D画面で配置します。**Save TXT** で `UI.json` を書き出し、**Reload TXT** で読み戻します。
- 両方のファイルに書けることは `UI.json` が優先です。`UI.tscn` はGodot用の控えで、`UI.json` で表せない設定も持ちます。
- 仕様にないノードやスクリプトは、保存後にBookのInspectorの状態欄へ名前を出します。その部分は `UI.tscn` にだけ残り、`UI.json` では `Custom` として位置だけを書きます。
- `UI.json` のない作品は、今の `UI.tscn` をそのまま使います。読み込むだけでは変換せず、次のSave TXTで `UI.json` を作ります。
- **Look** は、部品だけの値を `changes` に書きます。スタイルそのものは編集用のシーンで変えます。共通のものは `Designs/`、作品専用のものは `Books/<Book名>/Designs/` にあり、シーンを保存すると対応する `Style.json` に書き込みます。[使い方](UI.md#スタイルを編集する)
- 編集用のシーンにはスタイルの値を残しません。開くたびに `Style.json` から読みます。Godotだけの道具なので、ほかのランタイムには要りません。
- 影、傾きなど `Style.json` で表せない設定と、足したノードは、保存時に名前を知らせます。
- `hidden` や `align` など編集用のシーンに出ないルールは、`Style.json` をテキストで編集します。シーンを保存しても残ります。
- ゲームの画面は、`NovelicaPlayer` のシーンで編集します。テンプレートはエディタの道具で、ほかのランタイムには要りません。画面と部品はノードで、シーンを保存すると `Screens.json` に書き込みます。間違いがあるときと、JSONが外で変わって食い違うときは書き込みません。[使い方](Game.md#画面を作る)
- クリック待ちの印は、画像と色を部品のInspectorで決めるため、スタイルの番号を持ちません。
- ノードに設定したGodotのThemeは、`Style.json` より優先します。ほかのランタイムには伝わりません。

## 対応の確認

見本作品の [UiPartsDemo](../Examples/UiPartsDemo.tscn) は、5段目の部品をすべて使います。これを広げてすべての部品と機能を使うものにし、操作に対する結果（表示中の部品、位置、変数の値）の記録を用意します（記録は未作成）。同じ操作で記録と一致すれば、そのランタイムは対応済みとします。見た目は画面を並べて人が確かめます。

### 移植の基準

ランタイムは、NOVELICAの代表作「A01」を再現できる範囲を最低限サポートします。次の表の部品と機能がそろわないランタイムは、対応済みとしません。

| A01の場面 | 使うもの |
| --- | --- |
| タイトル、規約とスタッフの長い文章、設定 | `Title`、`Page`、`Config` |
| 再生中の前後、やり直し、一時停止 | `PlaybackButtons` |
| シーク中と移動した直後の大きな数字、左上の画像と章名 | `SeekBar` の `number_place` を `Center`、`picture_place` を `Top Left` |
| 一時停止の間だけ出るボタン | UIの `pause_changed` から `SetShown` |
| 考える、OK、タッチなどのボタン | `Press`、`InputPanel` |
| 五問の四択テスト。前の問題に戻って直せる | `Form` と `Choice`。値に点数を書く |
| 重み付きの採点と、点数で変わる反応 | Update Variable、[GroupとRoute](Interaction.md#groupとroute) |
| 3秒間数字が入れ替わり、点数で止まる演出 | `Gauge` の `reveal` を `Shuffle`、`reveal_seconds` を3 |
| 名前や年齢の入力、約200の国の一覧、未入力の知らせ | `Form` の `Text` と `Dropdown` |
| 10ページのアンケート。トグル、スライダー、複数行の感想 | `Form` |
| 好きな場面を1位から3位まで選ぶ質問 | `Form` の `Scene` |
| 送る前の確認と、送った後の知らせ。答えずに出るボタン | `Form` の `confirm_text`、`sent_text`、`cancel_text` |
| ボタンを押した音、点数が決まった音 | スタイルの `sound`、`press_sound`、`Gauge` の `reveal_sound` |
| 一度目で選び、二度目で決まるタイトル。選んだボタンの顔の絵 | `Title` の `press_twice`、`icons`、`select_sound` |
| 絵の付いた速度のスライダー。使わないと消える | `SpeedSlider` の `icons` と `hide_after` |
| つまむと大きくなるシークバーのつまみ | `SeekBar` の `knob_zoom`、`knob_offset` |
| 部品を自由に置いたタイトルとメニュー。物語の上に重なるメニュー | `Screens.json` の `elements` と `over` |
| 縁取りの付いた文字、ゆっくり現れる部品、明滅する案内 | `outline`、`Effect` |
| 画面の端を押すと出て、使わないと消える速度のスライダー | `Button` の `design: 0`、`Panel` の `close_after`、`SpeedSlider` の `knob_icon` |
| 文の終わりに出るクリック待ちの印。窓が替わる前は別の絵 | `ClickMark` の `place_at`、`image_last` |
| 一時停止の間だけ変わるボタンの見た目、枠の付いたプレビュー | `paused_design`、`SeekBar` の `frame` と `corner` |
| 独自の配置のアンケート | `InputPanel` の `paged` と `ScenePicker` |
| 欄の右端の矢印、斜体の案内文、つまむと大きくなるスライダー | `arrow`、`placeholder_italic`、`knob_zoom` |
| 曲線で変わるBGMの音量 | 音声の[Fade Curve](Audio.md#操作とフェード) |
| 英語の画面 | `Assets/UI/Translations` |
| ホームページ、投稿、フォロー、メール | `LinkButton` |
| 回答の送信 | Functionの `Send Message`。送り先のプログラムは作品が用意する |

A01の台詞の履歴は、`StoryPanel` の中の[`Log`](#log)で作ります。

## 実装の順番

1. **今ある部品**（実装済み）：枠組みの名前を決め、`Style.json`（配置ルールと見た目）と作品の `UI.json` に対応する。今はプログラムに書いてあるカードの大きさや間隔も `Style.json` へ出す。標準の見た目と動きは変えない
2. **スタイルの編集**（実装済み）：フレームごとにスタイルを分け、編集用のシーンを作る
3. **ゲームの画面**（実装済み）：`Screens.json` と、今ある画面の移り方。`Menu` と `Settings` を作り、タイトル、メニュー、コンフィグ、セーブ、ロード、話の一覧を対応させる
4. **画面の追加**（実装済み）：`Page`、`Gallery`、`Encyclopedia`、`ShowImage`、Functionの `Open Screen`
5. **物語の中の部品**（実装済み）：`Panel`、`List`、`InputPanel` とイベントのつなぎ。`FreeMap`、`Toast`、`Form`、`Dropdown`、複数行の `TextInput`、`LinkButton`
6. **スマホ**：ひな形と見本作品

## 決めていないこと

| 論点 | 案 |
| --- | --- |
| メッセージの追加 | 全部を `UI.json` に並べ、`variables_changed` からのつなぎで現す。台本のTXTから書く方法は、使ってみて必要なら加える |
| 巻き戻したときの既読やメッセージ | 変数は巻き戻らないので、出たまま残る。巻き戻しに合わせて消すかは、スマホを作るときに決める |
| 図鑑とギャラリーの解放 | 変数で決める。物語に出た絵を自動で解放する方法は、使ってみて手間なら加える |
| ギャラリーと図鑑の数 | ゲームに一つずつ。図鑑は分類で分ける。ギャラリーにも分類が必要かは、作るときに決める |
