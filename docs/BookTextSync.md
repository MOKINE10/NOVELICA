# Book TXT保存・同期

2026-12-14 更新 / 保存形式 schema_version 1

Bookの本文・基本演出をTXT、詳細設定をJSONに書き出し、外部編集後にGodotへ読み戻せる。既存のBook → Section → Segment → Blockの編集・再生構造を維持する。

非コア版での評価中に追加した機能、Core版への反映状況、評価作品の受け渡し手順は[ユーザー評価中の変更とCore版への引き継ぎ](CorePortingLog.md)に記録する。

## 操作

1. Book／Section／Segment／Blockを選択する。Inspector上部に`Save TXT`、`Reload TXT`、`Open TXT…`を表示する。どこから押しても、所属する**Book全体**が対象になる。選択Blockだけの部分保存・部分読込は行わない。
2. 保存先の親フォルダは **Project Settings → Novelica → Text → Script Root** で指定する。初期値は`res://Books`。各BookのInspectorに、現在の`Script Root`、管理名の`Book Name`、両者を合わせた`Save Path`を表示する。
3. `Save TXT`はBook全体のTXT一式を更新し、編集中のシーンも保存する。新規シーンでまだファイル名がない場合は⌘Sでシーン名を指定する。
4. `Sync Text On Save`がONなら、通常のシーン保存（Macは⌘S）でもBook全体のTXTを更新する。初期値はON。
5. 外部エディタで`Scenario/*.txt`を編集したら`Reload TXT`を押す。解析・検証後、Book全体の置き換えを確認する。読み戻しはUndo／Redo可能。同じIDのBlockが残っていれば、読込後もそのBlockを選択する。
6. 別の保存一式を使うときは`Open TXT…`で`Book.json`が入っているフォルダを選ぶ。確認後にBook全体を読み込み、Script Rootも選んだフォルダの親へ更新する。Undo時はこの設定も戻す。

外部変更を検出したファイルは自動保存で上書きしない。`Reload TXT`で取り込むか、Godot側を残すならScript Rootを別の新規フォルダへ変更して`Save TXT`する。Rootを変更しても既存フォルダを自動移動・削除しない。リアルタイムに外部編集を自動適用する機能ではない。通常のシーン保存が成功してもTXT同期が止まった場合は、Inspectorの状態とGodotのエラー出力に理由を表示する。

Bookを含まない単独Block／Segment／SectionシーンではTXTボタンを無効にし、Book内で開くよう案内する。

## Bookの名前を変える

作品の表示タイトルはBookの`Title`で変更する。TXT保存フォルダの名前を変えるには、Bookノードを選択し、Inspector上部の **Rename Book…** を押す。新しいBook Nameを入力し、変更前後のパスと操作内容を確認して **Rename Book** を押す。たとえばScript Rootが`res://Books`でBook Nameが`SuKawaii`なら、保存先は`res://Books/SuKawaii`になる。

- 既存Bookは現在のフォルダ名を引き継ぐ。新規Bookの初期名にはシーンファイル名を使い、未保存ならノード名を使う。フォルダ名として使えない場合はBook IDを使う。初回保存後はシーン名を変更しても保存先は変わらない。
- 現在のScript Rootに紐づいたフォルダがあれば、中に置いたメモ等も含めてフォルダごと改名する。初回保存、保存フォルダの消失、Script Root変更後の未連携時は、現在のシーンから新しいフォルダに書き出す。以前のRootにあるフォルダは移動しない。
- 改名を確定するとBook全体のTXT一式とシーンを保存する。シーン未保存の場合は⌘Sでシーンも保存する。Book ID、Title、シーンファイル名、ノード名、Script Rootは変更しない。読み戻すときのBook Nameは開いたフォルダ名で決まる。
- 別のファイルやフォルダと名前がぶつかった場合は上書きしない。紐づいたTXTに外部変更がある場合は、先にReload TXTで取り込む。複数のシーンが同じフォルダを参照している場合、他のシーンのリンクは自動更新されない。

## 再生前の保存

