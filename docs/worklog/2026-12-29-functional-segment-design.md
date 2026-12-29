# Functional Segmentの設計案

- 日付：2026-12-29
- 状態：承認済み（2026-12-29）。[実装の記録](2026-12-29-functional-segment.md)
- 土台：[操作の単位をSegmentにする](2026-12-29-segment-unit.md)

## 1　何をするものか

決まった形のSegmentを一つ作り、**引数を変えて何度でも呼び出す**。UnityのPrefabに値を渡して使う感覚に近い。

A01のアイキャッチで言うと、「曲が止まる → 題の絵と声 → 待つ」を一度だけ作り、8か所から声と絵だけを変えて呼ぶ。その前の「Touchを待つ → 人物が消える」は、前の場面を終える動作なので、呼び出し元のOn Endに置く。

利用者が決めたこと：

- 引数を渡して、定型のSegmentを呼び出せる
- 中のどの要素を引数にするかは、ある程度自由に選べる
- Functionから呼び出す
- Segment番号は、呼び出し元のものを使う

## 2　画面

### 置き場所

```
Book
├── 01_本編
│   ├── Segment1
│   └── …
├── Functional           ← 新しい置き場所。シークバーには数えない
│   └── EyeCatch
│       ├── Block1
│       └── Block2
└── UI
```

中身は普通のSegmentと同じ。Blockを並べ、Timelineで編集し、On Start / On End にも待ちを置ける。

### 定義する側（EyeCatchを選んだとき）

```
Arguments                         [+ Add Argument]
  Voice     Sound     初期値 A01.wav
  Picture   Picture   初期値 A01.png
Preview With   [初期値 ▾]          ← 実際の呼び出しを選ぶと、その値で見られる
```

引数にしたい欄の右に、つなぐボタンを置く。押して引数を選ぶと、欄に `⇐ Picture` と出る。

```
Block2
  Background   ⇐ Picture     [×]
```

### 呼び出す側（Segmentの On Start / On End）

```
On End
  Call Segment   [EyeCatch ▾]
    Voice        [A01_01.wav]
    Picture      [A01_01.png]
```

引数の欄は、選んだFunctional Segmentに合わせて変わる。空欄なら初期値を使う。

## 3　引数の種類

| 種類 | つなげる先 |
| --- | --- |
| Picture | 背景、Imageの画像、話者の画像、ウィンドウの画像 |
| Sound | Audio Controlsの音 |
| Text | 本文、話者名、Textに `{名前}` と書く |
| Number | 式と、本文の `{名前}` |

TextとNumberは、今ある[変数の書き方](../Variables.md)をそのまま使う。引数は呼び出しの間だけ使える変数で、作品の変数は変えない。同じ名前の変数があれば引数が優先される。

最初の版では、動画、キャラクター、秒数や位置の数値は対象にしない。

## 4　再生の決まり

| 場面 | 動き |
| --- | --- |
| 番号とシークバー | 呼び出し元のまま。区間は増えない |
| 「>>」 | 呼び出しの途中でも、次のSegmentへ進む |
| Again、「<<」、ブックマーク | 呼び出し元の先頭が基準 |
| 途中のクリック | 普通のSegmentと同じ。Advance Modeに従う |
| 再生速度 | 効く |
| ログ | 呼び出しが始まった時に、中の全文を残す |
| 入れ子 | Functional Segmentからほかを呼ぶことはできない |

## 5　4つの宿題の答え

コードと突き合わせて決めた。

### (a) 引数のつながりが、並べ替えや改名で切れないか

**切れない形にできる**。「Block2のBackground」のような場所の一覧は持たず、**つながりを欄の持ち主に書く**。オブジェクト、Block、音の操作がそれぞれ `{"image": "引数のID"}` を持つ。並べ替え、改名、複製をしても一緒に動く。引数もIDで指すので、名前を変えられる。

引数を消したときは、つながっていた欄を元の値に戻し、呼び出し側の余った値も消す。どちらもUndoで戻せる。

### (b) シークで飛び越えたとき

今のシークは、手前のSegmentについて次のように計算している。

| | 今のシーク |
| --- | --- |
| BGMとAmbient | 手前の指示を順に計算し、行き先での曲と音量を出す |
| UI Controls | 手前の結果を順に反映する |
| 背景と人物 | 直前のBlockから引き継ぐ |
| Function（変数など） | 実行しない |

この計算はどれも「Segmentの列」を順にたどる。**呼び出しを、その列にはさむ**（On Startなら本体の前、On Endなら後）。番号を数えるときだけ除く。計算の規則は増えないので、通して見たときとシークしたときの曲とUIがそろう。

