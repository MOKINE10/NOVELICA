# ユーザー評価中の変更とCore版への引き継ぎ

> 001〜020は評価時点の記録で、移植状況とパスも当時のもの。移植後の状況はCore版の `docs/porting/CorePortingLog.md`、非Core版の現行配置は[プロジェクト構成](ProjectLayout.md)を参照。

2026-12-14 開始。GDScriptでのCore分離は完了。2026-12-16に非コア版で評価作品「ハロースウ」（HelloSu）が完成し、作者による基本ユーザーテストが完了した。次の作業は `novelica_core` での001〜020の移植、その後の再現テスト。現時点でCore版への実装反映と比較は未実施。

**次の作業用**　[移植手順と判定基準](HelloSu/README.md)・固定コピー `HelloSu/HelloSu-20261216.zip`（ローカルのみ）・[Block別の時間表](HelloSu/blocks.tsv)・[全Segmentの頭出し結果](HelloSu/seek.tsv)。各改修時点の動作記録は当時の作品に対するもの。完成版の比較にはこの固定コピーを使う。

このファイルを両ワークスペースから参照する。**非コア版での改善、Core版への反映、評価作品での互換確認**は別々に進捗を記録する。評価中のシナリオ編集や個人の設定は、移植対象の機能変更と区別する。

## 変更一覧