エディタ内のBook／Section／Segment／BlockのPlayとInspectorのPlay Triggerは、未保存状態では再生を開始しない。`Save Required`モーダルから`Save and Play`を押すと、所属Book全体のTXTとシーンを保存してから、選んだスコープだけを再生する。Cancelでは再生しない。新規シーンでは保存先を指定するダイアログも表示する。

Bookを含まない単独シーンではシーン保存を確認する。外部TXT変更・保存失敗時も再生を開始しない。自動進行による子Block／Segment／Sectionの開始時には繰り返しモーダルを出さない。`Sync Text On Save`がOFFでも、再生前には現在のBookとTXT一式の一致を確認する。シーンだけ保存してTXTが古い場合は、Save and PlayでBook全体を保存する。

F6／F5のビルド前にも同じ確認を行う。Godot標準の実行前自動保存が先に成功している場合は保存済みとして扱う。ゲーム実行中の通常再生にはエディタ用の保存モーダルを出さない。

BookDemoのサンプルは`Books/BookDemo`にある。冒頭の会話は`Scenario/Bell.txt`（Bell）にある。現在の保存先はInspectorのSave Pathで確認する。

## 保存一式

```text
Book.json                   Book設定、Section名・経路、Section/Segment設定
Scenario/<Section名>.txt    Segment、Block、本文、話者、Bg、基本演出
Direction/Blocks.json        Block詳細、obj詳細、UI Controls、Inspector表示順
Database/Windows.json       ウィンドウ名別の静的デフォルト
Database/Characters.json    キャラ名・素材一覧・条件・現行デフォルト
UI.tscn                     GodotのUIツリーを保持するテキストシーン
```

本文TXTだけでは全設定を復元できないので、フォルダ一式を管理する。画像・フォント・一般objの表示シーン等の外部アセットはコピーせず、`res://`パスで参照する。同じアセット配置とNOVELICAランタイムを持つプロジェクトで復元する。UIはGodotのノード構成自体がアセットに相当するため、Godotのテキストシーンとして保持する。

更新対象を全て検証・一時ファイルへ書き出してから置き換える。書き込み失敗時は置き換え済みファイルを元へ戻す。改名・削除・旧形式からの移行で不要になった管理対象のTXTは、変更されていないことを確認して保存時に削除する。無関係なファイルは削除・上書きしない。失敗時は削除した旧TXTも復元する。

## 人が編集するファイル

1つのSectionにつき1つのTXTを出力し、そのSection内の全Segment・全Blockをツリー順に連結する。ファイル名はシーンツリーの**Sectionノード名**を使う。例：`Bell` → `Scenario/Bell.txt`、`放課後` → `Scenario/放課後.txt`。Titleや内部IDはファイル名に使わない。

このTXTを外部エディタで編集し、任意のスコープの`Reload TXT`でBook全体へ反映する。本文変更のほか、Segment・Blockの追加や並べ替えも可能。全設定の復元には隣接するJSON・UIファイルも必要なので、TXTだけを別の場所へ取り出さず保存一式の中で編集する。

SectionをGodotで改名すると、次の保存でTXT名とBook.jsonの参照を一緒に更新する。Section IDと進行経路は変えない。外部でファイル名だけを変更する場合はBook.jsonの`scenario`参照も更新する必要があるため、改名はGodotから行うことを推奨する。

ファイル名に使用できない記号は置換し、末尾のドットや空白を除去する。日本語・内部の空白は保持する。Windowsの予約名には`_`を付ける。変換後の名前が重複する場合（大文字小文字だけの違いも含む）は、保存前にエラーで知らせる。Section名を変更して解消する。

旧形式の`Scenario/<Section ID>.txt`もBook.jsonの参照から読み込める。次の保存で名前付きTXTへ移行する。TXT内のSegment・Block IDは、詳細設定との対応を維持するため引き続き保持する。

## TXTの記法

```text
****************************************
[Segment a7c49e12b06d8f35]
****************************************
[Block f83a0d9c4271b6e2]
[エーコ]
[W Main] [WI]0.3 [WT]Linear
こんにちは。
今日はいい天気ですね。
[/W] [FI]0.4 [FT]Linear
[Bg]res://Resources/Assets/Bg/genkan.png [BD]0.8
[O Eiko] [Type]Ch [CID]eiko [Base]eiko [Ex]eiko_smile [Ac]"[clear]" [L]1 [X]-120 [Y]200 [S]0.5
```

