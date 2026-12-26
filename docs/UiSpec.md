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
- 各ファイルの先頭に `"ui_version": 1` を書きます。項目の追加では番号を変えず、以前のデータの意味が変わるときだけ上げます。
- 知らない部品や機能があれば、ランタイムは再生前に名前と場所を知らせます。黙って省きません。

## 部品の書き方

```json
{
  "ui_version": 1,
  "elements": [
    {
      "name": "Menu",
      "type": "Button",
      "place": {"anchor": [0, 0, 0, 0], "offset": [32, 32, 232, 96]},
      "settings": {"text": "メニュー"},
      "actions": [{"do": "Open", "target": "Phone"}]
    }
  ]
}
```

| 項目 | 内容 |
| --- | --- |
| `name` | 同じ親の中で重ならない名前。`Phone/Messages` のように親からの道筋で指す |
| `type` | [部品](#部品)の種類 |
| `place` | 位置と大きさ。`anchor` は親の左上を0、右下を1とした左、上、右、下。`offset` はそこからのpx |
| `min_size` | 最小の `[幅, 高さ]` |
| `visible` | 最初に表示するか。初期値は `true` |
| `condition` | 書くと、[条件式](Variables.md)が真の間だけ表示する。`Panel` と `Button` に書ける。ほかの部品は `Panel` に入れて使う。`story_paused` は、プレイヤーが物語を止めている間だけ真になる |
| `settings` | 種類ごとの設定 |
| `actions` | 押したときなどに上から順に行う[機能](#機能) |
| `children` | 中に置く部品。後に書いたものを手前に描く |

画面の基準は1920×1080です。縦横比が違う画面での見せ方は、`Screens.json` の [`display`](#画面の大きさ)で決めます。`Row`、`Column`、`Grid`、`List` の中では、並べ方に従うため `place` の位置は使わず、大きさだけを最小の大きさとして使います。

## フレームとデザイン

UIを、構造と動きを決める**フレーム**と、見た目を決める**デザイン**に分けます。フレームはNOVELICAが用意し、作者は増やせません。デザインは作者が自由に変え、`Style.json` に保存します。フレームの種類を絞ることで、どのランタイムでも同じUIを再現できます。

小さなフレームは4種類、大きなフレームは2種類のデザインを持ちます。名前は `Button1` のように番号を付けます。

| フレーム | デザインの数 | 作品側で決めること | 状態 |
| --- | --- | --- | --- |
| `Button` | 4 | 番号、位置、文字、押したときの動き | 対応済み |
| `Toggle` `Slider` `TextInput` `Gauge` | 各4 | 番号、位置、文字、初期値 | 対応済み |
| `Choice` | 2 | 番号、位置、選択肢の文字と値 | 対応済み |
| `PlaybackButtons` `SeekBar` | 各2 | 番号、位置、文字。シークバーは長さと太さも | 対応済み |
| `BookList` `BookmarkList` `Dialog` | 各2 | 番号、一覧を出す範囲、案内文 | 対応済み |
| `Menu` `Screen` `Settings` `Slides` `StoryButtons` | 各2 | 番号、題名、ボタンや項目。[ゲームの画面](#ゲームの画面)で使う | 対応済み |
| `Gallery` `Encyclopedia` `Page` | 各2 | 番号、項目、文章。[ゲームの画面](#ゲームの画面)で使う | 対応済み |
| `Dropdown` | 4 | 番号、位置、選択肢の文字と値 | 対応済み |
| `FreeMap` | 2（一つの中でボタンの見た目は1種類） | 背景画像、ボタンの座標と文字、選んだときの値 | 対応済み |
| `Form` | 2 | 番号、ページと質問、ボタンの文字 | 対応済み |
| `Panel` `Toast` | 各2 | 番号、中の部品、動きと秒数 | 対応済み |
| `Scene` | 2 | 番号、位置、順位のボタンの文字。部品の種類は `ScenePicker` | 対応済み |

- デザインはフレームごとに独立しています。`Button1` を変えても選択肢は変わりません。例外は決定ボタンなど、フレームの中に付くボタンです。`Button1`〜`Button4` のどれを使うかをデザインで選びます。
- 大きさはデザインが決めます。作品は、部品の中心を置く位置と中身だけを決めます。選択肢の数が変わっても、一つずつの大きさは同じです。一覧は置いた枠の中に出し、入りきらない分をスクロールします。
- 長い文字は幅の中で折り返し、入りきらなければ高さが伸びます。
- 作品ごとに変えるときは、そのフレームのデザインだけを作品の `Style.json` に書きます。

ふだんは選択肢などのまとまったフレームをそのまま使います。ボタンなどの小さなフレームを組み合わせて画面を作ることもできます。

### 部品の設定

| 設定 | 内容 |
| --- | --- |
| `sizing` | `Design` はデザインの大きさで、置いた枠の中央に出す。`Fit Node` は枠いっぱいに広げる、以前の作品の動き |
| `design` | デザインの番号。小さなフレームは1から4、大きなフレームは1か2 |

`Fit Node` では、選択肢とトグルの向きを `vertical`、一覧の列数と絵の高さを `columns` と `picture_height` で作品側が決めます。`Design` ではどれもデザインが決めます。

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
| `Menu` | 項目を書くとボタンが並ぶ。タイトル、再生中のメニュー、終了後の案内に使う | ボタンを一つずつ置く |
| `Settings` | 使う設定を選ぶと、名前と操作部品が一行ずつ並ぶ | 名前と部品を一つずつ置く |
| `Page` | [ページ](#ページ)。題名と、スクロールする長い文章。スタッフ、遊び方、規約に使う | なし |
| `Form` | [フォーム](#form)。複数の質問を一画面に並べる。ページの前後移動、未入力の確認、まとめての決定ができる。プロフィール、アンケート、テストに使う | Wait Inputを一問ずつ続ける |
| `Phone` | スマホの枠、ホーム、メッセージ、通話、写真。[ひな形](#スマホ)として作る | なし |
| `Encyclopedia` | [図鑑](#encyclopedia)。左の目次から選ぶと、右の窓に題名、絵、文章が出る | なし |
| `Gallery` | [ギャラリー](#gallery)。サムネイルか文字のボタンを格子に並べ、押すと移る | なし |
| `FreeMap` | 背景の好きな位置にボタンを置く。[地図や部屋の探索](#freemap)に使う | なし |
| `Toast` | 少しの間だけ出て消える知らせ。「メッセージが届いた」など | Sub Textで作る |

一覧から一つ選ぶ `Dropdown`、複数行の `TextInput`、外部のページを開く `OpenLink` もあります。`Phone` 以外は実装済みです。

#### Panel、List、InputPanel

`Panel` は中に部品を入れ、まとめて開閉する窓です。`children` に中の部品を書きます。

| 設定 | 内容 |
| --- | --- |
| `background` | 窓の背景を描くか |
| `blocks_clicks` | 何もない所のクリックを、後ろの物語に通さない |
| `start_open` | 最初から開いておく |
| `pauses_story` | プレイヤーが開いている間、物語を止める。初期値は `true` |
| `closable` | 窓の外のクリック、右クリック、キャンセルキーでも閉じる |
| `close_after` | プレイヤーが開いてから、中の部品を使わないままこの秒数がたつと閉じる。初期値は0で、閉じない。中を押している間は数えない。`condition` で開いた窓では働かない |
| `motion` `duration` | 出入りの動きと秒数。`None`、`Fade`、`Up`、`Down`、`Left`、`Right`（その方向から出て、同じ方向へ戻る） |

- `condition` を書くと、真になったとき自動で開き、偽になると閉じます。この間は物語を止めず、クリックやキーでも閉じません。
- 後に書いた窓が手前に出ます。外のクリックやキーで閉じるのは、一番手前の窓です。
- `InputPanel` は、[Wait Input](Interaction.md#選択肢で入力を受け取る)で待つ間だけ開く窓です。中の `Button` の `Submit` が答えになります。[複数の入力をまとめる](#inputpanelで複数の入力をまとめる)こともできます。
- `List` は中の部品を `direction` の向きに並べ、はみ出せばスクロールします。`begins_at` を `End` にすると、メッセージのように最後から見せます。見た目を持たないので、デザインの番号はありません。

#### InputPanelで複数の入力をまとめる

決まった並びの `Form` では足りないときに、入力部品を好きな位置に置き、答えを一度に受け取ります。

- `InputPanel` の中の `TextInput`、`Dropdown`、`Toggle`、`Slider`、`ScenePicker` に `answer_name` を書くと、部品ごとの決定ボタンは出ず、`InputPanel` が開いている間は常に使えます。
- 中の `Button` の `Submit` から `value` を省くと、すべての答えをまとめて渡します。変数の名前と値の決まりは[フォーム](#form)と同じで、`変数名_answer_name` に入ります。
- `required` の初期値は `true` です。必須の答えが足りない間は渡しません。`Submit` の `question` も出しません。
- `missing_element` に `InputPanel` の中の部品の道筋を書くと、答えが足りないまま進もうとしたときだけ、その部品を表示します。
- `paged` を `true` にすると、直下の `Panel` をページとして一枚ずつ見せます。`NextPage` と `PreviousPage` でめくります。次へ進むには、そのページの必須の答えが要ります。戻るときは要りません。`Submit` で前のページの答えが足りなければ、そのページに戻ります。
- ページのある `InputPanel` の中では、文字の `{page}`、`{pages}` と、条件式の `page`、`pages` に、今のページと枚数が入ります。`"condition": "page == pages"` で、最後のページだけのボタンになります。

`ScenePicker` は、スライダーで選んだ場面を、`buttons` に書いた順位のボタンに入れる部品です。`Form` の質問の `Scene` と同じ規則で、`sections` で範囲を絞れます。`shown_text` を `All` にすると、場面の最初の文章だけでなく、すべての文章を空白でつないで見せます。このとき、文を画面に残すために出し直しただけのBlockは飛ばします。同じウィンドウ、同じ話者で、直前のBlockまでに出ていた文（書き足した分を含む）と同じ文がそれに当たります。空白と改行の違いは問いません。間に別の文や、文のないBlockが入れば、同じ台詞でも見せます。`lines` は文章に空ける行数で、入りきらない文章は `…` で終わります。初期値は3です。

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
    "entries": [
      {"name": "ねこ", "category": "動物", "picture": "Img/cat.png", "text": "よく寝る。", "condition": "met_cat"}
    ],
    "while_locked": "Unknown"
  }
}
```

- 開いたときは、選べる最初の項目を表示します。
- `title` を書くと、目次の名前と違う題名を出せます。
- 目次の幅、絵の大きさ、間隔、見た目は[デザイン](UI.md#デザインを編集する)で変えられます。
- 今は[ゲームの画面](#ゲームの画面)として使えます。`UI.json` の部品として物語に重ねる使い方は、まだできません。`Gallery` も同じです。

#### Gallery

ボタンの格子です。内容の表示は持たず、押すと項目の `actions` で移ります。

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
    "items": [
      {"picture": "Img/beach.png", "label": "海", "actions": [{"do": "ShowImage", "picture": "Img/beach.png"}], "condition": "seen_beach"}
    ],
    "while_locked": "Disabled"
  }
}
```

- `picture` と `label` のどちらか、または両方を書きます。
- 押したときの動きを `actions` に一つ書きます。`{"do": "ShowImage", "picture": "…"}` は画像を全画面で開き、押すと戻ります。`{"do": "Open", "target": "…"}` は `Page`、`Encyclopedia`、`Gallery` を開きます。`{"do": "OpenLink", "link": "https://…"}` は確認してから外部のページを開きます。ほかの[機能](#機能)と、複数の組み合わせは使えません。
- `actions` を省くと、`picture` を全画面で見せます。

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
- [Wait Input](Interaction.md#選択肢で入力を受け取る)の入力先にすると、選んだ場所の `value` が答えになります。省くと `label` が答えです。選択肢と同じように、続きをGroupとRouteで分けられます。場所に `actions` を書くと、答える代わりにその[機能](#機能)を行います。`always_shown` を `true` にすると、待っていない間も出ます。

### 用意しないもの

台詞の履歴、既読スキップとオート再生の操作、会員登録とログイン、アンケートなどの送信、開発用のメニューは用意しません。送信が必要な作品は `SendMessage` で受け取り、作者が実装します。

## ゲームの画面

タイトルからの画面と、画面どうしの移り方はNOVELICAが決めます。作者は使う画面を選び、中身とデザインを決めます。画面や移り方を増やすことは、ランタイムの互換の対象にしません。

```text
Startup（起動画面）→ Title（タイトル）
                      ├ 始める ───── 物語（Bookが複数なら Books で選ぶ）
                      ├ つづきから ─ Load
                      ├ Gallery
                      ├ Encyclopedia
                      ├ Page（何枚でも）
                      ├ Config
                      └ 終了

物語 → Menu（メニュー。Gallery と Page も加えられる）
        ├ 続ける
        ├ Save
        ├ Load
        ├ Encyclopedia
        ├ Config
        └ タイトルへ

物語の終わり →（選んだ Page）→ Title
```

| 画面 | 使うフレーム | 作者が決める中身 | 省く |
| --- | --- | --- | --- |
| `Startup` | `Slides` | 順に見せる絵と文字、見せる秒数 | できる |
| `Title` | `Menu` | 題名、絵、曲、ボタンの文字と順番 | できない |
| `Books` | `Screen` と `BookList` | 各Bookの題名、説明、絵、選べる条件 | Bookが一つなら出ない |
| `Load` `Save` | `Screen` と `BookmarkList` | 枠の数、案内文 | できる |
| `Gallery` | `Screen` と `Gallery` | 絵と文字、押したときの動き、解放の条件 | できる |
| `Encyclopedia` | `Screen` と `Encyclopedia` | 項目、解放の条件 | できる |
| `Page` | `Screen` と `Page` | 題名、文章、絵、枚数 | 1枚も作らなければ出ない |
| `Config` | `Screen` と `Settings` | 使う項目と順番、言語の一覧 | できる |
| `Menu` | `Menu` | ボタンの文字と順番 | できない |
| `Loading` | `Slides` | 文字、背景 | できる |

物語に重ねる `メニュー` と `隠す` のボタンも、ここで選びます。タイトルの `press_twice` を `true` にすると、一度目の押下でボタンを選び、二度目で決まります。`icons` に絵を並べると、選んだボタンの左にその中の一つをでたらめに出します。`select_sound` は一度目に鳴る音で、二度目にはボタンの音が鳴ります。

どの画面にも背景、曲、デザインの番号を設定できます。題名と下のボタンを持つ `Screen` の番号は `design`、中の一覧の番号は `list_design` です。`Startup` は一枚ごとに番号を選びます。

### 部品を自由に置く

枠に収まらない画面は、`elements` に部品を並べて作ります。書き方は[UI.json](#部品の書き方)と同じです。空か省略なら、これまでの枠で描きます。背景、曲、`press_twice`、`icons`、`select_sound` は、`elements` を書いてもそのまま使います。

```json
{
  "screens": {
    "Title": {
      "background": "Bg/classroom2.png",
      "elements": [
        {"name": "Glow", "type": "Effect", "settings": {"appear": 1.0}, "children": [
          {"name": "Logo", "type": "Text", "place": {"offset": [300, 120, 1620, 300]}, "settings": {"text": "題名", "font_size": 110, "outline": 6, "outline_color": "#d0407a"}}
        ]},
        {"name": "Start", "type": "Button", "place": {"offset": [760, 800, 1160, 890]}, "settings": {"text": "はじめから"}, "actions": [{"do": "NewGame", "music_fade": 1.5, "transition": 0}]}
      ]
    }
  }
}
```

| 項目 | 内容 |
| --- | --- |
| 書ける画面 | `Title`、`Menu`、`Books`、`Load`、`Save`、`Config`、`Loading` と、すべてのページ |
| 使える部品 | `Group`、`Row`、`Column`、`Grid`、`List`、`Effect`、`Text`、`Image`、`Box`、`Button`、`Panel`、`SpeedSlider`、`TextSpeedSlider`、`VolumeSlider`、`SettingToggle`、`LanguageButtons`、`BookList`、`BookmarkList` |
| 使える機能 | 物語に働く `SetVariable`、`Submit`、`NextPage`、`PreviousPage`、`GoTo`、`SendMessage`、`Toast` 以外 |

- `Open` で開けるのは、画面、ページ、同じ画面の中の `Panel` です。ない名前を書くと、読み込むときに知らせます。
- 画面を閉じると、中の `Panel` と選んだボタンは最初の状態に戻ります。
- `Menu`、`Books`、`Load`、`Save`、`Gallery`、`Encyclopedia`、`Config`、ページに `"over": true` を書くと、下の画面や物語を隠さず、その上に重ねます。下に見えている画面は操作できません。

### 省き方

- 使わない画面を書かなければ、その画面へ行くボタンも出ません。
- 画面は残し、`Title` か `Menu` のどちらかのボタンだけを外すこともできます。
- `Save` だけを使い `Load` を省く構成は、保存しても開けないので、読み込むときに知らせます。`Load` だけなら、自動保存から再開できます。
- `Config` で選べる項目は、種類ごとの音量、文字の速さ、再生の速さ、言語、本文の揺れ、全画面、初期設定に戻すボタンです。

### ページ

題名と文章を上から読む画面です。はみ出せばスクロールします。文章の間に絵を置くときは、`text` の後に `parts` を並べます。`parts` の一つには、絵、文章、またはその両方を書き、絵が上になります。

- `name` は、ボタンや `Open Screen` から開くための名前です。画面やボタンと同じ名前は使えません。
- 作ったページは、既定で `Title` にその題名のボタンが並びます。`Title` や `Menu` の `buttons` に `name` を書けば、出す場所と順番を選べます。
- 物語の終わりに見せるページを、`ending_page` で一枚選べます。閉じるとタイトルへ戻ります。このページは、`buttons` に書かないかぎりボタンが並びません。
- 項目を選びながら読むものには、[図鑑](#encyclopedia)を使います。

### 物語から開く

「ここで図鑑を開く」「章の終わりにセーブを出す」といった場面のために、画面を開くFunction [Open Screen](Interaction.md#segmentのfunction)を使います。開けるのは、その作品で使う `Save`、`Gallery`、`Encyclopedia`、`Page` です。閉じると物語の続きへ進みます。Bookを単独で再生しているときや、その画面を使わないゲームでは、何もせず進みます。再開したブックマークの位置から `Open Screen` を通れば、もう一度開きます。`Save` を開く場所は、Segmentの始まりではなく終わりが向いています。

選択肢やフリーマップのように場面ごとに変わるものは、ゲームの画面ではなく作品の `UI.json` に置きます。

### 保存

`Assets/UI/Screens.json` に保存します。ゲームを増やすときは、別のフォルダに別の名前で置けます。

```json
{
  "ui_version": 1,
  "books": [{"book": "SuKawaii", "title": "作品の題名", "picture": "Img/cover.png"}],
  "ending_page": "Staff",
  "pages": [
    {"name": "HowTo", "title": "遊び方", "text": "クリックで進みます。", "parts": [{"picture": "Img/menu.png", "text": "ここからメニューを開けます。"}]},
    {"name": "Staff", "title": "スタッフ", "text": "脚本　…"}
  ],
  "screens": {
    "Title": {
      "design": 1,
      "background": "Bg/title.png",
      "music": "Audio/title.ogg",
      "buttons": ["Start", {"open": "Load", "text": "続きから遊ぶ"}, "Gallery", "HowTo", "Config", "Quit"]
    },
    "Menu": {"buttons": ["Back", "Save", "Load", "Config", "Title"]},
    "Load": {"slots": 12},
    "Save": {"slots": 12},
    "Gallery": {"items": [{"picture": "Img/beach.png", "label": "海", "condition": "seen_beach"}]},
    "Encyclopedia": {"entries": [{"name": "ねこ", "category": "動物", "text": "よく寝る。"}]},
    "Config": {"items": ["Master", "BGM", "Voice", "TextSpeed", "Fullscreen"]}
  },
  "story_buttons": {"corner": "top_left", "distance": [40, 30], "buttons": ["Menu", "Hide"]},
  "dialog": {"design": 1, "yes": "はい", "no": "いいえ"},
  "autosave": true,
  "transition": 0.6
}
```

- `buttons` を省くと、使う画面へのボタンを上の図の順に並べます。書いた画面を使わないゲームでは、そのボタンだけが消えます。`Start` は、Bookが一つなら最初から始め、二つ以上なら `Books` を開きます。
- `Config` の `items` も同じ書き方で、名前は `Master`、`BGM`、`Ambient`、`Voice`、`SE`、`Video`、`TextSpeed`、`Speed`、`Language`、`Quake`、`Fullscreen`、`UIScale`、`Reset` です。`UIScale` は書いたときだけ出ます。一列目を上から埋め、次の列へ進みます。
- `transition` は物語と画面の間の暗転の秒数です。
- 訳は `Assets/UI/Translations/<言語>.json` に置きます。`entries` の `source` が元の文字、`text` が訳です。画面の文字が `source` と同じなら `text` に差し替え、なければ元の文字を出します。`{value}` は表示する直前の値に置き換えます。作り方は[ゲームの画面を翻訳する](Translation.md#ゲームの画面を翻訳する)を参照してください。
- `books` の `scene` は、GodotがBookのシーンを探すためだけの項目です。`Books/<Book名>.tscn` にあれば省けます。ほかのランタイムは `book` の名前で `Assets/Books` を探します。
- 使える項目と、省いたときの値は[UiScreens](../Core/UI/UiScreens.gd)にすべて書いてあります。知らない画面や項目があれば、名前を挙げて止まります。
- 画面はBookの外にあるので、`condition` には[Shared](Variables.md#変数の一覧)の変数を使います。

### 画面の大きさ

`Screens.json` の `display` に、初期値と違うものだけを書きます。

```json
{"display": {"fit": "Responsive", "ui_scale": 110, "widest": [21, 9], "bars": "#224466"}}
```

| 項目 | 初期値 | 内容 |
| --- | --- | --- |
| `fit` | `Contain` | `Contain`、`Cover`、`Stretch`、`Responsive`。違いは[ゲームの画面](Game.md#画面の大きさに合わせる)を参照 |
| `ui_scale` | 100 | 物語に重ねる本文のウィンドウ、UI、`story_buttons` の倍率（%）。50〜200 |
| `narrowest` `widest` | `[4, 3]` `[12, 5]` | `Responsive` で合わせる縦横比の範囲 |
| `bars` `bars_image` | `#000000`、なし | 帯の色と画像 |
| `min_window` | `[640, 360]` | 窓の最小の大きさ |

計算は[ScreenFit](../Core/Layout/ScreenFit.gd)にあります。窓の大きさから、ゲームの単位での広さ、窓の中の位置、倍率を返します。ゲームの広さが1920×1080を下回ることはありません。

- **絵**　`Cover` は1920×1080の枠ごと拡大し、はみ出しを切ります。`Responsive` は高さを基準に拡大し、横幅だけを画面に合わせます。人物は画面の下端に立ったままになります。
- **本文とUI**　枠の大きさを保ち、基準の点からの距離で置きます。`auto` は画面を縦横それぞれ三つに分け、部品の中心がある所の端か中央を選びます。80px以内に並ぶ部品はまとめて一つとして選び、本文のウィンドウの上か近くにある部品はウィンドウと一緒に動きます。端から端まである部品は、画面に合わせて伸びます。
- **倍率**　離れていた部品が重なるか、画面の外に出る場合は、そうならない所まで下げます。作者とプレイヤーの倍率を掛けた値が上限です。

### 独自の画面

Godotでは、用意された画面に収まらない画面を[完全カスタマイズ](Game.md#完全カスタマイズ)で作れます。推奨はせず、画面の機能は `Screens.json` にだけ加えます。`NovelicaScreen` を直下に置けば、同じ名前の画面と入れ替わります。ただし独自の画面は `Screens.json` に入らず、ほかのランタイムでは出ません。`NovelicaGame` を選ぶと、Inspectorに独自の画面の名前が出ます。

## 部品

### 基本

| 種類 | 役割 | 主な設定 | 今の実装 |
| --- | --- | --- | --- |
| `Panel` | 部品をまとめる枠。開閉できる | 開閉の動き、開いている間に物語を止めるか | `NovelicaPanel` |
| `Image` | 画像 | 画像、収め方 | Godotのノード |
| `Text` | 文字。`outline`（px）と `outline_color` で縁取りを付けられる。`答え {score}` のように書くと変数の今の値を表示する。値のない名前は書いたまま残る | 文字、揃え方 | Godotのノード |
| `Button` | 押すと機能を行う。`area` を `true` にすると何も描かず、`place` の範囲全体で押下を受け取る。キーボードでは選べない | 文字、[機能](#機能)、`area` | `NovelicaMenuButton` |
| `Effect` | 中の部品を、出るたびに薄い状態から現す。または明るさをゆっくり往復させる。自分では何も描かない | `appear`（現れる秒数）、`delay`（始めるまでの秒数）、`pulse_from`、`pulse_to`（濃さ。0〜1）、`pulse_seconds`（往復の秒数） | `NovelicaEffect` |
| `Row` `Column` `Grid` | 横、縦、格子に並べる | 間隔、列数 | Godotのノード |
| `List` | 同じ形の項目を並べ、はみ出せばスクロールする | 向き、間隔、最初に見せる端 | `NovelicaList` |

### 入力

[Wait Input](Interaction.md#選択肢で入力を受け取る)で待つ間だけ表示し、答えを変数に入れます。値の決まりは今の部品と同じです。

| 種類 | 答え | 今の実装 |
| --- | --- | --- |
| `Choice` | 選んだ値 | `NovelicaChoice` |
| `Press` | 押した、押し続けた割合、連打の回数 | `NovelicaPressButton` |
| `Slider` | 数値 | `NovelicaSlider` |
| `Toggle` | オン／オフ | `NovelicaToggle` |
| `TextInput` | 文字か数値 | `NovelicaTextInput` |
| `InputPanel` | 中のボタンの `Submit` が渡した値か、[中の入力部品の答え](#inputpanelで複数の入力をまとめる)。スマホの返信などに使う | `NovelicaInputPanel` |
| `ScenePicker` | 選んだ場面の番号。`InputPanel` の中だけで使う | `NovelicaScenePicker` |
| `Dropdown` | 一覧から選んだ値 | `NovelicaDropdown` |
| `FreeMap` | 選んだ場所の値 | `NovelicaFreeMap` |
| `Form` | すべての質問の答え | `NovelicaForm` |

### 再生と設定

| 種類 | 役割 | 今の実装 |
| --- | --- | --- |
| `SeekBar` | 区間の表示と移動、プレビュー。`number_place` を `Center` にすると、ドラッグ中だけ番号を画面の中央に大きく出す。`picture_place` を `Top Left` にすると、画像と章名を左上に固定する。どちらも省くと `Knob` で、つまみと一緒に動く。プレイヤーがボタンかシークバーで移動すると、移動先の番号だけを `number_place` の位置に0.2秒出し、0.1秒で薄れさせる。`knob_zoom` に1より大きい倍率を書くと、つまんでいる間、つまみが0.083秒で増える分の62.5%まで、0.5秒でその倍率まで大きくなる | `UILayer/Root/SeekBar` |
| `PlaybackButtons` | 前、やり直し、一時停止、次。並び順はデザインの `order` で決める | `NovelicaPlaybackButtons` |
| `SpeedSlider` `TextSpeedSlider` | 再生と文字の速さ。`SpeedSlider` の `icons` は7段階それぞれの絵。`hide_after` に秒数を書くと、ボタンだけを見せ、押すとスライダーが出て、使わないまま時間がたつと消える。`knob_icon` を `true` にすると絵がつまみになり、`name_place` を `Knob` にすると、名前がつまみの下に付いて動く | 同名の部品 |
| `ClickMark` | クリック待ちの印。`place_at` を `Text End` にすると、最後の文字の右に `gap` だけ離して出す。`image_last` は、次のクリックで本文の窓が替わるときの絵で、省くと `image` のまま。`pulse_from` と `pulse_to` で、`period` ごとに濃さを往復させる | `NovelicaClickMark` |
| `HideButton` `SkipButton` | 絵だけにする、動画を飛ばす | 同名の部品 |
| `Gauge` | 変数をバーや値で見せる。`reveal` で、出たときに数え上げるか、でたらめな数を見せてから止める。でたらめな数の間、バーは空のままにし、止まってから伸ばす。`reveal_sound` は止まったときに鳴る音 | `NovelicaGauge` |
| `Toast` | 短い知らせを出す場所 | `NovelicaToast` |
| `VolumeSlider` `SettingToggle` `LanguageButtons` | 音量、設定、言語 | 同名の部品 |
| `BookList` `BookmarkList` | 話とブックマークの一覧 | 同名の部品 |
| `Slides` | 起動画面を順に見せる | `NovelicaSlides` |

どの部品にも `press_sound`（押したときの音）を書けます。省くとデザインの `sound` が鳴ります。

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
| `Slider` | `body`（`control` の中に `value` と `slider`、`submit`）、`timer` | `Slider`、`SpeedSlider`、`TextSpeedSlider`、`VolumeSlider` |
| `TextInput` | `body`（`field`、`submit`）、`timer` | `TextInput` |
| `Gauge` | `body`（`name`、`bar`、`value`） | `Gauge` |
| `Choice` | `options`（`option`）、`timer` | `Choice` |
| `PlaybackButtons` | `body`（`previous`、`restart`、`pause`、`next`） | `PlaybackButtons` |
| `SeekBar` | `bar`、プレビューの `preview`（`picture`、`number`、`chapter`）、中央の `center_number` | `SeekBar` |
| `BookList` | `body`（`cards` の中に `card`。`card` は `picture`、`name`、`text`） | `BookList` |
| `BookmarkList` | 上の図 | `BookmarkList` |
| `Dialog` | `window`（`text`、`buttons` の中に `button`） | 確認とお知らせの窓 |
| `Menu` | `page`（`title`、`buttons` の中に `button`） | タイトル、再生中のメニュー |
| `Screen` | `page`（`title`、一覧が入る `content`、`buttons` の中に `button`） | 話の一覧、セーブ、ロード、コンフィグ |
| `Settings` | `rows`（`row` の中に `name` と、`slider` か `toggle`） | コンフィグの中身 |
| `Slides` | `page`（`text`） | 起動画面の一枚、読み込み中 |
| `StoryButtons` | `body`（`menu`、`hide`） | 物語に重ねるボタン |
| `Page` | `body`（`text` と `picture` の並び） | ページの中身 |
| `Gallery` | `cards`（`card` の中に `picture` と `label`） | ギャラリーの中身 |
| `Encyclopedia` | `body`（`index` の中に `category` と `entry`、`page` の中に `title`、`picture`、`text`） | 図鑑の中身 |
| `Dropdown` | `body`（`button`、`submit`）、開いた一覧の `list`（`item`）、`timer` | `Dropdown` |
| `Panel` | `panel`、`timer` | `Panel`、`InputPanel` |
| `Form` | [上の図](#form)と `timer` | `Form` |
| `FreeMap` | `card`（`picture`、`label`）、`timer` | `FreeMap` |
| `Toast` | `toasts`（`toast` の中に `text`） | `Toast` |

`timer` は残り時間です。設定用の部品には `submit` と `timer` が出ません。設定のスライダーは `control` だけを並べます。

枠組みは作品から変えられません。いらない部分は、配置ルールの `hidden` で隠します。別の構造が必要なら、基本の部品で組むか、[対象外](#対象外)の独自UIになります。

### 配置ルール

`Style.json` の `designs` に、デザインの名前、各部の名前、ルールの順に書きます。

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
| `design` | フレームの中に付くボタンが使う `Button` の番号。`Settings` と `Form` の中の部品では、それぞれ `Slider`、`Toggle`、`TextInput`、`Dropdown` の番号。`size` を省くか0にすると、大きさもそのデザインに従う。`arrow`、`arrow_size`、`knob_zoom`、`placeholder_italic` は、いつも借りたデザインのものを使う |
| `marks` | トグルの文字の前に付ける印。`[オフ, オン]` |
| `mark_images` `mark_size` | トグルの文字の前に付ける絵 `[オフ, オン]` と、その幅の上限。0なら絵の大きさのまま |
| `paused_design` | `PlaybackButtons` の `pause` だけ。一時停止の間に使う `Button` の番号 |
| `arrow` `arrow_size` | `Dropdown` の `button` だけ。右端に置く矢印の絵と、その高さ。絵を書かなければ `▼`、高さが0なら文字と同じ大きさ |
| `knob_zoom` | `Slider` の `slider` だけ。つまんでいる間のつまみの倍率。1で変えない。大きいつまみが出ている間、元のつまみは描かない。シークバーは部品の `knob_zoom` で決める |
| `placeholder_italic` | `TextInput` の `field` だけ。`true` で案内文だけを斜体にする |
| `corner` | `SeekBar` の `preview` だけ。`picture_place` が `Top Left` のときの左上の位置。初期値は `[48, 48]` |
| `sound` | 押したときに鳴る音。`Audio/Tap.wav` のように書く。押せる部分だけに書ける。中に付くボタンは、省くと使うデザインの音になる。作品の `Style.json` に空の文字を書くと、標準の音を消す |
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

デザインには、各部の名前と並べて `screen` を書けます。部品全体を画面のどこに置くかを決めます。

```json
{"designs": {"PlaybackButtons1": {"body": {"order": ["next", "pause", "restart", "previous"]}, "screen": {"reference": "bottom_right", "layer": 5}}}}
```

| 項目 | 内容 |
| --- | --- |
| `reference` | 位置を測る基準。`auto`（初期値）、`top_left`、`top`、`top_right`、`left`、`center`、`right`、`bottom_left`、`bottom`、`bottom_right`、`text_window` |
| `layer` | 重なりの順。−100〜100で、大きいほど手前。初期値は0 |

`screen` は、作者が場所を決めるフレームにだけ書けます。`SeekBar`、`Menu`、`Screen` などには書けません。

`sizing` が `Fit Node` の部品には、`Style.json` の `fit_node` に部品の名前ごとに書いたルールを、デザインに重ねます。`size` は使いません。以前の作品のための設定なので、新しく変える必要はありません。

CSSそのものは採用しません。すべてのランタイムで同じ結果にするため、項目を上の表と[見た目](#見た目)に絞り、並べ方の計算もこの仕様で決めます。計算は `Core/` に置き、結果を対応の確認に使います。

## 機能

`actions` に書きます。上から順に行い、画面を離れる機能の後は行いません。どの機能にも `condition` を付けられ、偽ならその機能だけを飛ばします。確認の窓で断ると、残りの機能も行いません。

| 機能 | 内容 | 今の実装 |
| --- | --- | --- |
| `Open` `Close` | `target` の `Panel` か、用意された[ゲームの画面](#ゲームの画面)を開く、閉じる。`Close` の `target` を省くと、ボタンを囲む `Panel` を閉じる | ある |
| `Back` | 一つ前の画面へ戻る | ある |
| `SetVariable` | `expression` の値を `variable` に入れる。`operation` はUpdate Variableと同じ | ある |
| `Submit` | `value` を `InputPanel` の答えにする。省くと、[中の入力部品の答え](#inputpanelで複数の入力をまとめる)をまとめて渡す | ある |
| `NextPage` `PreviousPage` | `InputPanel` のページをめくる | ある |
| `GoTo` | `segment` に書いたIDのSegmentへ移る | ある |
| `ShowImage` | `picture` を全画面で見せ、押すと戻る | ある |
| `PlaySound` | `sound` を一度鳴らす。`volume` は%で、効果音の音量設定も効く | ある |
| `OpenLink` | URLを見せて確認してから `link` を開く。`https://`、`http://`、`mailto:` だけを使える。`{変数}` は値に置き換える | ある |
| `SendMessage` | `message` と `payload` をゲームのプログラムへ知らせる | ある |
| `Toast` | `text` を[知らせ](#toast)として出す。`{変数}` を使える | ある |
| `NewGame` `Continue` `Title` `Quit` | ゲーム全体の移動。`NewGame` には `music_fade`（画面の曲を小さくする秒数。終わってから始める）と `transition`（暗転の秒数。0なら暗転しない。−1か省略でゲームの設定）を書ける | ある |
| `DeleteMode` `ResetSettings` | 削除モード、設定の初期化 | ある |

`question` を書くと、行う前に確認の窓を出し、その間は物語を止めます。ゲーム全体の移動は、Bookを単独で再生しているときは何もしません。`SendMessage` の受け手はランタイムごとの拡張なので、受け手がなくても作品が止まらないように作ります。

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
| スライダー、シークバー | `track`、`fill`、`fill_hover`、`knob`、`knob_hover`、`knob_disabled`。つまみの直径は `size`。`knob_offset` は、つまみを線から下げるpx（負なら上げる） |

- 状態に書いていない項目は `normal` を使います。`on_hover` は `on`、`fill_hover` は `fill`、つまみは `knob` を使います。
- `text_align` は文字の寄せ方で、`start`、`center`、`end` です。`radius` は一つの数か、左上から時計回りの4つの数です。
- ボタン、トグル、文字、入力欄には `outline`（縁取りのpx）と `outline_color` を書けます。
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
| 本体 | `Panel` と画像。`Open` と `Close` で出し入れする |
| ホーム | `Grid` に並べた `Button`。未読の印は `condition` を付けた `Image` |
| メッセージ | `List` に吹き出し。返信は `InputPanel` の中の `Button` と `Submit` |
| 通話 | `Panel` に `Image` と `Text`。応答と拒否は `Submit` |
| 写真 | `Grid` の `Button` から、大きな `Image` の `Panel` を開く |

返信や応答は変数に入るので、続きは[GroupとRoute](Interaction.md#groupとroute)で分けられます。

## 状態の扱い

| 状態 | シーク | ブックマーク |
| --- | --- | --- |
| [UI Controls](UI.md#blockのui-controls)による表示 | 今と同じく復元する | 保存する |
| `condition` による表示 | 今の変数で決め直す | 変数から決まる |
| `Panel` の開閉 | 閉じる | 閉じた状態から始める |
| 決定前の入力、`List` の位置 | 残さない | 残さない |

物語の途中で必ず開いて見せたい `Panel` は、プレイヤーの操作に任せず、UI Controlsで表示します。

## Godotでの編集

- これまでどおり、Sceneツリーと2D画面で配置します。**Save TXT** で `UI.json` を書き出し、**Reload TXT** で読み戻します。
- 両方のファイルに書けることは `UI.json` が優先です。`UI.tscn` はGodot用の控えで、`UI.json` で表せない設定も持ちます。
- 仕様にないノードやスクリプトは、保存後にBookのInspectorの状態欄へ名前を出します。その部分は `UI.tscn` にだけ残り、`UI.json` では `Custom` として位置だけを書きます。
- `UI.json` のない作品は、今の `UI.tscn` をそのまま使います。読み込むだけでは変換せず、次のSave TXTで `UI.json` を作ります。
- デザインは編集用のシーンで変えます。共通のものは `Designs/`、作品専用のものは `Books/<Book名>/Designs/` にあり、シーンを保存すると対応する `Style.json` に書き込みます。[使い方](UI.md#デザインを編集する)
- 編集用のシーンにはデザインの値を残しません。開くたびに `Style.json` から読みます。Godotだけの道具なので、ほかのランタイムには要りません。
- 影、傾きなど `Style.json` で表せない設定と、足したノードは、保存時に名前を知らせます。
- `hidden` や `align` など編集用のシーンに出ないルールは、`Style.json` をテキストで編集します。シーンを保存しても残ります。
- 部品を自由に置くゲームの画面は、`Designs/Layouts/` のシーンで配置します。保存すると、その画面の `elements` だけを書き換えます。[使い方](Game.md#部品を自由に置く)
- クリック待ちの印は、画像と色を部品のInspectorで決めるため、デザインの番号を持ちません。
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
| 一時停止の間だけ出るボタン | `Button` の `condition` に `story_paused` |
| 考える、OK、タッチなどのボタン | `Press`、`InputPanel` |
| 五問の四択テスト。前の問題に戻って直せる | `Form` と `Choice`。値に点数を書く |
| 重み付きの採点と、点数で変わる反応 | Update Variable、[GroupとRoute](Interaction.md#groupとroute) |
| 3秒間数字が入れ替わり、点数で止まる演出 | `Gauge` の `reveal` を `Shuffle`、`reveal_seconds` を3 |
| 名前や年齢の入力、約200の国の一覧、未入力の知らせ | `Form` の `Text` と `Dropdown` |
| 10ページのアンケート。トグル、スライダー、複数行の感想 | `Form` |
| 好きな場面を1位から3位まで選ぶ質問 | `Form` の `Scene` |
| 送る前の確認と、送った後の知らせ。答えずに出るボタン | `Form` の `confirm_text`、`sent_text`、`cancel_text` |
| ボタンを押した音、点数が決まった音 | デザインの `sound`、`press_sound`、`Gauge` の `reveal_sound` |
| 一度目で選び、二度目で決まるタイトル。選んだボタンの顔の絵 | `Title` の `press_twice`、`icons`、`select_sound` |
| 絵の付いた速度のスライダー。使わないと消える | `SpeedSlider` の `icons` と `hide_after` |
| つまむと大きくなるシークバーのつまみ | `SeekBar` の `knob_zoom`、`knob_offset` |
| 部品を自由に置いたタイトルとメニュー。物語の上に重なるメニュー | `Screens.json` の `elements` と `over` |
| 縁取りの付いた文字、ゆっくり現れる部品、明滅する案内 | `outline`、`Effect` |
| 画面の端を押すと出て、使わないと消える速度のスライダー | `Button` の `area`、`Panel` の `close_after`、`SpeedSlider` の `knob_icon` |
| 文の終わりに出るクリック待ちの印。窓が替わる前は別の絵 | `ClickMark` の `place_at`、`image_last` |
| 一時停止の間だけ変わるボタンの見た目、枠の付いたプレビュー | `paused_design`、`SeekBar` の `frame` と `corner` |
| 独自の配置のアンケート | `InputPanel` の `paged` と `ScenePicker` |
| 欄の右端の矢印、斜体の案内文、つまむと大きくなるスライダー | `arrow`、`placeholder_italic`、`knob_zoom` |
| 曲線で変わるBGMの音量 | 音声の[Fade Curve](Audio.md#操作とフェード) |
| 英語の画面 | `Assets/UI/Translations` |
| ホームページ、投稿、フォロー、メール | `OpenLink` |
| 回答の送信 | `SendMessage`。送り先のプログラムは作品が用意する |

A01の台詞の履歴は、[用意しないもの](#用意しないもの)に含まれるため再現できません。

## 実装の順番

1. **今ある部品**（実装済み）：枠組みの名前を決め、`Style.json`（配置ルールと見た目）と作品の `UI.json` に対応する。今はプログラムに書いてあるカードの大きさや間隔も `Style.json` へ出す。標準の見た目と動きは変えない
2. **デザインの編集**（実装済み）：フレームごとにデザインを分け、編集用のシーンを作る
3. **ゲームの画面**（実装済み）：`Screens.json` と、今ある画面の移り方。`Menu` と `Settings` を作り、タイトル、メニュー、コンフィグ、セーブ、ロード、話の一覧を対応させる
4. **画面の追加**（実装済み）：`Page`、`Gallery`、`Encyclopedia`、`ShowImage`、Functionの `Open Screen`
5. **物語の中の部品**（実装済み）：`Panel`、`List`、`InputPanel` と機能の割り当て。`FreeMap`、`Toast`、`Form`、`Dropdown`、複数行の `TextInput`、`OpenLink`
6. **スマホ**：ひな形と見本作品

## 決めていないこと

| 論点 | 案 |
| --- | --- |
| メッセージの追加 | 全部を `UI.json` に並べ、`condition` で現す。台本のTXTから書く方法は、使ってみて必要なら加える |
| 巻き戻したときの既読やメッセージ | 変数は巻き戻らないので、出たまま残る。巻き戻しに合わせて消すかは、スマホを作るときに決める |
| 図鑑とギャラリーの解放 | 変数で決める。物語に出た絵を自動で解放する方法は、使ってみて手間なら加える |
| ギャラリーと図鑑の数 | ゲームに一つずつ。図鑑は分類で分ける。ギャラリーにも分類が必要かは、作るときに決める |
