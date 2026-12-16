# NOVELICA Book テキストデータ仕様書

**版：Draft 0.4**  
**作成日：2026年12月9日**  
**更新日：2026年12月11日**  
**位置づけ：設計仕様。既存実装に対する拡張要件を含む。**

本仕様では、objをBlock内のユニークラベルで識別し、1Layerにつき1objとする。
プリセットはキャラクター専用とし、各キャラクターデータ内に保存する。
メインテキストobjはウィンドウ名に対応するデフォルト値を使用し、TXTに追加のプリセット参照タグを要求しない。
Layerは0以上とし、最初のメインテキストの標準値20をウィンドウ名別デフォルトに含める。Segment／BlockのIDはランダム文字列とする。
Book全体の設計は未実装部分を含む。Draft 0.4時点では、[単一Segmentの自動再生](Segment.md)と、その入口でのLayer・ラベル重複検証を実装した。現行実装ではTXT／JSON保存・読込・シーン保存時の同期にも対応する。詳細と未対応の拡張項目は[TXT保存・同期](BookTextSync.md)を参照。

## 1. 目的

NOVELICAのBookを構成するシナリオ・演出・表示設定を、可読なテキストデータとして管理する仕組みを定義する。

最大の要件は以下とする。

**必要なアセットとテキストデータ一式が揃っていれば、NOVELICA上でBookを完全に再現できること。**

NOVELICA固有のデータが、GodotのシーンファイルやResourceファイルだけに存在してはならない。

ただし、ゲームエンジン本体、NOVELICAのランタイム、一般objが参照する表示用シーンなどの実行基盤は、アセット・実行環境側に含まれるものとする。

### 1.1 設計原則

1. シナリオライターが直接編集できるプレーンテキスト形式を使用する。
2. シナリオライターが読む必要のある演出情報はTXTに記述する。
3. シナリオライターが読む必要のない内部設定・詳細表示設定は別ファイルに保存する。
4. すべてのNOVELICA固有設定が、いずれかのテキストファイルに保存される。
5. TXTとNOVELICA GUIは双方向に編集できる。
6. データ構造の解析は決定的なパーサーで行い、AIによる自然言語解釈に依存しない。
7. キャラクターのプリセットとウィンドウ名別のデフォルト値を利用し、人間が理解しやすい記述量に抑える。
8. データが欠落・重複・不整合を起こした場合、無断で別の値に置き換えない。

## 2. Bookの階層構造

Bookは次の階層で構成する。

| 単位 | 役割 |
|---|---|
| Book | ゲーム全体のコンテンツ |
| Section | 複数のSegmentをまとめる単位。シーク範囲などに使用 |
| Segment | 2〜4ターン・5〜10秒程度の会話を目安とする短い区切り。多数を連ねて物語を作る |
| Block | Segment内の演出・表示処理の単位。1秒以下の場合もあり、会話ターンと1対1とは限らない |
| obj | Block内で表示・再生される個々の要素 |

階層は以下のとおり。

```text
Book
 ├─ Section
 │   ├─ Segment
 │   │   ├─ Block
 │   │   │   ├─ Bg
 │   │   │   ├─ Main Text obj
 │   │   │   └─ Other obj
 │   │   └─ Block
 │   └─ Segment
 └─ Section
```

秒数・ターン数は目安であり固定の制限ではない。編集の基本はSectionからSegment→Blockを展開できるツリー構造とし、Blockまで頻繁に直接アクセスして編集する。Segmentごとの外部シーン分割を前提にしない。

### 2.1 ID

SegmentとBlockは、意味を持たないランダム文字列の安定したIDを持つ。
連番・場面名・並び順をIDに含めず、本文の内容から計算するハッシュ値にも依存しない。以下の16桁の16進文字列は表示例である。

```text
[Segment a7c49e12b06d8f35]
[Block f83a0d9c4271b6e2]
```

- IDは表示名ではなく、データの識別子である。
- 演出ファイルはBlock IDを利用して対象を特定する。
- Segment直下のBlockノード名は並び順に`Block1`、`Block2`…とし、追加・削除・並べ替えで振り直す。表示名の連番と、変化しないランダムIDは別の情報とする。
- 新規Segment／Blockの追加時にIDを自動生成する。生成時に既存IDと衝突した場合は再生成する。
- IDのない新規要素を取り込む場合も、IDを自動補完して保存する。
- 一度確定したIDは、並べ替えや内容変更によって変更しない。所属先の変更でも維持する。
- 削除しても他の要素のIDを振り直さない。GUIの複製操作では複製されたSegment／Blockに新しいIDを発行し、演出データの参照も対応させる。
- GUIでの追加・削除・並べ替えは、利用者がIDを意識せず操作できるようにする。再生順はIDの文字列順で決めず、構成データ上の並び順に従う。
- IDの重複はインポートエラーとし、該当ファイルと行番号を表示する。
- 既存IDの重複を自動的に別IDへ書き換えてはならない。

Book・SectionのIDと所属関係についても、テキストデータで管理する。

### 2.2 objのユニークラベル

objには独立した安定IDを追加しない。`W`・`O`を合わせて、Block内でユニークなラベルを必須とする。