- 構造は`Segment`→`Block`。順序はTXTの記述順。名前は従来どおりSegment1、Block1から振り直す。Section名・経路はBook.jsonで管理する。
- `[Segment]`／`[Block]`のIDを省略するとランダムIDを発行し、次回保存でTXTへ反映する。既存IDの重複はエラー。
- `W`と`O`のラベル、解決後のLayerはBlock内で一意。改名は安定IDで追跡せず、「Block ID＋ラベル」で詳細設定と対応させる。外部でラベルを変えても旧ラベルの詳細は自動移植しない。Main Textの新しいラベルはWindows.jsonにも登録する。
- 話者指定は、同じBlock内の後続Wへ適用する。Wの`[Speaker]`で個別指定も可能。次のBlockでは空の話者へ戻る。
- W本文の改行・空行・先頭末尾の空白を保持する。本文中で行頭に`[/W]`を書きたい場合は`\[/W]`、行頭のバックスラッシュは`\\`とする。本文中の他のタグ風文字列はそのまま書ける。
- ラベル・パス・値に空白、括弧、引用符、改行を含む場合はJSON文字列形式で引用する。例：`[O "画像 [A]"]`、`[Text]"一行目\n二行目"`。
- 保存時は先頭を含む各Segmentと各Blockの直前に、`*` 40個の区切り線を1行ずつ出力する。読み込み時は区切り線を省略できる。W本文外の空行と区切り線は無視する。未知のプロパティタグ、閉じ忘れ、不正な数値、欠落アセットはエラーとしてファイル名・行番号を表示する。

### 読み込み時に本文だけを追記する

同じSectionのTXT末尾に、次のように追記できる。

```text
[Segment]
[Block]
[シキネ]
ねえ、何を書いてるの？

[Block]
[スウ]
……ひみつ。

[Block]
誰かに聞いてみようかな？
```

1. 外部エディタで保存し、Inspectorの **Reload TXT** でBook全体を読み込む。話者を省略したBlockは地の文になる。
2. **Save TXT** で通常形式に揃える。SegmentとBlockのID、話者（地の文は `[""]`）、`[W ウィンドウ名]` と `[/W]`、Bg、詳細JSONを既存のBlockと同じ規則で出力する。簡易記法を区別するフラグは保存しない。

同じSection内で直近の `[W ...]` の名前を使い、登録済みの静的設定を適用する。まだ指定がなければ `Main`、登録が別名の1件だけならその名前を使う。候補がなくても標準の `Main`（Layer 20）で作成できる。明示した未登録名は従来どおりエラーになる。

連続する本文は次のタグ、区切り線、ファイル末尾までを1つのMain Textにまとめる。本文中の改行と空行は残し、前後の空行は除く。行頭に `[` を置く本文や、複数のウィンドウを使うBlockには通常の `[W ...]` と `[/W]` を使う。

新規Blockには前のBg、キャラ、話者、演出、Waitを引き継がない。演出もWaitもなければ再生時間は0秒になる。自動再生で読む時間を取るには本文の次の行に `[Wait]2.0` などを追加するか、読込後にInspectorでWaitを設定する。

## Wait