| 番号・日付 | 変更 | 非コア版 | Core版への反映 | 保存形式への影響 | 評価作品での確認 |
|---|---|---|---|---|---|
| [001](#001)・2026-12-14 | Book Name、保存先表示、Rename Book | 実装・テスト済み | 未反映 | フォルダ名のみ。形式変更なし | 未実施 |
| [002](#002)・2026-12-14 | UI ControlsのText Window Labelをプルダウン化 | 実装・テスト済み | 未反映 | 既存のラベル文字列を使用 | 未実施 |
| [003](#003)・2026-12-14 | Main Textのデフォルト登録・呼び出しUI | 実装・テスト済み | 未反映 | Windows.jsonと既存の差分を使用 | 未実施 |
| [004](#004)・2026-12-14 | Main TextをLayer 20から追加 | 実装・テスト済み | 未反映 | 新規追加時のみ | 未実施 |
| [005](#005)・2026-12-14 | Fade InとFade Outの明示選択 | 実装・テスト済み | 未反映 | 既存の方向フラグを使用 | 未実施 |
| [006](#006)・2026-12-14 | Block末尾のWaitとTimelineの空白表示 | 実装・テスト済み | 未反映 | 末尾Waitのみ新規TXT記法 | 未実施 |
| [007](#007)・2026-12-14 | Segment Inspectorの追加・コピー・貼り付け | 実装・テスト済み | 未反映 | 既存のIDと保存形式を使用 | 未実施 |
| [008](#008)・2026-12-14 | Block・SegmentのInspectorから確認付き削除 | 実装・テスト済み | 未反映 | 形式変更なし。削除内容は次回保存時に反映 | 未実施 |
| [009](#009)・2026-12-14 | Slide開始姿勢の自動表示とPreview From | 実装・テスト済み | 未反映 | エディタ表示のみ。形式変更なし | 未実施 |
| [010](#010)・2026-12-14 | Add NewのObjects Only／Duplicate All | 実装・テスト済み | 未反映 | 形式変更なし。新規追加時の初期値を変更 | 未実施 |
| [011](#011)・2026-12-14 | objのTransform・演出ごとのCopy／Paste | 実装・テスト済み | 未反映 | 既存プロパティのみ。形式変更なし | 未実施 |
| [012](#012)・2026-12-14 | 演出のクリップボードを最新1件に統一 | 実装・テスト済み | 未反映 | エディタ内のみ。形式変更なし | 未実施 |
| [013](#013)・2026-12-14（12-16改訂） | 同じキャラの素材・Transform変更時の自動切り替え（0.15秒後にFade Out、再生0.25秒・表示0.3秒） | 実装・テスト済み | 未反映 | 形式変更なし。再生時間・表示に影響 | 非コア版の一時コピーで確認。Core版比較待ち |
| [014](#014)・2026-12-14 | Main TextのFadeに話者名・話者画像を連動 | 実装・テスト済み | 未反映 | 形式変更なし。既存作品の話者の表示に影響 | 未実施 |
| [015](#015)・2026-12-14 | シナリオTXTの本文簡易入力 | 実装・テスト済み | 未反映 | 読込のみ拡張。保存は通常形式 | 非コア版の一時コピーで確認。Core版比較待ち |
| [016](#016)・2026-12-14 | Save TXTのシーン保存をボタン処理後に実行 | 実装・テスト済み | 未反映 | エディタ内の保存タイミングのみ | 非コア版の一時コピーで確認。Core版比較待ち |
| [017](#017)・2026-12-15 | Segmentの前にも区切り線を出力 | 実装・テスト済み | 未反映 | TXTの整形のみ。既存の読込処理で対応 | 未実施 |
| [018](#018)・2026-12-15 | 言語や記号の混在による文字の縦ずれを防止 | 実装・実描画確認済み | 未反映 | 形式変更なし。未指定時のフォントと行の配置を変更 | 非コア版のコピーでSegment6のずれが10pxから0pxに改善 |
| [019](#019)・2026-12-16 | 表示に応じてVPを更新し、選択・再生中のBlockだけ描画ノードを生成 | 実装・実描画確認済み | 未反映 | 形式変更なし。非選択のBlockには生成ノードがない | 非コア版のコピーで100 Block完走、30回のシークとエディタ選択を確認 |
| [020](#020)・2026-12-16 | Block切り替え・obj表示直後の1フレームのちらつきを解消 | 実装・実描画確認済み | 未反映 | 形式変更なし。初回の描画タイミングのみ | 非コア版のコピーで表示時間のある全99 Blockとエディタの切り替えを確認 |
| [021](#021)・2026-12-17 | 非Core版の配置を整理し、F5をハロースウに変更 | 実装・テスト済み | Core版で対応済み | 保存先とUIの参照パスを変更。schema 1を維持 | シーン・TXTで108 Blockと34か所のSeekが基準に一致 |
| [022](#022)・2026-12-17 | エディタ保存中のUIプレビューを維持 | 実装・テスト済み | Core版で対応済み | 形式変更なし | デモで保存時の透明度を確認 |

**末尾の `[Wait]` を含む評価作品は、Core版で読み込む前に006の対応が必要。** **キャラの切り替えには013、話者のフェードには014の対応が必要。** 001〜005と007〜012は編集機能の差で、保存形式を変えない。

## 001

### Bookの管理名とTXT保存フォルダを一緒に変更する

**きっかけ**　シーンを複製し、ノード名やTitleを変更しても、以前の保存フォルダ名が残っていた。Inspectorで保存先の由来が分からず、作品ごとに変更する操作もなかった。

**非コア版での操作と期待結果**

1. Bookノードを選ぶとInspector上部に `Book Name`、`Script Root`、`Save Path` を表示する。Titleは作品名、Book Nameは管理用のフォルダ名。親フォルダはプロジェクト共通の `Novelica → Text → Script Root` で決まる。
2. `Rename Book…` に新しい名前を入力する。確認画面に変更前後のパスと、フォルダの移動または新規作成のどちらを行うかを表示する。キャンセル時は変更しない。
3. 現在のRootに紐づいた保存フォルダがあれば、追加ファイルを含めて移動する。未保存、旧フォルダ消失、Root変更後で旧保存先が別の場所にある場合は、新しいフォルダへ現在のシーンから保存する。別のRootにある旧フォルダは残す。
4. Book全体を保存し、ファイル一覧の更新後にシーンを保存する。未命名のシーンは別途シーン保存を案内する。Book ID、Title、シーン名、ノード名、Script Rootは維持する。別シーンのリンクは書き換えない。
5. 無効な名前、別の既存フォルダやファイルとの衝突、紐づいたTXTの外部変更はエラーにする。既存フォルダの移動後にTXT保存が失敗したら、元のパスと紐づけへ戻す。シーン保存だけが失敗した場合は、TXTは新しい場所に残り、シーンの再保存が必要になる。

**保存互換性**　両版とも `schema_version 1`。Book Nameを新しいJSON項目として追加していない。シーン側の `text_subdirectory` を優先し、旧シーンでは `text_data_directory` の末尾を使う。初期名はシーンファイル名、未命名ならノード名を使い、利用できない場合はBook IDに戻す。Open TXT時は選択フォルダの末尾を管理名にする。Section名のTXT、各ID、objラベル、進行、演出の解釈は変わらない。保存先が別でも、同じBook IDなら同じデータとは限らない。

### Core版へ反映するとき

以下のリンクは非コア版の実装。Core版では同じ相対パスのGodot側へ必要な変更だけを移す。Core版の `BookText.gd` は既に `Core/Text/BookManifest.gd`、`ScenarioComposer`、`GodotAssets` と接続しているため、ファイル単位で上書きすると分離済みの処理が失われる。

| 非コア版の参照先 | 移す処理 |
|---|---|
| [Book/Text/Paths.gd](../Runtime/Godot/Text/Paths.gd) | `book_name`、`valid_book_name`、`directory_for`。既存の紐づけを優先して初期名を決める。 |
| [Book/Text/BookText.gd](../Runtime/Godot/Text/BookText.gd) | `Paths` 参照、`linked_folder`、`rename_problem`、`rename_book`。Core版の既存の読込、ハッシュ照合、保存処理を利用する。 |
| [BookTextActions.gd](../addons/novelica_block/BookTextActions.gd) | Book専用の名前・パス表示、改名確認、状態更新、シーン保存。移動した `UI.tscn` の旧パスをGodotが参照しないよう、再スキャン後に保存する。 |
| [改名テスト](../tests/editor_book_rename_review.gd) | Core版にテストと対応する `.gd.uid` を移し、隔離したプロジェクトで実行する。既存の [保存ガードテスト](../tests/editor_save_guard_review.gd) と [TXT往復テスト](../tests/test_book_text.gd) も確認する。 |
| [保存・同期の仕様](BookTextSync.md#bookの名前を変える) | 操作説明と初期名の仕様を反映する。Core版独自の解析処理についての追記を維持する。 |

**移植後の確認**　日本語名、大小文字のみの変更、キャンセル、同名衝突、未管理ファイルの保持、外部変更拒否、TXT保存失敗時の復旧を確認する。再起動後も新しい保存先を参照し、BlockからのSave TXTで同じBook全体を更新できることを確かめる。移植した日付・テスト結果・残件をこの項目に追記する。

### 予備確認の記録

2026-12-14、Godot 4.6.1。非コア版の改名・保存ガードのエディタテスト、TXT往復テストは通過。さらに、両プロジェクトの一時コピーを使い、非コア版BookDemoを `改名確認` に改名して出力した一式を、両版の `load_book` で読み込んだ。

- 両版ともBook ID、Title、保存フォルダ名が一致。自動起動を切り、手動で `play()`、`advance(100.0)` を実行。Bell → Sprint → LastPuddingの3 Section、12 Blockの開始イベント列が一致し、両版とも再生時間12.4秒で完了した。
- 両版が同じ条件で再保存した出力同士を比較。Section TXT全3本とJSON全4本はバイト単位で一致。UI.tscnの差はスクリプトのローカル参照IDのみ。両版で再読込に成功した。
- これはヘッドレスでのサンプル確認。実際の評価作品、画面表示、演出途中の見え方、Core版での改名UIは未確認。

## 002

### UI Controlsの同期対象をBlock内のMain Textから選ぶ

手入力によるラベルの間違いを避けるため、[TextWindowPicker.gd](../addons/novelica_block/TextWindowPicker.gd) を [BlockInspector.gd](../addons/novelica_block/BlockInspector.gd) のUI Controlsに登録した。Core版もGodotのInspectorに同じ変更を移す。

- Sync Text Window Appearanceがオンなら対象BlockのMain Textだけを列挙する。[First Main Text]は空文字、個別選択は名前の文字列として保存する。候補がない場合は(None)、保存済みの指定が見つからない場合は(Missing)を表示し、指定を保持する。
- UIの表示オフには既存のAction → Hideを使用。次のShowやFade Inまで非表示が継続する。同期時刻、Window不在・Fade Out時のスキップ、UILayerのSeek Bar追従設定は変更していない。[UI仕様](UI.md)も参照。

## 003

### Main Textのデフォルト設定を登録・呼び出す

保留を解除し、[WindowDefaults.gd](../addons/novelica_block/WindowDefaults.gd) を [ObjectComponent.gd](../addons/novelica_block/ObjectComponent.gd) と [BlockInspector.gd](../addons/novelica_block/BlockInspector.gd) に組み込んだ。[Book.gd](../Runtime/Godot/Book/Book.gd) の `text_window_defaults` に変更通知を追加。Core版でもこの通知と編集UIを移し、既存の `Scenario.WINDOW_STATIC` と `Values` を利用する。

- 現在のNameで登録する。上書き時は旧デフォルトと等しい項目だけを同じBook内の同名Main Textへ反映する。影響件数を確認でき、個別差分と本文・話者名・Offset・動的演出を保持する。初回登録時は他のobjに以前のデフォルトがないため書き換えない。
- Window Nameで選択した設定を現在のobjに適用し、NameとBlock内の明示的なUI同期ラベルも更新する。既存のラベルやLayerとの競合は適用前に知らせる。Undo／Redo対応。保存形式はschema_version 1のまま。[操作手順](BookTextSync.md#デフォルトと詳細設定)を参照。

## 004

### 新規Main TextはLayer 20から空き番号を選ぶ

[BlockActions.gd](../addons/novelica_block/BlockActions.gd) の `new_entry` を [InspectorObjects.gd](../addons/novelica_block/InspectorObjects.gd) と [Timeline.gd](../addons/novelica_block/Timeline.gd) の両方で使用する。Core版にはこの生成処理と呼び出しを移す。Main Textは20、他のobjは0から上方向へ最初の空きLayerを選ぶ。削除後の再追加で既存のNameが重なる場合は番号を進める。保存済みの0、手動変更、TXTの既定値、複製時のLayerは維持する。

## 005

### Fade InとFade Outの方向を明示する

従来はFade Inのチェックを外すとFade Outになり、操作が分かりづらかった。[FadeDirection.gd](../addons/novelica_block/FadeDirection.gd) の排他選択を [ObjectComponent.gd](../addons/novelica_block/ObjectComponent.gd) と [BlockInspector.gd](../addons/novelica_block/BlockInspector.gd) に登録した。Core版でも同じ2箇所に接続する。全objのFadeとMain TextのText Windowで方向を独立に選択できる。Enabled／Fade Enabledと、保存済みの `fade_in`、`window_fade_in`、FI／FO／WI／WOの意味は維持する。

### 002〜005の検証

非コア版の隔離コピーでGodot 4.6.1を使用。[editor_window_review.gd](../tests/editor_window_review.gd) でInspectorとTimelineの追加、同期ラベルの選択・欠落、登録の確認・取消、同名の個別差分、呼び出し、Undo／Redo、Fade方向の独立性、TXT保存・読込を確認した。UI再生、Book TXT往復、再生前保存ガードの各テストも通過。Core版へ移す際は新しいスクリプトと対応するuid、テストを移し、[editor_block_review.gd](../tests/editor_block_review.gd) の方向ラベルの期待値も合わせる。評価作品の再生確認とCore版でのテストはこれから行う。

## 006

### Block末尾のWaitとTimelineの空白表示

Block内の間は既存の `Start Offset` で作る。試作したWait objは評価者の意向で撤回し、途中停止処理、専用プロパティ、Layer例外、TXTの `[Type]Wait` も削除した。移植対象は以下の2点。[Blockの操作](Block.md#wait)と[TXT記法](BookTextSync.md#wait)を参照。

- [Block.gd](../Runtime/Godot/Block/Block.gd) の `Playback → Wait` は全演出後に加算する秒数。初期値0、0.1秒単位。[BlockTiming.gd](../Runtime/Godot/Block/BlockTiming.gd) はBg・obj・UIの最終終了時刻と末尾を含めた総時間を計算する。Core版はBlockのデータ変換と `Core/Block/BlockPlayback.gd` の所要時間へ反映する。objの開始時刻や再生時計は変更しない。
- [TimelineCanvas.gd](../addons/novelica_block/TimelineCanvas.gd) は上記の演出区間をまとめ、空白をオレンジの帯で描く。先頭の空白を含み、ドラッグ中も更新する。末尾のWaitは専用行で表示する。[Timeline.gd](../addons/novelica_block/Timeline.gd) の説明も移す。帯の計算は再生・保存に影響しない。

**保存と互換性**　[Scenario.gd](../Runtime/Godot/Text/Scenario.gd) では正の末尾Waitだけを `[Wait]1.5` のように保存する。[BookText.gd](../Runtime/Godot/Text/BookText.gd) でJSONから除外し、schema_versionは1を維持。従来のOffsetのみなら形式変更なし。Core版は `Core/Text/ScenarioParser.gd`、`ScenarioComposer.gd`、`ScenarioWriter.gd`、BookManifest、Godot側の変換で末尾Waitに対応する。試作のWait objを使った保存データはプロジェクト内に見つからなかった。試作記法がある外部TXTは読込時にエラーになる。

**確認**　Godot 4.6.1の隔離コピーで [test_wait.gd](../tests/test_wait.gd) と [editor_wait_review.gd](../tests/editor_wait_review.gd) が通過。重複演出、同期UI、先頭・途中の空白、末尾保持、時間繰越、TXT往復、ドラッグ、Undo、シーン保存、再生を確認。実画面でも帯を確認した。Block、Segment、Section、Book、UI、Bg、Quake、Book TXTの回帰テストも通過。BlockDemoのテストは表示5種が揃うことを確認し、同種の追加を許容する。エディタ起動時の既知の `p_name.is_empty()` ログあり。Core版への反映と評価作品の比較は未実施。

## 007

### SegmentのInspectorから全Blockをまとめて複製・貼り付け

[SegmentのInspector操作](Segment.md#segmentのinspector操作)を追加した。Section内のSegmentで `Add New Segment` を押すと、直後へ新しいIDのSegmentと全Blockを複製する。Sectionの `Add Segment` は従来どおり空のBlock1から開始する。Segmentがシーンルートのときは兄弟の追加のみ無効。

- `Copy` はSegmentのAutoplayとClip Contents、全Blockの設定をBlockとは別に保持。`Paste` は上書き先の名前とBlock数の増減を表示し、確認後に適用する。貼り付け先のSegmentと同じ順番のBlockのIDを維持し、不足分だけ追加、余剰分を削除する。操作ごとにUndo／Redo可能。
- 保存形式と再生処理の変更はない。複製したSegmentは挿入位置の順に再生される。既存作品の変換は不要。Waitを含む作品には引き続き006が必要。
- 移植先はGodotエディタ側。[BlockInspector.gd](../addons/novelica_block/BlockInspector.gd) に [SegmentActions.gd](../addons/novelica_block/SegmentActions.gd) を登録し、[SectionActions.gd](../addons/novelica_block/SectionActions.gd) の複製処理を共用する。プレビューをシーン保存対象から除外し、Undo／Redo後にSegmentとBlockの編集通知を再接続する。[BlockActions.gd](../addons/novelica_block/BlockActions.gd) の再挿入時の初期化も移す。Core版の再生・TXT解析処理は維持する。
- Godot 4.6.1の隔離コピーで [Segment操作テスト](../tests/editor_segment_actions_review.gd) がヘッドレスと実画面で通過。追加位置と連番、新規ID、コピーの独立性、別Sectionへの貼り付け、Block数の増減、キャンセル、Undo／Redo、シーン・TXTの保存と再読込、Book完走を確認。既存のBlock／Section操作テストは保存後に再生し、Section名を編集前後で比較するよう更新して通過。Block、Segment、Section、Book、Book TXT、Waitの回帰テストも通過。実画面起動時に以前からの `p_name.is_empty()` ログあり。Core版への反映と評価作品での確認は未実施。

## 008

### BlockとSegmentのInspectorから確認して削除する

選択中の[Block](Block.md)と[Segment](Segment.md#segmentのinspector操作)の `Paste` の隣に `Delete` を追加。モーダルにシーン内のパスを表示し、Segmentでは配下のBlock数も表示する。初期フォーカスは `Cancel`。シーンルートの削除は無効。

- 確認後、配下の設定ごと削除する。残りの連番を振り直し、次の項目、末尾なら前の項目、最後の1件なら親を選択する。Undoで元の位置・ID・配下の設定を復元し、復元したノードを選択する。Redoに対応。
- 既存のシーン・TXT・JSONに形式変更はない。次回保存時に削除結果が反映され、再生時は残った順に進む。素材ファイルは削除しない。
- Core版ではGodot側の [DeleteButton.gd](../addons/novelica_block/DeleteButton.gd) とUIDを移し、[BlockActions.gd](../addons/novelica_block/BlockActions.gd) と [SegmentActions.gd](../addons/novelica_block/SegmentActions.gd) に登録する。007の挿入・取り外し処理を再利用する。Coreの再生・保存処理の移植は不要。
- Godot 4.6.1の隔離コピーで [削除テスト](../tests/editor_delete_review.gd) が実画面・ヘッドレスともに通過。両方の確認・キャンセル・削除、連番、選択移動、Undo／Redo、シーン保存、TXT再読込、Book完走、ルートでの無効化を確認。既存のBlockとSegmentの追加・コピペ操作テストも通過。起動時に既知の `p_name.is_empty()` ログあり。Core版への移植と評価作品での確認は未実施。

## 009

### Slideの開始位置・拡大率・回転を編集しながら確認する

[BlockのInspector](Block.md) のSlideグループでFromの4項目をドラッグ・数値入力すると、そのobjの開始姿勢を表示する。`Preview From` をオンにすると編集後も表示を固定する。折りたたみ、Inspectorの切り替え、Play、Resetで解除する。Main Textはウィンドウを固定し本文だけ動かす。

- [ObjectComponent.gd](../addons/novelica_block/ObjectComponent.gd) が [SlidePreview.gd](../addons/novelica_block/SlidePreview.gd) をFrom欄の上に配置。GodotのEditorSpinSliderが発行するgrabbed、ungrabbed、value_focus_entered、value_focus_exitedを使用する。再生成時はconfiguration_changedで再適用し、[Block.gd](../Runtime/Godot/Block/Block.gd) のpreview_endedで再生・リセット前に解除する。
- 一時生成された表示ノードだけに開始姿勢を適用する。既存の作品、Transformの保存値、TXT・JSON形式、再生時間・演出の終点に変更はない。Core版はGodot側のInspectorとプレビューの生成・解除箇所へ移植する。Coreの演出計算やパーサーの変更は不要。
- Godot 4.6.1の隔離コピーで [エディタテスト](../tests/editor_slide_preview_review.gd) を実行。実画面でキャラのドラッグ・数値欄へのフォーカス、4項目の反映、固定、Undo／Redo、保存、Play／Reset、折りたたみを確認。ヘッドレスではMain Textのウィンドウ固定とInspector離脱も確認。Block、Segment、Book TXT、Waitの回帰テスト通過。実画面起動時に既知の `p_name.is_empty()` ログあり。Core版への反映と評価作品での確認は未実施。

## 010

### Add Newで複製範囲を選択する

007の追加操作を更新。配置を使い回して演出を付け替える作業に合わせ、[Add New Block](Block.md#複製範囲) と [Add New Segment](Segment.md#segmentのinspector操作) の通常クリックを `Objects Only` にした。隣の ▾ で `Duplicate All` を選ぶとその1回だけ全設定を複製する。Segmentは全Blockを順に同じモードで複製する。

- `Objects Only` は素材・本文・話者・ウィンドウ・Transform・反転・Layer・Inspector順・Bg画像を維持。Start Offset、Fade、SlideのFromを含む全演出、Quake、Window Fadeを初期化。Bg遷移は0秒・マスクなし、UI Controlsは空、末尾Waitは0秒。新しい演出やWaitを設定するまでは0秒で次に進む。コピー元や既存作品は変更せず、Copy／PasteとSection・BookのDuplicateは全設定を引き継ぐ。シーン・TXT・JSONの形式に変更なし。
- Core版は [AddNewButton.gd](../addons/novelica_block/AddNewButton.gd) とUID、[BlockActions.gd](../addons/novelica_block/BlockActions.gd) のclone_block、[SegmentActions.gd](../addons/novelica_block/SegmentActions.gd) と [SectionActions.gd](../addons/novelica_block/SectionActions.gd) のモード指定をGodot側に移す。[BlockEntry.gd](../Runtime/Godot/Block/BlockEntry.gd) のTIMING_PROPERTIESに相当する項目をCore版のモデルに合わせ、Transformを初期化対象から除外する。再生処理・パーサーの変更は不要。
- Godot 4.6.1の隔離コピーで [Block操作](../tests/editor_block_actions_review.gd) と [Segment操作](../tests/editor_segment_actions_review.gd) を検証。実画面でBlockのメニューと通常操作を確認。両モード、コピー元の独立性、全Blockの時刻初期化、Undo／Redo、TXT往復、Book完走が通過した。Section操作・削除とBlock、Segment、Section、Book、Book TXT、Wait、UI、Quakeの回帰テストも通過。起動時に既知の `p_name.is_empty()` ログあり。Core版への反映と評価作品での確認は未実施。

## 011

### Transformと各演出を個別にコピー・貼り付けする

[BlockのInspector](Block.md) の各objで `Transform`、`Fade`、`Slide`、`Quake`、Main Textの `Window Fade` の末尾にCopy／Pasteを配置。別Block・別objにも同種の設定を1回で貼り付けられる。コピー前はPasteを無効化し、コピー後はツールチップにコピー元を表示する。初版の種類別保持は[012](#012)で最新1件に変更した。

- 方向・Enabled・From・Duration等を含む各グループの値を即時反映し、操作単位でUndo／Redoする。Undo／Redo中も最後のコピー内容を維持する。Start OffsetとLayerは維持。Slideと到着時のTransform、本文FadeとWindow Fadeは独立する。Block／Segmentのクリップボードは変更しない。
- 一時的なコピー内容は保存しない。貼り付けた値は手入力時と同じく配置プレビュー・タイムライン・再生に反映され、既存形式のシーン・TXT・JSONに保存される。旧作品の変換は不要。
- Core版のGodot側で [ObjectComponent.gd](../addons/novelica_block/ObjectComponent.gd) のグループ末尾の処理と [EffectActions.gd](../addons/novelica_block/EffectActions.gd)・UIDを移植する。Text Windowはwindow_fade_の項目だけを含める。QuakeはDecayの後にJitterを復元する。再生・保存処理の変更は不要。
- Godot 4.6.1の隔離コピーで [演出コピーのエディタテスト](../tests/editor_effect_actions_review.gd) が実画面・ヘッドレスともに通過。別Block・異種obj間の貼り付け、他項目の保持、同値時の履歴、Undo／Redo、時間の更新、シーン保存とTXT再読込を確認。Block、Book TXT、Quake、Slideプレビューの回帰テストも通過。実画面起動時に既知の `p_name.is_empty()` ログあり。Core版への反映と評価作品での確認は未実施。

## 012

### 演出のクリップボードを最新1件に統一

011の操作を簡素化した。[BlockのInspector](Block.md) でTransform、Fade、Slide、Quake、Window Fadeのどれかをコピーすると前の値とコピー元を破棄し、最新の種類にだけPasteを許可する。別のobjやBlockに繰り返し貼り付けられる。Block・Segment全体のコピーは従来どおり。

- Core版は011と合わせて [EffectActions.gd](../addons/novelica_block/EffectActions.gd) の最新版を移す。`_copy` で種類・値・コピー元を一括で置換し、`_refresh` と `_paste_settings` で種類を照合する。履歴に渡した値は書き換えない。
- 既存作品、保存形式、再生処理に変更はない。Godot 4.6.1の隔離コピーで [エディタテスト](../tests/editor_effect_actions_review.gd) がヘッドレスで通過。全5種類の切り替え、旧Pasteの無効化、別Blockへの移動、再コピー後のUndo／Redo、シーン保存・TXT再読込を確認。今回の変更は実画面、評価作品、Core版で未確認。

## 013

### 連続するBlockで同じキャラの新旧の絵を重ねてフェードする

[キャラの自動切り替え](Block.md#キャラの自動切り替え)を追加。NameとCharacter IDが一致し、素材の実体またはTransformが変わった場合に発生する。前のFade Outと変更先の手動Fadeは除外。Start Offsetまで旧絵を保持し、新絵を0.2秒かけて表示する。開始から0.15秒後に旧絵を消し始め、0.25秒時点で旧絵のフェードを完了する。ほかの演出と並行し、最も遅い終了時刻に末尾Waitを加える。保存形式の変更はなく旧作品にも自動適用されるため、短いBlockは再生時間が延びる場合がある。

- [CharacterTransition.gd](../Runtime/Godot/Block/CharacterTransition.gd) に対象判定と2段階の透明度計算、[Block.gd](../Runtime/Godot/Block/Block.gd) に旧絵の一時合成と解放、[BlockTiming.gd](../Runtime/Godot/Block/BlockTiming.gd) にバーと所要時間の計算を追加。[Timeline.gd](../addons/novelica_block/Timeline.gd) と [TimelineCanvas.gd](../addons/novelica_block/TimelineCanvas.gd) で同じ時間を使用する。
- [Segment](../Runtime/Godot/Book/Segment.gd)、[Section](../Runtime/Godot/Book/Section.gd)、[Book](../Runtime/Godot/Book/Book.gd) は再生経路に沿って直前の設定を渡す。シークと単独プレビューは同じSection内の並びから復元する。Core版はCore/Block/BlockPlayback.gdで判定・時刻・新旧の透明度を計算し、SegmentPlayback、SectionPlayback、BookPlaybackで直前の状態を渡す。描画とInspectorはGodot側に残す。TXTパーサーの変更は不要。
- Godot 4.6.1の隔離コピーで [再生テスト](../tests/test_character_transition.gd) と [エディタテスト](../tests/editor_character_transition_review.gd) が通過。素材とTransform、手動Fade優先、Offset・Wait、Slide並行、連続再生・シーク・単独プレビュー、Reset時の解放を確認。既存の12本の回帰テストも通過。
- 初版（各0.2秒）の確認記録。評価シナリオSuKawaiiの一時コピーで、Segment3末尾からSegment4のBlock1へのsu_defo → su_smileを実描画し、0.1秒ごとに確認。新絵は0→50→100→100→100％、旧絵は100→100→100→50→0％。続くsu_smile_oへの切り替えと18.4秒でのBook完走も確認。単独Segmentの参照を調整後にヘッドレスで再確認した。作者の作品ファイルは変更していない。Core版への反映、評価作品の両版比較は未実施。
- 2026-12-16の初回改訂（各0.1秒）。　切り替えのテンポを上げるため、`CharacterTransition.PHASE` を0.2秒から0.1秒へ短縮。保存形式は変わらず、既存作品の再保存は不要。手動Fade・Start Offset・Waitの設定を維持し、自動切り替えが終了時刻を決めていたBlockは最大0.2秒短くなる。
- 初回改訂後のGodot 4.6.1でヘッドレス14本とエディタのTimelineテストが通過。SuKawaiiの一時コピーでSegment4を頭出しし、0.05秒刻みで新絵の不透明度が0→50→100→100→100％、旧絵が100→100→100→50→0％になることを確認。34 Segment・108 Block・自動切り替え31件を通し再生し、全体は207.8秒から207.0秒になった。Apple M1・Metalの実描画でもSegment4の表情切り替えを5時点で確認。作品データは変更していない。Core版への移植と比較は未実施。
- 2026-12-16の再改訂（計0.3秒の旧仕様）。　`CharacterTransition.gd` の時間を `FADE_IN`（0.2秒）と `FADE_OUT`（0.1秒）に分けた。各0.1秒の版と比べ、切り替えが尺を決めるBlockは最大0.1秒長くなる。手動Fade・Offset・Waitと保存形式は変わらず、既存作品の再保存は不要。
- Godot 4.6.1で自動切り替え・Segment・Section・Bookの再生テストとエディタのTimelineテストが通過。SuKawaiiの一時コピーで108 Block・自動切り替え31件を完走（207.4秒）。Segment4で新絵が0.2秒で不透明になり、旧絵が0.25秒で50％、0.3秒で0％になることを確認。作品データは変更していない。今回の実描画の目視確認とCore版への移植・比較は未実施。
- 2026-12-16改訂（計0.2秒の旧仕様）。　`CharacterTransition.gd` で旧絵のフェード開始を `FADE_OUT_START`（新絵の開始から0.1秒後）に設定。直前の版からBlockの尺は最大0.1秒短くなる。手動Fade・Offset・Wait・保存形式に変更はなく、既存作品の再保存は不要。
- Godot 4.6.1で自動切り替え・Segment・Section・BookのテストとエディタのTimelineテストが通過。SuKawaiiの一時コピーで108 Block・自動切り替え31件を完走（207.0秒）。Apple M1・MetalでSegment4の表情切り替えを0.05秒刻みで実描画し、0.15秒で新絵75％・旧絵50％、0.2秒で旧絵の解放を確認。重なりの途中は両方が半透明になり、背景が少し透ける。作品データは変更していない。Core版への移植・比較は未実施。
- **2026-12-16改訂（現行）**　`CharacterTransition.FADE_OUT_START` を0.15秒に変更。Core版の `Core/Block/BlockPlayback.gd` でも新絵のFade Inを0〜0.2秒、旧絵のFade Outを0.15〜0.25秒とし、実際の所要時間は0.25秒とする。Godot側のTimelineとTimelineCanvasではDuration・バー・ドラッグ範囲を0.3秒に丸める。手動Fade・Offset・Wait・保存形式は変更なし。既存作品は再保存不要で、自動切り替えが尺を決めるBlockは直前の版より最大0.05秒延びる。
- Godot 4.6.1で自動切り替え・Segment・Section・BookのテストとTimelineのエディタテストが通過。表示0.3秒と再生0.25秒を個別に確認。SuKawaiiの一時コピーで108 Block・自動切り替え31件を完走（207.2秒）。Segment4の新絵／旧絵の不透明度は0.15秒で75％／100％、0.2秒で100％／50％、0.25秒で100％／0％。作品データは変更していない。Core版への移植・比較は未実施。

## 014

### Main Textの本文Fadeに話者名と話者画像を連動する

[Main TextのFade](Block.md) で本文と話者が同じタイミング・方向・補間で現れ、消える。本文Fadeでウィンドウ背景は変化しない。Window Fadeは合成後の全体に1回だけ適用する。話者は固定配置を維持し、本文のSlide・Quake、Editor Visibleには追従しない。非表示の話者名を再表示しない。

- [MainTextDisplay.gd](../Runtime/Godot/Display/MainTextDisplay.gd) の `set_dialogue_alpha` で本文・話者名・話者画像を一括更新する。[MainTextObj.gd](../Runtime/Godot/Block/MainTextObj.gd) の本文Tweenの開始、進行、停止時に反映。既存の本文Fadeに自動適用される。保存形式、設定項目、再生時間は変わらない。
- Core版はGodot側のMainTextDisplayとMainTextObjの `_apply_fade`、`stop_effects` に反映する。分離済みのCoreの時間計算とWindow Fadeは維持する。
- Godot 4.6.1の一時コピーで [Blockテスト](../tests/test_block.gd) がヘッドレスと実描画で通過。話者名・画像、複数Main Text、同時Window Fade、非表示設定、固定位置とResetを確認。ヘッドレスエディタでTimelineの非線形Fade OutとEditor Visible復元、Segment、Wait、UI、Book TXT、Quake、キャラ切り替えの回帰テストも通過。Core版への反映・評価作品での比較は未実施。

## 015

### シナリオ執筆時にウィンドウタグを省略できるようにする

- [Scenario.gd](../Runtime/Godot/Text/Scenario.gd) の `parse` でBlock内のタグ外の本文をMain Textとして取り込む。話者はBlockごとにリセットする。複数行と区切り線、Section内で直近のウィンドウ名、初期値の選び方は[TXT仕様](BookTextSync.md#読み込み時に本文だけを追記する)に記載。
- 新規Blockに前の背景、キャラ、演出、Waitは追加しない。尺のないBlockは自動再生で即時に進む。既存の明示記法・再生処理・スキーマは変更なし。従来はエラーだったタグ外の文章もBlock内では本文と解釈する。
- Core版はSection単位のTXT読込処理へ移植する。通常のMain Text生成・検証を使い、保存側には簡易記法を追加しない。通常形式に保存済みのデータには015の対応は不要。
- Godot 4.6.1の一時コピーで [Book TXT](../tests/test_book_text.gd)、[エディタ読込](../tests/editor_book_text_review.gd)、Segment、Waitが通過。HelloSuに台詞2件・地の文2件を追記し1 Section / 8 Segments / 17 Blocks、既存TXT部分の一致、Main Text 2、ID・話者・W・詳細JSONの通常保存、再読込を確認。原本に追記していない。Core版での比較と実画面確認は未実施。

## 016

### Save TXTのシーン保存時に発生するGodot内部エラーを回避する

- 015のヘッドレスエディタ確認中、[BookTextActions.gd](../addons/novelica_block/BookTextActions.gd) のボタン処理内でシーンを保存するとGDScript内部エラーやクラッシュが発生。従来のW記法でも内部エラーを再現した。
- TXT書き込み後、[PlaybackGuard.gd](../addons/novelica_block/PlaybackGuard.gd) の `save_linked_scene` にシーン保存を遅延させる。対象Bookが現在のシーンにあることを再確認する。改名後のシーン保存も同じ処理を使う。既存作品、保存形式、再生ロジックは変更なし。Core版はGodotエディタ側の同等の保存経路を確認して移植する。
- Godot 4.6.1の一時コピーでHelloSuのReload TXT→Save TXT、[Book TXT](../tests/editor_book_text_review.gd)、[改名](../tests/editor_book_rename_review.gd) が通過。再生前の保存チェックは初回のBlock再生中判定が失敗し、60fps固定と通常速度の再試行はどちらも通過。ヘッドレスのサムネイル生成、証明書取得、エディタ個人設定の保存には環境由来のエラーあり。修正後のGDScript内部エラーは再現せず。実画面とCore版は未確認。

## 017

### Segmentの始まりをTXTで見つけやすくする

- [Scenario.gd](../Runtime/Godot/Text/Scenario.gd) の `write` で、ファイル先頭を含む各Segmentの直前にもBlockと同じ `*` 40個の行を出力する。[TXT仕様](BookTextSync.md#txtの記法)を更新。
- 既存TXTと簡易記法は区切り線なしでも読み込める。次回保存時に整形されるため、旧形式の作品では再生前に保存を求められる場合がある。ID、本文、JSONの形式、再生内容は変わらない。
- Core版ではSectionのTXT出力処理に同じ区切り線を追加する。Godot 4.6.1の[Book TXTテスト](../tests/test_book_text.gd)で先頭と途中のSegment、Block、旧形式の読込、再保存時の重複防止を確認。評価作品での実操作とCore版の比較は未実施。

## 018

### Main Text・話者名・Sub Textのベースラインを揃える

- HelloSuのSegment6で本文に三点リーダーが含まれると、同じ設定の前のBlockより本文が10px下に描かれていた。日本語と記号のフォントが異なり、行の高さが変動していた。
- [DialogueText.gd](../Runtime/Godot/Display/DialogueText.gd) で指定フォント（空なら同梱M+ 1c regular）のアセントと高さから各行の基準線を決める。文字の組版・折り返し・代替フォントはGodotのTextParagraphとTextServerが担当する。[MainTextDisplay.gd](../Runtime/Godot/Display/MainTextDisplay.gd) の本文と話者名、[Block.gd](../Runtime/Godot/Block/Block.gd) のSub Textで共用。本文先頭に合わせる話者位置にも描画と同じ行幅を使う。[Block仕様](Block.md)参照。
- シーン・TXT・JSONの保存形式や演出時間は変更なし。未指定のFontは保存上は空のまま。既存作品は字形、文字幅、改行位置、行送りやSub Textの描画サイズが変わる場合がある。Core版ではGodot側の上記表示経路と `res://Resources/mplus-1c-regular.ttf` を移植する。一般objや単体NodeObjのLabelは対象外。
- Godot 4.6.1の一時コピーで、Segment6の2文に共通する「して」の実描画の縦差が0px、エディタ上の基準線はどちらもY=891。日本語、英語、中国語、韓国語、タイ語、アラビア語、ヒンディー語を混ぜた本文と話者の共通文字、空行、折り返し、個別フォントを[Blockテスト](../tests/test_block.gd)で確認。NodeObj、Segment、Section、Book、TXT、Wait、Quake、UI、キャラ切り替えも通過。
- 既存のエディタ総合テストは変更前後とも同じ18件が失敗。作業用コピーで想定の5個構成に合わせ、Play前に保存を挟むと全判定が通過したが、Undo履歴に関するGodotの警告が残る。専用のSegment6のエディタ確認は通過。Core版、他OS、全言語の字形・収まりは未確認。

## 019

### 表示中のBlockに描画処理とメモリ使用を限定する

- 100 Blockの「ハロースウ」で非表示のobjにも大きな描画先を確保し続けていた。第1段階は [NodeObj.gd](../Runtime/Godot/Obj/NodeObj.gd) と [NodeObj.tscn](../Runtime/Godot/Obj/NodeObj.tscn) でSubViewportを `UPDATE_WHEN_VISIBLE` に変更。Block管理下では仮の表示物の生成を省く。解像度、合成単位、演出の数値は維持する。
- 第2段階は [Block.gd](../Runtime/Godot/Block/Block.gd) の `_build_display` と `_release_display` で、選択・再生時にBg、Objects、各obj、再生用の複製を生成し、交代・ツリー離脱時に解放する。非選択のBlockに対する `get_object()` は空になる。設定の参照と編集には `objects` を使う。停止と終了では最後の画面を保持する。仕様は [Block](Block.md) と [NodeObj](NodeObj.md) を参照。
- [Segment](../Runtime/Godot/Book/Segment.gd)・[Section](../Runtime/Godot/Book/Section.gd)・[Book](../Runtime/Godot/Book/Book.gd) は初期選択を親に委ね、直前のBgとキャラ設定を解放前に渡す。同期的な切り替えの間だけ元のキャラ画像を参照して同一素材を再利用する。先読み、常駐キャッシュ、描画ノードのプールは導入していない。[Timeline](../addons/novelica_block/Timeline.gd) の単独PlayもBlock側で保存確認・選択を行い、プレビューの二重生成を避ける。他の枝に残った編集通知で単独再生が止まらないようにした。
- シーン・TXT・JSONの形式、全Blockの編集ツリー、再生順、尺は変更なし。既存作品の変換は不要。Core版ではGodot側の描画ノードの寿命、再生範囲の選択、Timeline、Undo／Redo後の再接続を移植し、前の表示の解放後も013の自動切り替えとBgが正しく引き継がれることを確認する。一般objのシーンも表示時に生成されるため、非表示中にそのシーンの初期化や処理が走ることを前提にしない。
- Godot 4.6.1で [100 Blockの生成・解放テスト](../tests/test_block_lifecycle.gd) を含む14本が通過。[Bg](../tests/test_bg.gd) と [Segmentの複製](../tests/editor_segment_actions_review.gd) の判定を表示中・非選択時の仕様に合わせた。隔離エディタでSegment／Section再生、キャラ切り替え、Slide開始姿勢、追加・削除とUndo、Save and Play、TXT再読込を確認。評価作品でも9回のBlock選択で選択先以外にVPが残らず、全体のTXT出力が成功した。ヘッドレスエディタには証明書取得・サムネイル・個人設定保存の環境由来のエラーあり。
- Apple M1、Metal、1920×1080で評価作品の一時コピーを手動で時間送りし、34 Segment、100 Block、作中200.75秒を完走。Segment4のVP数は変更前187個から2個、Segment32の3人表示は4個、切り替え中の観測最大は5個。Segment4の描画先をRGBA8各1枚として合算した概算は6,527→72 MiBで、プロセス全体の実測値とは異なる。通常会話のフレーム時間中央値は約6.7ms。10回ずつ3組のシーク後、同じ場面のGodot映像メモリ報告値は毎回約323 MiB。実行全体のOS計測のピークメモリフットプリントは約1.24 GiB。
- この計測ではBlock切り替え処理の中央値は約2.5ms、90パーセンタイルは約95ms。新規素材を読む場面の引っかかりは残る。数値は作品・端末に依存する。長時間の反復、他端末、Core版での性能・互換性は未確認。Core版への反映は未実施。

## 020

### Blockの切り替え直後から合成画像を表示する

- 019の導入後、「ハロースウ」のSegment4でBlockの切り替え直後に背景だけが1フレーム表示された。新しいSubViewportの初回更新が `UPDATE_WHEN_VISIBLE` では間に合わず、キャラとMain Textが同時に欠けた。
- [NodeObj.gd](../Runtime/Godot/Obj/NodeObj.gd) の `_prime_composite()` でBlock管理下のobjが生成・再表示されたときに `UPDATE_ONCE` を指定し、描画後に `_resume_visible_updates()` で `UPDATE_WHEN_VISIBLE` に戻す。Offset待ちの非表示中は通常更新とし、表示開始時に再度初回描画を指定する。自動切り替え用の旧ポーズも対象。前のBlockや追加のバッファを保持しない。[NodeObj仕様](NodeObj.md)参照。
- 既存作品のシーン・TXT・JSON、再生時間、Offset、Fadeの値に変更なし。変換不要。Core版のGodot側で019を移植するときは、objの生成と表示復帰の経路にもこの初回描画処理を反映する。
- Godot 4.6.1、Apple M1、Metalで [Block実描画テスト](../tests/test_block.gd) にウィンドウ、画像、遅延表示の初回フレーム判定を追加。修正前8件失敗、修正後全件通過。ヘッドレス14本も通過。評価作品の一時コピーで全100 Blockを時間送りし、先頭の0秒Blockを除く99件は各開始時刻で静止させた1枚目と2枚目の画面が全画素一致。作中200.75秒、VP数は最大5個。エディタでSegment4のBlockを4回切り替え、キャラと本文のVPの初回・次回の画像ハッシュ不一致は8件から0件になった。エディタ起動時の `set_name` の空名エラーは修正前後で共通。Core版、他の描画環境、素材読込時の待ち時間の改善は未確認。

## 評価作品の受け渡しと再現確認

**HelloSuの基準は確定済み。** 2026-12-16 04:51 JSTの `Save/SuKawaii` 6ファイルはシーンの記録と全件一致。Godot 4.6.1の非コア版でシーンとTXTの再生結果が一致した。34 Segment、108 Block、208.000秒、末尾Wait 74件・計88.700秒。初回の0秒Blockを含む。固定コピーにはCore版に不足していた `Resources/Assets/Bg/aka_black.png` とそのインポート設定を含めた。Core版での比較は原本からの再保存を省き、ZIPから作業用に複製する。

ZIPのSHA-256は `c787ab4feefc433ce54b23932ac7c4f59f6a8d5691c036b53d9492aff05dd477`。展開後の248ファイルを照合済み。

1. **非コア版で基準を保存する。** 評価したBookのSave Pathを確認し、Save TXTを実行する。Book名、日時、Godotバージョン、該当する変更番号、期待する経路、注目箇所のSection名・Segment / Block ID・時刻を記録する。必要な箇所は画像や動画を添える。
2. **保存一式を複製する。** `Book.json`、`Scenario/*.txt`、`Direction/Blocks.json`、`Database/Characters.json`、`Database/Windows.json`、`UI.tscn` をフォルダごと渡す。画像・フォント・General obj等の参照素材もCore版の同じ `res://` 相対パスに揃える。両プロジェクトにある同名サンプルや共通キャラ設定の内容には差がある。
3. **Core版で複製したフォルダを開く。** 評価用のシーンで `Open TXT…` から `Book.json` のあるフォルダを選ぶ。この操作はBook全体を置き換え、Script Rootを選択フォルダの親に変更する。非コア版の基準データへ書き戻さないよう、複製を使用する。
4. **同じ操作で結果を比べる。** 読込エラー、経路・順序・再生時間、本文・話者とWindow、キャラ差分、Bg、重なり、Offset、Fade / Slide / Quake、UI同期とSeek後の復元を作品で使った範囲で確認する。Jitterの乱数列の完全一致は求めない。再保存と再読込も試し、途中の表示と最終状態は分けて記録する。
5. **違いを切り分ける。** 素材や設定の不足、編集機能の未反映、読込時の解釈差、再生時の挙動差を区別する。差が出たら再現操作、該当IDと時刻、期待値、実測、関連する変更番号を残す。評価作品の確認結果は下欄に追記する。

| 評価作品・保存日時 | 対象の変更番号 | Core版の読込・再保存 | 再生・表示 | 差異・残件 |
|---|---|---|---|---|
| HelloSu（SuKawaii）・2026-12-16 04:51 JST | 001〜020。編集UIは個別テストを併用 | 未実施 | 非コア版の基準取得済み。Core版は未実施 | 006のWait、013の現行時間、014・018〜020の表示を重点確認。全件の反映と比較結果を追記する |

## 次の変更を記録するとき

非コア版で改善を実装したら、一覧に番号を追加し、次の書式で詳細を追記する。保存形式に影響する場合は、Core版で評価データを開く前に必要な対応も明示する。

~~~text
番号・日付・変更名
評価で困った操作と、変更後に期待する挙動
非コア版の変更ファイル・関数・仕様書
保存データへの影響、旧データの扱い、再生への影響
Core版で反映する箇所と、既存実装との違い
非コア版での確認結果、未確認の範囲
Core反映状況・日付、移植後の確認結果、評価作品での残件
~~~

## 021

### 非Core版の配置と保存先

[移行表](ProjectLayout.md)のとおり実装を `Runtime/Godot/`、作品を `Books/` に集約した。Core版の `Runtime/Godot/Text/` と同様、Valuesで既存の型識別子を解決し、BookTextで旧UI参照を読込時に変換する。GodotAssetsは組み込みシーンの旧パスと新パスを相互変換する。非Core版の再生処理とQuakeMotionを維持した。

両作品のTXT・JSONと素材は移動前と同一。UI.tscnのスクリプト参照とシーンの同期記録を更新した。`tests/test_project_layout.gd` で両作品の同期と旧UIの読込を確認。ハロースウは208.000秒。全BlockとSeekの記録を照合した。画面の目視比較、外部の独自シーンの互換性は今回の検証対象外。

## 022

### 保存処理が重なったときにプレビューの透明度を復元する

整理前の非Core版で、シーン保存からTXT同期でUIを保存すると、保存前の表示状態が既定値で上書きされた。`Runtime/Godot/UI/UILayer.gd` で最初の保存開始時だけ状態を記録し、最後の保存終了時に復元する。Core版の同ファイルで対応済み。ゲーム実行時の処理と保存形式への影響はない。

`tests/editor_ui_review.gd` で二重の保存通知と実際のシーン保存を確認。「プリン争奪戦」のシークバーは保存データで不透明度1.0、プレビューで0.5を維持した。手動のGUI操作は未確認。