呼び出しの中のUpdate Variableは、今のFunctionと同じく、飛び越えたときには実行しない。

### (c) 保存と翻訳

- 台本は `Functional/EyeCatch.txt`。書き方は普通の台本と同じ
- `Book.json` に、引数の一覧（ID、名前、種類、初期値）を持つ `functional` を加える
- オブジェクトとBlockのつながりは `Direction/Blocks.json`、音のつながりは `Book.json` の音の操作に入る
- 呼び出しは、呼び出し元のSegmentに入る

```json
{"action": "Call Segment", "call_id": "7c1e…", "segment": "a41f…",
 "arguments": {"voice の ID": "Audio/Voice/A01_01.wav", "picture の ID": "Bg/A01_01.png"}}
```

- Textの引数は、`call_id` と引数のIDを鍵にして、翻訳の一覧に1行ずつ出す。並べ替えても訳は外れない
- 画像と音の言語ごとの差し替えは、今の素材の翻訳がそのまま効く
- 使わない作品のファイルは変わらない。使った作品は、前の版では読めない

### (d) 引数が決まる前のTimeline

初期値で表示する。**Preview With** で実際の呼び出しを選ぶと、その絵と声の長さで見られる。画像と音の初期値が空なら、Timelineに「引数 Voice」と名前だけを出し、長さは0とする。

## 6　一緒に足すFunction：Fade

今の画面の上に、絵や色を重ねて覆う。On StartとOn Endのどちらにも置ける。

```
Fade
  To         Picture / Color / Current Background
  Duration   0.2
```

- 始まりはいつも今の画面。黒から始めたいときは、先に0秒で黒へFadeする
- **Current Background** は、そのSegmentで今出ている背景を重ねる。背景はそのままで、人物だけが消えて見える
- 背景、オブジェクト、台詞を覆う。シークバーなどのUIは覆わない
- 終わっても、次のBlockが始まるまで覆ったまま残る。次のBlockの背景は、覆った絵や色から切り替わる
- Functionなので、飛び越えたときは再生しない
- 暗転とホワイトアウトにも使える。明転では、背景は次のBlockのBgのFade Durationで出せるが、人物はそれぞれにFade Inが要る

### 採らなかった案

- **Keep Screen**（最初のBlockだけ、前の画面を引き継ぐ）：「Blockは自分に置いたものだけを映す」という決まりに例外ができるため、Fadeに替えた
- **Wait ClickのShow**（待つ間だけ部品を出す）：全画面のボタンを持つInputPanelを **Wait Input** で待てば同じになる。A01の「Thinking」「OK」などは既にこの形

## 7　A01のアイキャッチはこうなる

```
呼び出し元のSegment
  On End   Wait Input（Touch、Save Answer: オフ）
           Fade（To: Current Background、0.2秒）
           Call Segment（EyeCatch：Voice、Picture）

EyeCatch（引数：Voice、Picture）
  Block1   背景 ⇐ Picture（1秒で切り替え）／ 声 ⇐ Voice（鳴り終わるまで待つ）／ piro.wav ／ BGMを1秒で止める
  On End   Wait Click
```

- Save Answer（実装時にAsk Againから意味を逆にして改名）がオンだと、戻って見直したときに「Touch」が出ずに進んでしまう
- Functional Segmentの中のWait Inputの回答は、呼び出しごとに分けて記録する。分けないと、1か所の回答がほかの呼び出しでも使われる
- 題の絵の待ち時間は、声が終わるまで待つ設定にすれば、引数にしなくてよい
- 「Touch」のために台詞を出し直している8つのBlockは要らなくなる
- 今のA01より、効果音とBGMの停止が0.2秒遅れ、絵が出るまでの0.8秒の間がなくなる。コピーで見比べて、利用者に確かめる
- 原作と同じく、シークで飛び越えたときアイキャッチは見せない

## 8　進め方

1. Fadeと、呼び出しの再生、シーク、ブックマーク、ログ
2. 保存、台本、翻訳
3. Inspector、プレビュー
4. A01のコピーでアイキャッチ8つを移し、原作と比べる
5. 確認が済んだら `Wait For Click` を廃止する

1〜3は、短い自作の見本で確かめる。

## 9　最初の版に入れないもの

入れ子の呼び出し、Bookをまたぐ共有、動画とキャラクターの引数、条件によって呼ぶかどうかを変える設定。必要になったら、今の形のまま足せる。