Blockの末尾に1.5秒の間を取る場合は、本文の外に `[Wait]1.5` と書く。1つのBlockで1回まで、非負の秒数で0.1秒単位。省略時は0で、0なら書き出さない。Waitを使う場合は読込側にも[対応が必要](CorePortingLog.md#006)。

Block内の間は各objの `[T]` で開始時刻を指定する。オレンジの帯は開始時刻と演出時間から自動計算する。

## 対応タグ

| 対象 | タグ |
| --- | --- |
| 種類 | Type: Ch / Img / Text / General |
| 共通 | T、L、X、Y、S、R、FH、FV |
| Fade | FIまたはFO、FT |
| Slide | SL、ST、SX、SY、SS、SR |
| Quake | QX、QY、QGX、QGY、QFX、QFY、QD、QJ、QJA |
| Window Fade | W開始行のWIまたはWO、WT |
| キャラ | CID、Base、Ex、Ac |
| 画像・サブテキスト | Img、Text、Font、FS、FC |
| 一般obj | Scene、CW、CH |
| Bg | Bg、BM、BMC、BD、BS |

FT／ST／WTは`Linear`、`EaseIn`、`EaseOut`、`EaseInOut`。Boolは`true`／`false`。FCはHTML色または引用したRGBA配列。書き出しでは色精度を保持するためRGBA配列を使用する。

外部アセットは完全な`res://`パスで書き出す。Bgの短い名前は`Resources/Assets/Bg`、Imgは`Resources/Assets/Image`を基準とし、拡張子を省略した画像名には`.png`を補う。シーン内に埋め込んだ画像Resource等は`@detail`として、JSON側のデータを参照する。

## デフォルトと詳細設定

Book内でMain Textの`Name`を入力し、`Set Current as Defaults`で登録する。同じ名前があれば、更新する他のMain Textの件数を確認してから確定する。旧デフォルトと同じ値の項目が更新され、個別の変更は残る。Book全体の`Save TXT`でWindows.jsonへ保存する。

`Window Name`の`Apply…`から名前を選ぶと、保存した静的設定を現在のMain Textに適用する。同じ名前を選び直すと個別変更をデフォルトに戻せる。別名を選ぶとobjのNameと、そのBlock内で旧名を指定していたUI Controlsの同期先も変わる。名前やLayerが他のobjと重なる場合は適用を中止する。登録・呼び出しはUndo／Redoに対応する。

Main Textの静的デフォルトはWindows.jsonでウィンドウ名別に保持する。初回書き出し時は、各名前の最初のMain Textから現在の見た目を採用する。動的演出、本文、話者、Offsetをデフォルトに含めない。同名ウィンドウの差分はTXTまたはBlocks.jsonへ保存する。Layerはデフォルトの一部。

Fade／Slide／Quake／Window Fadeの有効化はTXTが正本。対応する開始・時間タグを削除すれば無効になり、Blocks.jsonの古いEnabled値で復活しない。無効な演出のInspector設定値は詳細JSONに保持する。

Character Settingsは保存時点の設定をJSONへ格納する。読み戻し後はBookの`Character Database`を使用し、Character Settingsパネル・キャラ選択もこのBookのデータを編集する。プロジェクト共通の`Resources/CharacterSettings.tres`は自動上書きしない。既存の未読み戻しBookは従来どおり共通設定を使用する。

## 実装範囲

5種類のobj、Block末尾のWait、Bg、全BlockEntry保存プロパティ、UI Controls、UIツリー、Section経路、Inspector表示順、キャラ素材と条件文字列を保存・復元する。過去の`Resources/Assets/Book.txt`にある旧Fg記法は今回のパーサー形式ではなく、自動変換しない。

設計案の`[Size]`／`[Pos]`キャラプリセットは現行Inspectorに未実装のため、まだ使用できない。現在の位置・拡大率・回転は数値タグで保持する。条件式評価、自動競合マージも今後の拡張。未対応の独自Resource型は黙って捨てず、保存エラーにする（外部アセット化して参照できる）。

## 検証

`tests/editor_book_rename_review.gd`は隔離したコピーで実行する。改名確認とキャンセル、新規保存、日本語名、既存フォルダの移動、再読込、再生前チェック、同名衝突、外部編集の保護、保存失敗時の復旧を確認する。

`tests/test_book_text.gd`：全obj・日本語・改行・エスケープ・埋め込み画像・色の往復、TXT優先、演出削除、ID補完、重複／構文エラー、外部変更保護、再構築後のBook完走、Section名のTXT・日本語名・改名・旧形式移行・外部編集・ファイル名衝突保護。

`tests/editor_book_text_review.gd`：Inspector操作、読み戻し確認、Undo／Redo、通常保存時の同期、同期情報の保存、UI階層・プレビューの復元。

`tests/editor_save_guard_review.gd`：BlockからのBook全体保存・読込、各スコープの未保存再生阻止、保存後の指定スコープ再生、Project Settingsの保存先、読込後のBlock選択維持。
