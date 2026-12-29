# エディタの操作盤（Controller）の仕様

- 日付・担当：2026-12-29・設計はClaude Code。実装はCodexに引き継ぐ
- 状態：**実装済み**。[実装と検証の記録](2026-12-30-editor-controller.md)
- 基準：`main` の `v3.0.0-alpha.11`（`c923166`）

## 目的

エディタでBookを再生している間、ゲームでできるUIの操作をすべて行えるようにする。Godotの2D画面でのクリックはノードの選択に使われ、作品のUIには届かない。そこで、操作をまとめた小さなウィンドウを出す。

利用者が決めたこと：

- 2D画面を直接クリックする方式ではなく、別のウィンドウの操作盤にする。
- Bookの再生でできるUIの操作を、すべてできるようにする。
- 操作盤なので、情報が出ていればよい。見た目は無骨でよく、飾りは付けない。

ボタンの位置や押し心地の確認は、これまでどおりF6やF5で行う。

## ウィンドウの動き

- Segment、Section、Bookの再生を始めると出て、止めると消える。入力を待つたびに出し入れはしない。
- 動かした位置を覚え、次も同じ位置に出す。位置は個人のエディタ設定とし、作品やシーンには書かない。
- 閉じても再生は続く。再生パネルの **Controller** ボタンで、また出せる。
- 再生パネルの **Click**、**Answer**、**Variables** は操作盤に移し、パネルには残さない。
- エディタのキー操作を奪わない。2D画面のノードも、再生中に選べるままにする。
- 項目の名前は英語にする。

## 操作盤に置くもの

| 区分 | 内容 |
| --- | --- |
| 1 情報 | 今のSection、Segment、Blockと経過時間。何を待っているか、一時停止中か。変数の一覧（その場で書き換えられる） |
| 2 読み進め | クリック、`Wait Button`、動画のスキップ |
| 3 回答 | 選択肢はボタン、スライダーと文字は入力欄。ほかの部品は `suggestions()` の候補と **Custom…** |
| 4 再生 | 一時停止と再開、前のSegment、やり直し、次のSegment、シークバー。再生速度、文字の速さ、言語 |
| 5 画面のボタン | 今表示されているボタンやスイッチを名前で並べ、押すとEventsにつないだ処理を実行する |

- Functional Segmentを呼び出している間は、呼び出した先のBlockと入力待ちを扱う。
- 2026-12-30の仕様変更により、再生速度のみBook専用。SegmentやSectionから始めても、Bookと同じく一時停止・再開、やり直し、同一Sectionの経路上の前後移動とシークができる。独立したPreview Withは前後移動とシークを除く。
- 5では、表示されていない部品、押せない状態の部品、条件に合わない部品を、ゲームと同じように扱う。

### 対象外

- ブックマーク、タイトル、設定画面など、`NovelicaPlayer` の機能。
- 外部リンクを開く、ゲームを終了する。押しても実行せず、名前だけ見せる。
- Block Timelineの **Play**。演出だけを見るもので、Segmentの前後の入力待ちを通らない。

## 守ること

1. **シーンを変えない。** 再生、操作、停止の後に保存しても、シーンとBookのファイルは再生前と同じになる。再生中に保存しても、操作で変わった値は書かれない。
2. **プレイヤーの設定を書かない。** 速度、文字の速さ、言語は再生の間だけ使い、止めたら元の値に戻す。
3. **ゲームと同じ規則を使う。** 進行や回答の判断を操作盤に作り直さず、Runtimeにある関数を呼ぶ。
4. ゲームでの再生結果、保存形式、ブックマークは変えない。

## コードの手がかり

読んで確かめた範囲で、動かして試してはいない。より良い方法があれば変えてよい。