- `[W Main]` の `Main`、`[O Su]` の `Su` がobjの識別ラベルになる。
- 同じBlock内でラベルが重複した場合はインポートエラーとし、ファイルと行番号を表示する。
- 別Blockでは同じラベルを再利用できる。
- 演出ファイルは「Block ID＋objラベル」で対象を特定する。
- objの並べ替えによってラベルを変更しない。重複ラベルを自動改名しない。
- GUIでラベルを変更する場合、関連する演出データ・Inspector表示順の参照も同じ編集で更新する。
- 外部編集で改名前後の対応が不明な場合は、既存設定を推測して別objへ再割当てしない。
- キャラクター自身のCharacter IDと、Blockに配置されたキャラobjのラベルは別のものとする。


## 3. テキストデータ全体の構成

コンテンツデータは次の4種類に分ける。これにBook設定データを加える。

| データ | 内容 |
|---|---|
| シナリオTXT | Segment、Block、本文、基本演出 |
| Block演出データ | TXTに記述しないBlock固有設定・Inspector表示順・TXT由来の同期データ |
| Character Settings | キャラクター、素材・条件、デフォルト値、キャラ専用のSize／Posプリセット |
| Window Settings | ウィンドウ名ごとのメインテキストobjの静的なデフォルト値 |

Book設定データには、Book・Sectionの構成、ファイル参照、データ形式のバージョンなどを保存する。
独立したPosition Settingsデータベースは設けない。立ち位置プリセットも各キャラクターデータ内に保存する。

### 3.1 ファイル構成例

以下は概念上の構成例であり、正式なファイル名や拡張子は未確定である。

```text
Book/
├── Book.json
├── Scenario/
│   ├── Section01.txt
│   └── Section02.txt
├── Direction/
│   └── Blocks.json
├── Database/
│   ├── Characters.json
│   └── Windows.json
└── Assets/
```

現行実装ではSection単位で全Segment・Blockを1つのTXTへ連結し、`Scenario/<Sectionノード名>.txt`として保存する。人間が読める名前で外部編集でき、同じ形式を読み戻せる。旧ID名のTXTも読み込み、次回保存で名前付きファイルへ移行する。
Character Settingsの既存データにSize／Posを追加してよく、キャラの基本情報とプリセットを別データベースにする必要はない。
これらのデータから必要な設定を漏れなく復元できることを要件とする。

## 4. シナリオTXTの基本構文

### 4.1 構造タグ

シナリオの構造的な境界は、以下の2種類だけとする。

- `[Segment ID]`
- `[Block ID]`

具体的な書式は次のようにする。

```text
[Segment a7c49e12b06d8f35]
[Block f83a0d9c4271b6e2]
```

`[W]`や`[O]`はBlock内の内容記述であり、Segment・Blockの階層を追加するものではない。

### 4.2 区切り線

保存時は先頭を含む各Segmentと各Blockの直前に、アスタリスク40個の区切り線を1行ずつ出力する。

```text
****************************************
```

読み込み時は区切り線を省略できる。`[W ...]` と `[/W]` の間にある区切り線は本文として保持する。

区切り線の数や長さはデータの意味に影響しない。

### 4.3 改行と空白

**区切り線以外の場所に、装飾目的の空行を挿入しない。**

各obj、背景、スピーカー指定などは、それぞれ1行に記述する。

ただし、シナリオ本文の内部改行は保持する。本文内部の改行はコンテンツの一部である。

演出パラメータは対象要素と同じ行にインラインで記述する。

```text
[O Su] [Size]L [Pos]left [Ex]smile [FI]0.5
```

### 4.4 プロパティ記法

基本構文は次のとおり。

```text
[タグ名]値
```

複数プロパティは空白で連結する。

```text
[X]-200 [Y]-100 [S]0.75 [R]0
```

同一プロパティの表現は機械的に解釈可能でなければならない。

## 5. Block内の記述順序

Block内の標準的な記述順は、次のとおりとする。

1. `[Block ID]`
2. `[スピーカー名]`
3. `[W ...]`群と本文
4. `[Bg]`
5. `[O ...]`群

例：

```text
[Block f83a0d9c4271b6e2]
[エーコ]
[W Main]
こんにちは。
[/W]
[Bg]genkan
[O Su] [Type]Ch [CID]su [Size]L [Pos]right [L]2
```

メインテキストが複数存在する場合は、必要なだけ`W`を記述する。

すべての`W`の記述が終わった後に、`Bg`と`O`を続ける。

## 6. メインテキストobj

### 6.1 記述形式

