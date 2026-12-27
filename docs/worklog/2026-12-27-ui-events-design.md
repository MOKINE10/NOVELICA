# UIエレメンツとイベントの設計案

- 日付：2026-12-27
- 状態：承認済み（2026-12-27）。[実装の記録](2026-12-27-ui-events.md)
- 土台：[UIの部品を独立させ、表示をIs Shownにまとめる](2026-12-27-ui-elements.md)（実装済み）

「提案」と書いた項目も、実装を始めるときにすべて承認されました。変数を変えるつなぎは、案の書き方ではなく `{"do": "SetVariable", "variable": …}` にしました。

## 1　5つの言葉（確定）

| 名前 | 内容 |
| --- | --- |
| UIエレメンツ | UIとしての機能だけを保証する |
| UIエレメンツ機能付き | UIエレメンツに、NOVELICAの標準機能が付いたもの。何が起きるかは仕様で決め、実装はランタイムごとに行う |
| NOVELICA Screen | UIエレメンツを自由に配置した、アプリの画面 |
| NOVELICA Screen テンプレート | 中身は普通のScreen。よく使う画面を配置済みで提供する |
| NOVELICA UI | UIエレメンツを自由に配置した、物語に重ねるUI。Bookが持つ |

## 2　エレメンツが持つもの（確定）

| | 内容 |
| --- | --- |
| 状態 | 表示中か、操作できるか、値 |
| イベント | 何かが起きたと知らせる。いくつでもつなげる |
| 基本機能 | 外から頼めること |

エレメンツは、誰が使うかを知らない。Wait Inputも、エレメンツを使う側の一つ。

### 一覧（提案）

| エレメンツ | イベント | 基本機能 |
| --- | --- | --- |
| すべて | 表示が変わった時 | 表示を決める、切り替える |
| 操作できるもの | ホバーした時、外れた時 | 操作できるかを決める |
| Button | 押した時、離した時 | |
| 入力（Choice、Press、Slider、Toggle、TextInput、Dropdown、FreeMap） | 値が変わった時、決めた時 | 値を決める、初期化する |
| Slider | 値がn以上・以下になった時 | 値を足す |
| Toggle | オンにした時、オフにした時 | 反転する |
| Text、Image | | 文字を変える、画像を変える |
| InputPanel、Form | 決めた時、ページが変わった時 | 決定する、次と前のページ、初期化する |
| BookmarkList | | 削除モードを切り替える |
| Toast | | 知らせを出す |

## 3　つなぎ（確定。書き方は提案）

NOVELICAが保証し、JSONに残すのは次の範囲。

> エレメンツのイベントから、エレメンツの基本機能か、変数の操作を呼ぶつなぎ

自作スクリプトへのつなぎは自由だが、ほかのランタイムへの持ち出しは保証しない。

Inspectorの **Events** に、UnityのUnityEventと同じ形で並べる。

```text
Pressed
  [Slider A ▾]   [Set Value ▾]   0
  [Variables ▾]  [score を足す ▾] 1
  [MyScript ▾]   [shake ▾]            Only in Godot
  [+]
```

```json
"events": {"pressed": [
  {"target": "SliderA", "do": "SetValue", "value": "0"},
  {"variable": "score", "operation": "Add", "expression": "1"}]}
```

- 上から順に呼ぶ。
- 値には式を書ける。`value` はイベントの値、ほかの名前は変数。
- つなげる相手は、同じScreenか、同じNOVELICA UIの中。
- つなぎで値が変わった時も「値が変わった時」を出す。同じ値なら出さない。

## 4　Conditionの置き換え（提案）

`Condition` はエレメンツから外す。代わりに、置き場所であるScreenとNOVELICA UIもイベントを持つ。

| 持ち主 | イベント |
| --- | --- |
| NOVELICA UI | 始まった時、一時停止が変わった時、変数が変わった時 |
| NOVELICA Screen | 開いた時、閉じた時、変数が変わった時 |

A01で使っている4か所は、次のように書ける。

| 今のCondition | イベント → 表示を決める値 |
| --- | --- |
| Paused：`story_paused` | NOVELICA UIの一時停止が変わった時 → `value` |
| Next：`page > 1 and page < pages` | Surveyのページが変わった時 → `page > 1 and page < pages` |
| Previous：`page > 1` | 同上 → `page > 1` |
| Finish：`page == pages` | 同上 → `page == pages` |

地図の場所、ギャラリー、図鑑、Bookの一覧の条件は、並べるデータの一部なので残す。

## 5　シークとロード（提案）

1. 表示を、始めの状態とBlockのUI Controlsから決め直す。
2. NOVELICA UIのイベントを、今の変数と一時停止の値で一度ずつ出す。

これで、読者が開いた窓は閉じ、変数に合わせた表示は正しく戻る。入力の途中の値はシークでは消さず、ブックマークにも残さない。残したい値は変数に入れる。

## 6　機能付きエレメンツ（提案）

今の `Button` の機能は、次のように分かれる。

| 今の機能 | 新しい形 |
| --- | --- |
| New Game、Continue、Open（画面）、Back、Title、Quit | 機能付き：Start、Continue、Open Screen、Back、Title、Quitの各ボタン |
| Go To Segment、Open Link、Reset Settings | 機能付きのボタン |
| Show Image | 機能付きのボタン（絵を全画面で開く） |
| Open、Close（窓） | 基本機能の「表示を決める」 |
| Submit、Next Page、Previous Page | 窓の基本機能 |
| Delete Mode、Show Toast | BookmarkList、Toastの基本機能 |
| Set Variable | 変数の操作 |
| Play Sound | エレメンツの設定（Press Sound） |
| Send Message | なくす。自作スクリプトへ直接つなぐ |

- 機能付きのボタンもイベントを持つ。つなぎを先に行い、最後に自分の機能を行う。
- 「本当に戻りますか？」の確認は、機能付きのボタンの設定に残す。
- 今ある `SeekBar`、`PlaybackButtons`、`SkipButton`、`ClickMark`、`HideButton`、速度と音量などのスライダー、`SettingToggle`、`LanguageButtons`、`BookList`、`BookmarkList`、`ScenePicker`、`Gallery`、`Encyclopedia`、`Slides` は、もともと機能付きに当たる。
- `Pauses Story` は、窓が物語を止める働きなので素の `Panel` から外し、機能付きの `Story Panel` にする。

## 7　確かめたこと

A01のUIと画面のJSONを調べた。ボタンの機能の並びは12通りで、どれもこの形で書ける。

- 一番多いのは「変数を2つ変えて回答する」と「回答する」で、16個ずつ。
- 確認の窓を使うのは「タイトルへ」の1か所。機能ごとの条件は使っていない。
- 窓21個のうち20個は `Pauses Story` をオフにしている。素の窓が物語を止めない形の方が、A01にも合う。

## 8　進め方

1. エレメンツのイベントと基本機能、つなぎ、JSON、Inspectorの **Events**
2. 機能付きエレメンツを分け、テンプレートとサンプルを組み直す
3. `Condition` と `Pauses Story` を外す

前の版の `UI.json` と `Screens.json` は、読み込む時に新しい形へ置き換える。A01は、コピーで表示と動きが変わらないことを確かめてから取り込む。