- **今の代行**　[SegmentPlayback.gd](../../addons/novelica_block/SegmentPlayback.gd)の `_current`、`_accept`、`_fill_answers`、`_answer`、`_custom_answer`、`_edit_variables` に、1〜3の元がある。Book、Section、Segmentの3つのパネルが同じスクリプトを使う。
- **引数を変えた試し再生**　Functional Segmentの **Preview With** は、`_copy` に置いた写しを再生する。操作盤もこの写しを対象にする。
- **再生の操作**　[Book.gd](../../Runtime/Godot/Book/Book.gd)に `pause`、`resume`、`can_move`、`previous_segment`、`restart_segment`、`next_segment`、`seek_segment` がある。シークバーの長さは、Sectionの `seek_count()`。
- **設定**　[PlayerSettings.gd](../../Runtime/Godot/Settings/PlayerSettings.gd)の `keep()` はエディタでは何もしないので、ファイルには書かれない。ただし `shared()` はエディタの中で1つを使い回すため、止めたら戻す必要がある。
- **エディタで止めてある所**　[Links.gd](../../Runtime/Godot/UI/Links.gd)の `tell`、[Button.gd](../../Runtime/Godot/UI/Kit/Button.gd)の `press`、[InputControl.gd](../../Runtime/Godot/UI/Kit/InputControl.gd)などは、`Engine.is_editor_hint()` のとき何もせずに戻る。5ではここを、操作盤からの再生中の操作だけ通す。編集中まで動くようにはしない。
- **元に戻す仕組み**　[UILayer.gd](../../Runtime/Godot/UI/UILayer.gd)の `_begin_preview` と `_end_preview` が戻すのは、主に目のアイコンの状態。Eventsが変える文、画像、押せるかは `firsts` と `Links.restore` が控える。`SetValue`、`AddValue`、`ToggleValue`、ページ送り、`Call`（作者のスクリプト）はこれだけでは戻らない可能性があるので、個別に確かめる。
- **再生中の保存**　[Shown.gd](../../Runtime/Godot/UI/Shown.gd)の `before_save` が守るのは表示の状態だけ。Eventsで変わったほかの値は対象に入っていない。
- **`Call` の扱い**　作者のスクリプトは `@tool` でなければエディタで動かない。動かせないときは、操作盤にその旨を出す。
- **選び直し**　[plugin.gd](../../addons/novelica_block/plugin.gd)の `_edit` は、同じものを続けて頼まれてもプレビューを作り直さない。戻すと[エディタが固まる](2026-12-29-remove-wait-for-click.md#後から直したことa01をエディタで開くと固まる)。

## 進め方

1. ウィンドウを出しても、エディタのキー操作と2D画面の選択が妨げられないかを小さく試す。
2. 1〜4を作り、確かめる。
3. 5と、元に戻す仕組みを作る。守ることの1を満たせない機能は、動かさずに名前だけ見せ、理由をここに書く。

## 実装時に制限した操作

- Eventsの `Call` はメソッド名を表示し、実行しない。作者の処理は `@tool` でもシーンやファイルへの書き込みを取り消せる保証がない。UIの写しには独自スクリプトやシーンで接続した信号を引き継がない。独自のボタンが持つ処理も代行しない。Wait Buttonの入力はSegmentに渡せる。
- 写しの外を対象にしたEventsは実行しない。外部リンクと終了は名前だけを表示する。NovelicaPlayerの機能、設定の切り替えやブックマーク削除モードの変更も対象外。外部の状態や保存済み設定を変えないため。
- 操作盤はGodotのメイン画面内を移動する。別のOSウィンドウへの入力やフォーカス移動を避け、背後の2D画面を引き続き操作できるようにした。

## 完了の条件

- `Examples/` の `InputKitDemo`、`InteractionDemo`、`FunctionalDemo` を、エディタの操作盤だけで最後まで進められる。
- 次のテストを加え、これまでのテストもすべて通る。
  - 各入力の回答、分岐、一時停止、前後への移動、シーク
  - 止めた後に、速度、文字の速さ、言語が元に戻ること
  - 窓の開閉、文の変更、変数の変更、値の変更をした後、止めて保存したファイルと、再生中に保存したファイルが、再生前と一致すること
- パネルのボタンを直接使う `editor_choice_review`、`editor_click_review`、`editor_interaction_review`、`editor_skip_review` は、操作盤に合わせて直す。確かめる内容は減らさない。
- 実画面で、ウィンドウの位置、フォーカス、マウスでの操作を確かめる。
- 更新する文書：[Function・Group・Route](../Interaction.md)、[変数の使い方](../Variables.md)、[Block](../Block.md)にある再生パネルの説明、[互換性の記録](../CorePortingLog.md)、[作業記録](README.md)。

テストと保存の確認には、作品のコピーを使う。コミットとプッシュは、利用者の指示を受けてから行う。