メインテキストobjは保存時に`W`タグを使用する。読み込み時には、話者行と本文、または地の文だけをBlockに書く[簡易記法](BookTextSync.md#読み込み時に本文だけを追記する)も使える。保存時に通常のメインテキストobjと同じ形式に展開する。

```text
[エーコ]
[W Main]
こんにちは。
今日はいい天気ですね。
[/W]
```

`Main`はウィンドウ名であり、そのBlock内のメインテキストobjのユニークラベルでもある。
Window Settingsの`Main`に登録されたデフォルト値を自動的に使用する。
`[Preset]Main`のような追加の参照タグは使用しない。

### 6.2 Window Settings：ウィンドウ名別のデフォルト値

Window Settingsは、メインテキストobj（本文＋テキストウィンドウ＋Speaker表示）のデフォルト値を、ウィンドウ名ごとに保存する。
これはプリセット選択機能ではなく、TXTに設定を書かなかった場合の標準値を定めるものである。
目的はシナリオライターが読むTXTを簡潔にすることにある。

登録対象には以下の静的設定を含める。

- ウィンドウの位置・サイズ
- ウィンドウ画像・色・矩形表示
- Speakerの画像・テキスト表示・位置合わせ・左右オフセット
- 本文のデフォルト位置・拡大率・回転・反転
- 本文の配置・フォント・文字サイズ・文字色
- メインテキストobj全体のLayer（最初のメインテキスト用の標準値は20）

本文の内容と話者名は各BlockのTXTで指定する。
Fade・Slide・Quake・Window Fadeの動的演出はデフォルト設定に登録しない。
Layerはウィンドウ名別のデフォルト値に含め、各Blockで変更する場合だけ`[W ...]`行の`[L]`で上書きする。
Start Offsetはデフォルト設定には含めず、各Blockのobj側で扱う。
Layerの管理主体は引き続きBlockであり、Window Settingsはその初期値を提供する。

Window Settings内ではウィンドウ名をユニークにする。
未登録のウィンドウ名を参照した場合はエラーとし、無断で`Main`等の別設定へ置換しない。

### 6.3 TXTでの差分記述

**TXTに別段の指定がなければ、ウィンドウ名に対応するデフォルト値を使用する。**

表示設定を個別に変更した場合だけ、TXTで扱う項目は差分タグを出力する。
TXTに出さない表示設定の差分は、Block別演出ファイルへ保存する。
GUIで同名ウィンドウのデフォルト値へ戻した場合は、その差分を取り除く。
Window Settingsを変更した場合、個別指定のない項目には新しいデフォルト値を適用する。

動的演出はこの静的な差分とは別に、必要なBlockだけで明示する。
指定がなければ演出なしとし、前のBlockの演出を暗黙に引き継がない。

```text
[W Main]
こんにちは。
[/W] [FI]0.4
```

この例は`Main`の標準表示設定を使い、本文に0.4秒のFade Inを追加する。
`Main`のLayerが標準の20なら、`[L]`を書かなくても20になる。
例えば、そのBlockだけLayerを25に変更する場合は`[W Main] [L]25`と記述する。
`[FI]0.4`を削除すると本文Fadeなしになる。

### 6.4 ウィンドウと本文の演出

既存のBlock仕様に従い、次の2系統を区別する。

**ウィンドウ側**：ウィンドウ・Speaker・本文を含む合成結果全体へのFade。

**本文側**のFadeは本文とSpeakerの文字・画像に同時に適用する。Transform、Slide、Quakeは本文だけに適用する。

ウィンドウFadeと本文Fadeは独立し、本文とSpeakerの不透明度には両方の係数を掛ける。
Start OffsetとLayerはメインテキストobj全体に適用する。

暫定的に、開始行へウィンドウ側・obj全体の設定、終了行へ本文側の演出設定を記述する。

```text
[W Main] [T]0.5 [WI]0.3
こんにちは。
[/W] [FI]0.4 [FT]Linear
```

開始行・終了行の振り分けと個々のタグ名の細部は、最終パーサー仕様で確定する。

### 6.5 複数メインテキスト

1つのBlockに複数のメインテキストobjを配置できる。
それぞれ異なるウィンドウ名を使い、同名のデフォルト値を参照する。
同じBlock内のW/O全体でobjラベルとLayerの重複を認めない。

```text
[エーコ]
[W Main]
こんにちは。
[/W]
[W Aside] [T]0.5
（本当にそうだろうか……）
[/W]
```

`Main`と`Aside`には、それぞれの標準ウィンドウ位置・本文表示設定等をあらかじめ登録する。
この例ではLayerのデフォルト値をMain=20、Aside=21とする。21は例示であり、2つ目以降を自動的に連番へ割り当てる規則ではない。
同じBlock内に`[W Main]`を2回記述することはできない。
複数配置する場合は、別のウィンドウ名を用意する。異なる名前に同じ表示設定を登録してもよいが、同時配置するobjのLayerは重複しない値にする。

スピーカー指定と複数Wとの厳密な対応ルールは別途定義する。
付属モックではBlock共通の話者と、Wごとの上書き記法を試案として示す。

## 7. その他のobj

メインテキスト以外のobjは、すべて`O`タグで統一する。

```text
[O ラベル]
```

一般obj、画像obj、サブテキストobj、キャラobjの構造上の扱いは並列とする。

種類は`Type`により区別する。

```text
[O Su] [Type]Ch
[O Illustration] [Type]Img
[O Caption] [Type]Text
```

`Ch`、`Img`、`Text`などのType略号は暫定名称とする。

キャラobjではCharacter Settingsを、その他のobjでは種類ごとの表示情報を参照する。

メインテキスト以外のobjについては、基本的な配置・演出パラメータをライター用TXTで扱えるようにする。

Size／Posプリセットを参照できるのは現段階ではキャラobjだけとする。キャラのプリセット参照は、数値展開せずラベルとして保存できる。

## 8. Character Settings

### 8.1 基本方針

Character Settingsを、Book再現に必要なテキストデータとして保存する。

現在のCharacter Settingsが持つ以下の情報を保存対象とする。

- Character ID
- Character Name
- Base素材一覧
- Expression素材一覧
- Accessory素材一覧
- 素材ラベル
- 素材への参照
- 素材選択条件
- キャラクター固有のデフォルトTransform
- デフォルト素材の組み合わせ
- キャラ専用のサイズ・立ち位置プリセット

既存の素材選択ロジックは維持する。

同一ラベルの複数候補と条件判定についても、テキストから再構築できなければならない。

### 8.2 サイズプリセット `[Size]`

プリセットは、現段階ではキャラクターにだけ存在する概念とする。
キャラの大きさや立ち位置を簡単に呼び出すことが目的であり、動的演出を登録しない。
キャラクターごとに複数のサイズプリセットを持ち、同じCharacter Settings内に保存する。

例：

```yaml
character_id: su
sizes:
  default:
    obj_scale: 0.75
    obj_pos_y: -100
  L:
    obj_scale: 1.0
    obj_pos_y: -180
  S:
    obj_scale: 0.5
    obj_pos_y: -40
```

数値は説明用の例である。

サイズプリセットは少なくとも次の2つをセットで保持する。

- Scale：表示拡大率
- Y：表示高さ

これにより、拡大率を変更した際の表示高さを個別に調整できる。

TXTでは次のように指定する。

```text
[O Su] [Type]Ch [CID]su [Size]L
```

`[Size]`を省略した場合は、キャラクターの基本デフォルトのScale・Yを使用する。
付属モックの`default`サイズは基本デフォルトと同じ値にしている。
サイズラベルはキャラ内で解決する。同じ`L`でも、キャラが異なれば別の大きさ・高さを登録できる。

### 8.3 既存Character Settingsとの統合

既存のキャラクター基本情報・素材リスト・条件・デフォルト組み合わせを維持したまま、
各キャラに`sizes`と`positions`を追加する方向とする。
データはキャラ単位でまとまり、独立したグローバルPositionデータベースを必要としない。

## 9. キャラクター内の立ち位置プリセット

### 9.1 立ち位置・姿勢 `[Pos]`

`[Pos]`は、そのobjのCharacter IDに対応するキャラクターデータ内の立ち位置プリセットを参照する。
`[TF]`は採用しない。

```text
[O Su] [Type]Ch [CID]su [Size]L [Pos]left
```

この例の`left`は`su`の`positions`に登録されたラベルであり、全キャラ共通データを参照するものではない。

### 9.2 保存内容

各キャラの`positions`には、X・Y・Scale・Rotationなど、指定したい静的Transform項目だけを登録する。

```yaml
characters:
  su:
    positions:
      center:
        obj_pos_x: 0
      left:
        obj_pos_x: -300
      right:
        obj_pos_x: 300
      nokezori:
        obj_rotation: -15
        obj_pos_y: -120
```

数値は例示である。Fade・Slide・Quake、Layer、Start Offsetは含めない。
プリセットの参照関係を保存し、TXTの`[Pos]left`を自動的に`[X]-300`へ展開しない。

### 9.3 基本デフォルト・Size・Pos・個別指定の合成

キャラの最終Transformは次の順序で決定する。

1. Character Settingsの基本デフォルト
2. そのキャラの`[Size]`によるScale・Y
3. そのキャラの`[Pos]`による立ち位置・姿勢
4. `[X]`・`[Y]`・`[S]`・`[R]`等の個別指定

後の指定は、記述された項目だけを上書きする。

```text
[O Su] [Type]Ch [CID]su [Size]L [Pos]left [X]-250
```

この例はLのScale・Yを使い、leftの設定を重ねた後、Xだけ-250にする。
leftにYやScaleがなければ、Lで指定した値を保持する。
`[Pos]`を省略した場合、この段階の上書きは行わない。キャラのXの基本デフォルトは中央（0）とする。
未登録のSize／Posラベルはエラーとし、別のラベルへ自動置換しない。

### 9.4 適用対象

Size／Posプリセットの適用対象はキャラobjに限定する。
一般obj・画像obj・サブテキストobj・メインテキストobjには適用しない。
メインテキストobjは6章のウィンドウ名別デフォルト値を使用する。
X/Yは現行の`Obj Pos X/Y`と同じ相対位置パラメータとし、pixel座標へ変更しない。

## 10. 基本演出パラメータ

TXTの演出タグは、既存のNOVELICAのInspectorプロパティに対応させる。
Fade・Slide・Quake・Window Fadeは各Blockで明示する。これらをキャラのプリセットやウィンドウ名別デフォルト値へ登録しない。

Inspectorの正式名称・保存プロパティ名は変更せず、TXTでは短縮記法を使用する。

以下は現時点のタグ候補である。

### 10.1 共通・Transform

| タグ | 意味 |
|---|---|
| `T` | Start Offset |
| `L` | Layer |
| `X` | Obj Pos X |
| `Y` | Obj Pos Y |
| `S` | Obj Scale |
| `R` | Obj Rotation |
| `FH` | Flip H |
| `FV` | Flip V |
| `Size` | キャラ内のサイズプリセット（キャラobj限定） |
| `Pos` | キャラ内の立ち位置プリセット（キャラobj限定） |

### 10.2 Fade

| タグ | 意味 |
|---|---|
| `FI` | Fade In・Duration |
| `FO` | Fade Out・Duration |
| `FT` | Fade Type |

例：

```text
[FI]0.5 [FT]Linear
```

Fadeの有効・無効も含めて、既存のFade設定へ変換する。

### 10.3 Slide

| タグ | 意味 |
|---|---|
| `SL` | Slide Duration |
| `SX` | Slide From X |
| `SY` | Slide From Y |
| `SS` | Slide From Scale |
| `SR` | Slide From Rotation |

例：

```text
[SL]0.6 [SX]600 [SY]-100
```

Slideは開始状態から、objの通常Transformで指定された最終状態への補間として扱う。

その他のSlide補間パラメータについては、実装側の全項目を確認してタグを追加する。

### 10.4 Quake

| タグ | 意味 |
|---|---|
| `QX` | Q Duration X |
| `QY` | Q Duration Y |
| `QGX` | Q Gain X |
| `QGY` | Q Gain Y |
| `QFX` | Q Frequency X |
| `QFY` | Q Frequency Y |
| `QD` | Q Decay Enabled |
| `QJ` | Q Jitter |
| `QJA` | Q Jitter Amount |

例：

```text
[QX]0.6 [QY]0.4 [QGX]10 [QGY]5 [QFX]2 [QFY]3 [QD]false
```

Quakeの減衰・振動・停止時刻の挙動は既存のNodeObj／Block仕様を維持する。

`Q Decay Enabled`が無効な場合は、既存実装どおり、周波数によるゼロ交差時刻で揺れを終了する。

SlideとQuakeの同時適用も可能とする。

### 10.5 背景

| タグ | 意味 |
|---|---|
| `Bg` | Bg Image |
| `BM` | Bg Mask |
| `BMC` | Bg Mask Channel |
| `BD` | Bg Fade Duration |
| `BS` | Bg Softness |

Bgの遷移元は直前のBlockのBgから自動取得し、TXT・演出データに手動の遷移元設定は保存しない。同一画像なら再フェードと遷移待ちを省く。Segment先頭は透明から開始する。

例：

```text
[Bg]genkan [BM]wipe_mask [BMC]Luminance [BD]0.8 [BS]0.1
```

背景はobj一覧と独立して管理し、常にobjより下へ配置する。

### 10.6 obj固有パラメータ

| タグ | 意味 |
|---|---|
| `Type` | objの種類 |
| `CID` | Character ID |
| `Base` | Base Name |
| `Ex` | Expression Name |
| `Ac` | Accessory Name |
| `Img` | Image |
| `Text` | サブテキスト本文 |
| `Font` | Font |
| `FS` | Font Size |
| `FC` | Font Color |
| `Scene` | 一般objの表示用Scene |
| `CW` / `CH` | 一般objのCapture Size |

ここで定義するタグは、既存実装の表示内容と演出の両方を保存できなければならない。

**実装する際はBlockEntry・NodeObjの全保存プロパティと照合し、タグまたは演出ファイルの保存先が存在しない項目を残さないこと。**

## 11. TXTに記述しない設定

以下の項目は、シナリオライターが直接確認・編集する必要が低いため、原則としてTXTには出力しない。

| 対象 | 設定 |
|---|---|
| obj | Editor Visible |
| Main Text | Horizontal Alignment |
| Text Window | Rect Visible |
| Text Window | Image |
| Text Window | Color |
| Speaker | Align to Text Start |
| Speaker | Offset X |
| Speaker | Text Visible |
| Speaker | Image |

これらはデータを破棄するのではなく、Window SettingsまたはBlock別演出ファイルに保存する。

Window Settingsのデフォルトと異なるBlock固有の値も保存対象とする。

### 11.1 Block別演出データ

Block IDをキーとして、対象Blockの設定を保存する。

各objの設定は、そのBlock内のユニークラベルをキーとして保持する。obj専用のIDは追加しない。

保存イメージ：

```yaml
block_id: f83a0d9c4271b6e2
objects:
  Main:
    editor_visible: true
    horizontal_alignment: Left
    window:
      rect_visible: true
      image: null
      color: "#88000000"
    speaker:
      align_to_text_start: true
      offset_x: 0
      text_visible: true
      image: null
  Su:
    editor_visible: true
```

これはデータ構造の例であり、YAML形式の採用は確定していない。

Inspectorの表示順は`inspector_order`としてobjラベルの配列で別途保存する。
この順序はTXTの記述順・Layer・再生順を変更しない。

## 12. TXTと演出ファイルの同期

TXTと演出ファイルは、それぞれ異なる役割を持つ。

### 12.1 正本の原則

- TXTに明示された表示・演出値はTXTを正本とする。
- TXTに記述しない設定は、共通データベースまたはBlock別演出ファイルを正本とする。
- TXTの演出値を演出ファイルにも同期保存できるようにする。
- 同期保存された値は独立した正本として扱わず、TXTと矛盾しないよう管理する。

GUIで演出を変更した場合は、変更対象に応じて正本を更新する。

例：

**本文Fadeを0.4秒へ変更**

```text
[W Main]
こんにちは。
[/W] [FI]0.4
```

演出ファイルにも対応する値を同期する。

**ウィンドウ画像を変更**

TXTには変更を追加しない。

Window SettingsまたはBlock別演出ファイルの対象設定を更新する。

### 12.2 デフォルトとの差分

メインテキストobjの静的表示設定では、ウィンドウ名に対応するWindow Settingsを基準として差分を計算する。

- デフォルトと同じ値：TXTでは省略
- デフォルトと異なる値：TXTに記述可能な設定なら差分タグを出力
- TXTに出さない設定：演出ファイルで差分を保持
- デフォルトへ戻した値：不要な差分を取り除く

メインテキストobjの静的表示設定は、同名ウィンドウのデフォルト値と個別差分から解決する。
動的演出が指定されていなければ、その演出は実行しない。

Character Settingsでは、そのキャラに属するSize／Posの参照と、Block固有の数値指定を区別する。

### 12.3 変更時の動作

TXTを再読み込みした場合：

1. SegmentとBlockをIDで照合する。
2. objの構成と演出タグを解析する。
3. ウィンドウ名別デフォルト値、キャラの基本デフォルトとキャラ内のSize／Pos参照を解決する。
4. TXTに明示された差分を適用する。
5. Block別演出ファイルの詳細設定を適用する。TXT由来の同期値でTXTの正本を上書きしない。
6. 同期データを必要に応じて更新する。

既存データとの対応が不明な場合、設定を無断で消去・再割当てしない。

## 13. Blockの再生規則

以下は既存のBlock仕様を引き継ぐ。

### 13.1 オフセット

`T`はBlock開始からobjの再生開始までの時間を表す。

- 分解能は0.1秒
- 負数は0秒として扱う
- 同じオフセットのobjは同時に開始する

### 13.2 Layer

`L`はBlock内のobjの表示順を指定する。

- 0から始まる非負整数を使い、0がobjの最背面、1、2、3…の順に手前へ重ねる
- Layer数に仕様上の上限は設けない。20は上限ではなく、21以上も指定できる
- 小さい値ほど奥、大きい値ほど手前。空き番号があってもよく、追加・削除・並べ替え時に詰め直さない
- 最初のメインテキストobjのLayerはデフォルトで20とする。通常のobjはその下に配置する想定だが、メインテキストより上への配置も禁止しない
- メインテキストのLayerはウィンドウ名別デフォルト値から解決し、`[W ...]`行の`[L]`がある場合だけ上書きする
- 1つのBlock内で1レイヤーにつき1objとし、W/Oを合わせてLayerの重複を認めない
- 解決後のLayerが重複する場合はエラーとし、無断で別Layerに移動しない
- 同一Layer内の描画順を別途管理する必要はない
- Bgはobj用Layerの番号を使わず、Layer 0を含むすべてのobjより奥

### 13.3 演出

1つのobjに設定できる演出の再生単位は、1つのBlockにつき1回とする。

- Fade・Slide・Quakeは組み合わせ可能
- objごとに開始オフセットを指定可能
- 同一objに複数の時間差再生区間は設けない
- 入場と退場を分けたい場合はBlockを分ける

### 13.4 タイムライン

タイムラインはobjのオフセットと演出時間を表示・編集するGUIとする。

GUIで変更した値は、対応するテキストデータへ反映する。

タイムライン専用の別の時間情報は保持しない。

### 13.5 Segmentからの順次再生

最初の実装到達点を「Segmentを再生すると、含まれるBlockを順番に自動再生する」とする。

- Block間は基本的に自動進行する。クリック／決定入力を既定の進行条件にはしない。
- 背景遷移・各obj・UI命令の最後の終了時刻にBlock末尾の待ち時間を加えて次のBlockへ進む。Window Fade、Quakeの実際の停止時刻、[キャラの自動切り替え](Block.md#キャラの自動切り替え)の0.25秒も含める。[Waitの仕様](Block.md#wait)を参照。
- 所要時間が0のBlockは即座に次へ進む。読書時間や待ち時間は暗黙に追加しない。
- 最後のBlockの演出が完了したらSegment完了を通知し、最後の表示を保持する。
- Segment間は任意条件で進行できる設計とし、デフォルトは自動進行とする。条件の種類・評価方法は今後定義する。

現時点では[Section](Section.md)から複数Segmentを順番に自動再生できる。条件式評価とBook全体の管理は追加開発とする。使用方法と制約は[Segment再生](Segment.md)を参照する。

## 14. シナリオTXT記述例

以下は、Character Settings内のキャラ専用プリセットと、Window Settingsのウィンドウ名別デフォルト値を使用するBookのサンプルである。

登場人物名、素材ラベル、演出値は説明用とする。Window SettingsにはMainのLayer=20、AsideのLayer=21を登録済みとする。

```text
****************************************
[Segment a7c49e12b06d8f35]
****************************************
[Block f83a0d9c4271b6e2]
[エーコ]
[W Main]
こんにちは。
今日はお話をしていきたいと思います！
[/W] [FI]0.4 [FT]Linear
[Bg]genkan [BM]wipe_mask [BMC]Luminance [BD]0.8 [BS]0.1
[O Eiko] [Type]Ch [CID]eiko [Size]default [Pos]left [Base]eiko [Ex]defo [Ac]clear [T]0.0 [L]2 [FI]0.5 [FT]Linear
[O Su] [Type]Ch [CID]su [Size]L [Pos]right [Base]su [Ex]smile [Ac]clear [T]0.2 [L]3 [SL]0.6 [SX]600 [SY]-100 [SS]1.0 [SR]0
****************************************
[Block 2de719c5a8b4306f]
[スウ]
[W Main]
おはよう！
[/W] [FI]0.2
[Bg]genkan
[O Eiko] [Type]Ch [CID]eiko [Size]default [Pos]left [Base]eiko [Ex]defo [Ac]clear [T]0.0 [L]2
[O Su] [Type]Ch [CID]su [Size]L [Pos]right [Base]su [Ex]smile [Ac]clear [T]0.0 [L]3 [QX]0.6 [QY]0.4 [QGX]10 [QGY]5 [QFX]2 [QFY]3 [QD]false
****************************************
[Block 9b402f61d7e83ac5]
[エーコ]
[W Main]
わっ、びっくりした！
[/W]
[Bg]genkan
[O Eiko] [Type]Ch [CID]eiko [Size]L [Pos]nokezori [Base]eiko [Ex]surprised [Ac]clear [T]0.0 [L]2 [FI]0.3
[O Su] [Type]Ch [CID]su [Size]L [Pos]right [Base]su [Ex]smile [Ac]clear [T]0.0 [L]3
****************************************
[Block 6c85a3e09f12d4b7]
[エーコ]
[W Aside] [T]0.5
（まったく、困ったものだ……）
[/W] [FI]0.3 [SL]0.5 [SX]100 [SY]0
[Bg]genkan
[O Eiko] [Type]Ch [CID]eiko [Size]default [Pos]center [Base]eiko [Ex]defo [Ac]clear [T]0.0 [L]2
[O Illustration] [Type]Img [Img]sky.png [T]0.3 [L]5 [X]0 [Y]0 [S]0.8 [FI]0.5
****************************************
```

### 14.1 サンプルの特徴

- シナリオ本文は必ずBlock冒頭のスピーカー指定と`W`群の下に存在する。
- `[W Main]`はウィンドウ名Mainのデフォルト値を自動的に使用する。追加のプリセット参照タグは不要。
- メインテキストのデフォルト値は記述しない。
- 本文の演出差分だけ`[/W]`側に追加する。
- 背景・objは本文の後に記述する。
- キャラの大きさ・位置は、そのキャラ内の`Size`・`Pos`ラベルで指定する。
- 表情や素材の組み合わせは明示する。
- Fade・Slide・Quakeなどの基本演出はTXT上で確認できる。
- 詳細表示設定は別ファイルで保持する。
- 静的表示はデフォルト値・キャラのプリセット・個別指定から解決する。動的演出は明示したBlockだけで実行する。

## 15. 完全再現の要件

Bookのテキストデータをインポートすることで、次の情報を復元できなければならない。

1. Book・Section・Segment・Blockの構造と順序
2. 全シナリオ本文とSpeaker情報
3. 全objの種類・名前・参照素材
4. キャラクター素材の組み合わせ
5. 背景画像と背景トランジション
6. 位置・回転・拡大率・反転・layer
7. Fade・Slide・Quakeの全保存パラメータ
8. 開始オフセットとタイムライン情報
9. メインテキストの表示・演出設定
10. ウィンドウ名別デフォルト値・Character Settings・各キャラに属するSize／Posプリセット
11. TXTに記述しない詳細設定とBlock固有の差分
12. 素材ラベル・参照先・選択条件
13. Block内のユニークなobjラベルと、独立したInspector表示順

参照するアセットが欠落した場合、NOVELICAは欠落を報告する。

アセットが存在し、対応するランタイムが利用できる場合は、Bookをテキスト一式から再構築できなければならない。

設定データにはスキーマバージョンを設け、古いデータの移行も可能にする。

## 16. 未確定事項

次の事項は、現時点では詳細仕様が未確定である。

| 項目 | 検討内容 |
|---|---|
| テキストファイル形式 | JSON、YAML、独自形式の選択 |
| Book・Sectionの管理 | 具体的なファイル分割と所属情報の保存方法 |
| objラベル変更 | 外部編集での改名と演出データの対応付け。安定IDは導入せず、Block内ユニークラベルを使用する |
| Speaker | 複数`W`がある場合の話者指定の適用範囲 |
| タグの正式名称 | 演出タグ・Type略号の最終確定 |
| 演出Enabled | 演出タグと各Enabled項目の完全な対応。演出はBlockで明示し、無指定は演出なしとする |
| Slide詳細 | 実装済みの全補間パラメータとの対応 |
| Quake詳細 | 既存の全保存パラメータとの対応 |
| Layerの省略・新規追加 | メインテキスト以外のobjの省略時規則と、2つ目以降のウィンドウ登録時の初期値設定。最初のメインテキストは20、Wの省略値はウィンドウ名別デフォルトとする |
| 共通設定の変更 | ウィンドウ名別デフォルトとキャラ内プリセットのバージョン管理・Book配布時の固定方法 |
| シナリオ本文のエスケープ | タグに見える文字列を本文中に書く方法 |
| TXTと演出データの競合 | 外部編集で双方が変更された場合の検出・解決 |
| Block間の状態引き継ぎ | 前Blockからobj・背景をどのように継承するか |
| Segment間の進行条件 | デフォルトは自動。任意条件の種類・評価方法とBook側への接続。Blockの初期進行規則は13.5を参照 |

特に、演出パラメータの完全なタグ対応表は、現在の`BlockEntry.gd`および`Runtime/Godot/Obj/NodeObj.gd`の実保存項目との最終照合が必要である。

## 17. 既存実装との関係

この仕様書は、[Block.md](Block.md)および[NodeObj.md](NodeObj.md)に記載された単一Blockの再生・表示・演出仕様を基礎とする。

既存仕様で実装済みのものには、以下が含まれる。

- 5種類の表示用obj、[Block末尾のWait](Block.md#wait)
- 背景トランジション
- Character Settings
- Fade・Slide・Quake
- 複数メインテキストobj
- メインテキスト本文とウィンドウの独立Fade
- Layer・Start Offset
- Block Timeline
- 単一Segment内でのBlock自動再生と完了通知
- Section内でのSegment自動再生、Bg継承、完了通知
- Segment再生入口でのBlock ID・objラベル・Layerの重複検証

一方、本書で定義する以下の機能は、追加開発の対象である。

- Book単位のテキスト入出力
- Segment・BlockのTXTパーサーと、取込・複製時のID発行および参照管理
- Block別演出ファイル
- Godot Resourceだけに依存しないCharacter Settingsのテキスト入出力
- ウィンドウ名別のメインテキストobjデフォルト値（Window Settings）
- `[Size]`プリセットの拡張
- Character Settings内の立ち位置プリセットと`[Pos]`参照
- TXTとGUIの双方向同期
- テキスト一式からのBook完全再構築
- TXT取込時のBlock内ユニークobjラベルとLayer重複の検証

現行の単一Block実装は同一Layerのobjを許容している。Segment再生入口では非負整数・一意制約を検証する。最初のメインテキストのLayer=20はデモに適用済みだが、GUI追加時の初期値とWindow Settingsからの解決は追加開発する。
既存キャラデフォルトの選択時コピー方式と、Book側の参照・差分方式の移行でも既存の見た目を維持する。
Character Settingsの条件は現段階では保存欄のみで、空欄をtrue、非空欄を判定保留として扱う。ゲームフラグによる条件評価は別の追加開発とする。

既存のGodot Resource・Scene形式は実行時・エディタ用のキャッシュや生成物として利用してよいが、Book再現のための唯一の保存先としては使用しない。

---

**本仕様の中心原則**

NOVELICAのBookは、アセットとテキストデータ一式で完全に表現する。

ライター用TXTは、文章と基本演出を読み書きしやすい形式とする。

ライターが編集しない詳細設定も別のテキストデータへ保存し、情報の欠落を許容しない。

キャラクターだけがプリセットを持ち、そのデータは各キャラクターデータ以下に保存する。
メインテキストobjはウィンドウ名別のデフォルト値を使い、TXTでは個別に変えた項目だけを記述する。
動的演出はBlockごとに指定し、共通設定へ混在させない。

これらの原則を維持したまま、実装仕様を拡張していく。

## 18. 確認用モック

[シナリオTXT](examples/book_mock_v01/Scenario/Section01.txt)、[演出JSON](examples/book_mock_v01/Direction/Blocks.json)、[説明](examples/book_mock_v01/NOTES.txt)を参照。
モックはDraft 0.4に合わせて更新した記法案であり、現行ランタイム用の入力形式ではない。


## Book再生階層の実装（2026-12-11）

[Book再生・編集](BookPlayback.md)を実装した。Sectionは自由な名前を保持し、自動リネームしない。BookのFirst Sectionを開始点とし、SectionのNext Sectionで次を指定する。いずれも安定IDで保存し、Sceneツリーの並び順は経路に影響しない。Next Sectionが空ならBookを終了する。TXT／JSON入出力・同期は[TXT保存・同期](BookTextSync.md)として実装済み。条件式評価・Size／Posプリセットは引き続き未実装。

## TXT保存・同期の実装（2026-12-11）

現行実装の保存形式はschema_version 1。[TXT保存・同期](BookTextSync.md)に操作、正式タグ、保存ファイル、デフォルト、競合時の挙動を記載した。本書の追加開発リストのうちTXT入出力・双方向編集・キャラ設定のJSON化・Windowデフォルト・全現行プロパティ復元は実装済み。Size／Posプリセットと条件評価は設計段階のまま。モック0.4のファイルは新形式の入力ではない。
