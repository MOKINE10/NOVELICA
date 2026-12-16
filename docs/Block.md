# NOVELICA Block仕様

更新日: 2026-12-16

開発段階: **アルファ版**。単一Blockの基本機能は一旦完成とし、今後は使用中に見つかった不具合修正と必要なリファクタリングを継続する。次の開発目標はBookシステムとする。

Blockは、背景と複数のobjについて、表示設定・演出設定・開始タイミングをまとめて持ち、呼び出されたときに再生する単位とする。

単一Blockのアルファ版として、5種類の表示用obj、[Wait](#wait)、背景トランジション、layer、オフセット、エディタ用タイムラインに対応している。上位の[Segment](Segment.md)が、待ち時間を含む再生時間に従って次のBlockへ進む。objの合成・演出の基盤については [NodeObjの現状と使い方](NodeObj.md) を参照する。

Bookのテキスト入出力に向けた拡張設計は [Bookテキストデータ仕様書 Draft 0.4](Book.md) を参照する。キャラ内のSize／Posプリセット、ウィンドウ名別のメインテキストobjデフォルト値、TXT入出力と最初のメインテキストの標準Layer=20の自動適用は追加開発の対象であり、このページに記載する現行実装とは区別する。

Segment／BlockのランダムID保存と、Segment再生前のobjラベル・Layer一意性検証は実装済み。これらの検証は単一Blockの編集を制限しない。

## Blockの構成

Blockは、Bgとobj設定の一覧を持つ。objを追加するごとに、そのobjに対応する設定項目をBlock側へ追加する。

Bgは背景専用の要素とし、obj一覧とは独立して扱う。

Bookの最上段UIへ指示する`UI Controls`配列も持つ。複数UI要素へのShow／Hide／Fade、Windowの完全表示との同期を設定できる。詳細は[UI仕様](UI.md)を参照。

## objの種類

| 種類 | 役割と固有の情報 |
| --- | --- |
| 一般obj | 最も汎用的なobj。Godot上で構成できる表示要素を、NOVELICAの共通プロパティに従って再生する。表示内容を画像やテキストだけに限定しない |
| 画像obj | 画像を指定して表示する。一般objを画像用途に使いやすくしたインターフェース |
| サブテキストobj | 入力したテキストを配置する。一般objをテキスト用途に使いやすくしたインターフェース |
| メインテキストobj | 本体は全演出に対応する本文。ウィンドウと話者は固定配置。話者名と話者画像は本文と一緒にフェードする。ウィンドウ側のFadeは本文も含む全体に適用する。本文のEditor Visibleはウィンドウ・発話者名には適用しない |
| キャラobj | 画像objの特殊版。キャラクターの画像レイヤーの組み合わせ情報を持ち、Viewportで合成した結果をアニメーションさせる |

## obj本体とBlock側の役割

obj本体は、画像・テキスト・キャラクターのパーツ構成などの表示内容と、表示・演出を実行する機能を持つ。

Block側は、そのBlock内で各objをどう配置し、どう再生するかを保持する。位置や演出などの基本情報は、Block側の設定を対象objに適用して再生する。

| Block内の各obj設定 | 内容 |
| --- | --- |
| 対象obj | 再生するobj |
| 位置 | X・Yの配置 |
| 回転 | 回転角度 |
| 拡大 | スケール |
| 反転 | 水平・垂直反転 |
| Fade | 透明度の演出設定と時間 |
| Quake | 揺れの演出設定と時間 |
| Slide | 位置・回転・拡大などの補間設定と時間 |
| layer | Block内でのobj同士の表示順 |
| オフセット | Block開始から、そのobjの再生開始までの時間 |

layerとオフセットはBlock側だけが持つ情報とし、obj本体にはNOVELICAのプロパティとして持たせない。Blockがlayerに従ってobjを並べ、オフセットに従って再生を開始する。

キャラ内部のベース・表情・アクセサリなどの重なり順は、キャラを構成する情報としてキャラobj側で管理する。Block側のlayerとは区別する。

演出名は元のNodeObjに合わせて `Fade`／`Slide`／`Quake` とする。旧Block UIの `Tween`／`Shake` という言い換えは使用しない。保存済みの `slide_*`／`q_*` プロパティ名は変更しない。

## オフセット

オフセットは、Blockが呼び出されてからobjの再生を開始するまでの時間とする。

- 開始時刻の最小分解能は0.1秒とし、それより細かい差は区別しない。
- オフセットは0.1秒単位で扱う。
- 同じオフセットのobjは同時に処理し、それぞれの設定で再生する。
- 0.1秒の分解能は開始時刻の指定に適用する。アニメーション自体は滑らかに再生する。

## タイムライン

タイムラインは、各objの開始オフセットと設定された演出時間を数直線上に表示・編集するUIとする。

オフセットの数値欄とタイムラインは、同じデータの別の表現形式とする。一方で開始時刻を編集すると、もう一方にも反映する。タイムライン専用の開始時刻を別に保持しない。

1つのobjにつき1つの再生区間を表示し、各演出に指定された時間を表示に反映する。Bgについては、指定された背景トランジション時間を反映する。

区間の終端は設定された時間を示すものであり、objの消去、Block全体の終了、次のBlockへの移行の判定には結び付けない。終了の定義は今回の実装では扱わない。

## アニメーションの制約

同一Block内では、各objのアニメーションは1回だけ再生する。

- 1つのobjに対し、開始オフセットと1組の演出設定を持つ。
- Fade・Quake・Slideの組み合わせは可能とする。
- 同じobjのアニメーションをループさせない。
- 時間を空けて同じobjを再びアニメーションさせる追加の再生区間は持たせない。
- 入場と退場を表現する場合は、Blockを分ける。

将来のBlock連結では、次のような構成を想定する。

```text
Block A: キャラがフェードインする
Block B: キャラを表示したまま本文を表示する
Block C: キャラがフェードアウトする
```

Block自体を再度呼び出して再生することは、同一Block内でのobjの再アニメーションとは別に扱う。

## Viewportでの合成

合成は各objの内部だけで行い、obj単位でアニメーションさせる。キャラobjでは、画像レイヤーを合成した結果に演出を適用する。

メインテキストobjでは、固定ウィンドウ・発話者名と本文を同じViewport内に描画する。本文にはTransform／Fade／Slide／Quakeを適用し、その結果をウィンドウ・発話者名と合成する。ウィンドウ側のFadeは合成後の全体に適用し、本文の描画も制御する。話者名と話者画像は本文のFadeに連動し、本文の移動や揺れには追従しない。描画範囲はBlockのサイズとし、本文をウィンドウの外へ動かせる。

異なるobj同士は合成しない。同じオフセットで開始する場合も各objを独立して再生し、表示の重なり順はBlock側のlayerに従う。同時刻のobjをまとめる演出グループは設けない。

## キャラの自動切り替え

連続するBlockに同じ `Name` と空でない同じ `Character ID` のキャラobjがあり、Base・Ex・Acのいずれかの素材、またはTransform（位置、拡大率、回転、水平・垂直反転）が変わった場合、自動で切り替える。Layer、Start Offset、演出設定だけの変更では発生しない。変更先のキャラに手動のFadeが有効な場合はそちらを優先する。前のBlockでFade Outしたキャラは再表示しない。

| 新しいキャラのStart Offsetからの経過時間 | 新しい絵 | 直前の絵 |
| --- | --- | --- |
| 開始前 | 非表示 | 元の配置で表示 |
| 0〜0.15秒 | 不透明度0％から75％へ | 不透明のまま |
| 0.15〜0.2秒 | 不透明度75％から100％へ | 不透明度100％から50％へ |
| 0.2〜0.25秒 | 不透明のまま | 不透明度50％から0％へ |
| 0.25秒以降 | 表示 | 一時ノードを解放 |

直前のキャラの素材と最終Transformから絵を再合成し、変更先のLayerで新しいキャラのすぐ下に置く。前の演出は繰り返さない。新しいSlide・Quakeや他のobjとは同時進行し、再生時間は自動切り替え（0.25秒）と手動演出のうち長い方を使う。Block Timelineでは自動切り替えのバーとDuration表示を0.3秒に丸める。例えばStart Offsetが0.3秒、他に演出がなく末尾Waitが1秒なら、実際の合計は1.55秒になる。

[Segmentの再生](Segment.md#自動進行)では直前のBlockから引き継ぐ。配置編集中は完成形を表示し、Block TimelineのPlayで切り替えを確認できる。設定の追加や再保存は不要。

## Bg

BgはBlockの背景画像とし、すべてのobjより下のレイヤーに表示する。

Bgは背景画像、トランジションに使用するアルファ画像、遷移時間を持つ。背景が切り替わる場合は、指定されたアルファ画像に従い、指定された秒数をかけて遷移する。

将来のBlock連結では、直前のBlockと同じ背景データの場合は更新処理を省略する。直前のBlockとの比較は、今回の単一Block実装には含めない。

## 将来の実装と保留事項

- Blockを連ねてコンテンツを構成する機能。
- 指定したBlockを繰り返し呼び出して再生する機能。
- Block間でのobjと背景の表示状態の引き継ぎ、および再呼び出し時の初期化。
- 直前のBlockとの背景データの比較と、同一背景の更新省略。
- Block全体の終了条件、終了を受けた次のBlockへの移行。

これらは、単一Blockの配置・時間指定・再生とは分けて検討する。

## 実装と編集方法

### 確認用シーン

1. Godotで `Examples/BlockDemo.tscn` を開く。
2. ルートの `BlockDemo` を選ぶと、下部に `Block Timeline` パネルが開く。
3. `Play` でBlockをプレビューし、`Reset` で全objの配置を確認する状態に戻す。
4. F6で確認用シーンを実行する。画面内の `Play Block` ボタンで繰り返し確認できる。

プラグインは `project.godot` で有効化している。パネルが表示されない場合は、プロジェクト設定のプラグインで `NOVELICA Block` の有効状態を確認する。

新しいBlockはSegmentのInspectorから追加する。NodeObjの確認には `tests/fixtures/NodeObj.tscn` を使う。

### 素材の選択フォルダ

Blockとobjの素材欄は、ファイル名または `Choose…` を押して選択する。リソース型を大量に表示する標準メニューの代わりに、用途ごとのフォルダ内を参照する専用ダイアログを使用する。

| 素材欄 | 選択範囲 |
| --- | --- |
| `Bg Image` | `res://Resources/Assets/Bg/` |
| 画像objの `Image` | `res://Resources/Assets/Image/` |
| Character Settingsの `Material` | `res://Resources/Assets/Fg/` |
| フォント・一般objのシーン・背景マスク・スピーカー画像・ウィンドウ画像 | `res://Resources/` |

各範囲の下位フォルダも使用できる。必要なリソース型でファイルを絞り込み、範囲外のファイルや異なる種類のリソースは選択・ドロップできない。`×` で画像などの指定を解除できる。キャラの構成は従来どおり `Fg/<Character ID>/base`・`ex`・`ac` を使用する。

Blockのキャラ設定は、共有データ `Resources/CharacterSettings.tres` に登録された候補からプルダウンで選択する。`Character Id` はキャラクター名を表示し、内部には変更されないIDを保存する。`Base Name`・`Expression Name`・`Accessory Name` は、そのキャラの `base`・`ex`・`ac` リストに登録されたラベルを重複なしで表示する。各パーツは `[clear]`、キャラ未指定は `[none]`。保存済みのラベルが見つからない場合は `(Missing)` と表示し、指定を勝手に変更しない。フォルダを直接走査する方式は設定シートの `Scan Fg` に移した。従来の `asset_root_path` は保存互換用に残すが、BlockのInspectorでは表示せず、実際の素材は設定シートの割り当てで決める。

### Character Settings

エディタ下部の **Character Settings** から編集する。Blockとは独立したプロジェクト共通データで、既存の9キャラ・102素材をファイル名のラベルで初期登録している。データ形式はGodot Resource（`.tres`）。ラベルや条件の編集に素材ファイルのリネームは不要。

- `+ Character` でキャラを手動追加できる。上部でキャラを選択し、`Character Name` を編集する。内部のIDはそのままなので、キャラクター名を変更してもBlockの参照は維持される。
- `base`・`ex`・`ac` の各タブに独立したリストを持つ。カラムは **Label / Material / Condition**。
- `Scan Fg` は `Resources/Assets/Fg/<キャラフォルダ>/base・ex・ac` を走査し、新しいキャラ・PNG素材を追加する。取得時のラベルは拡張子を除いたファイル名。再取得しても既存のラベル・条件・順序・デフォルト値は上書きせず、削除済み素材の行も自動削除しない。
- LabelとConditionはセルを編集する。Materialはフォルダボタンから具体的な画像ファイルを指定する。ワイルドカードやファイル名の推測で解決しない。
- `+ Add Row`・`Duplicate`・`Move Up`・`Move Down`・`Remove Row` で行を編集・並べ替えできる。同名ラベルの行を複数登録できる。`[clear]` は非表示指定の予約名。
- 選択したラベルに一致する行を上から評価し、最初に条件を満たす行の素材を採用する。現段階では条件式・ゲーム変数は未定義で、**空欄（空白のみを含む）だけtrue、非空欄は判定保留としてスキップ**する。条件文字列は入力・保存できるが実行しない。将来はゲームフラグ等の判定をここへ接続する。該当行がなければそのパーツは非表示。画像が欠損した採用行について下の行へ切り替えることはしない。
- 素材の解決はBlockのプレビュー生成時および再生開始時に行う。再生中にゲームフラグで差し替える機構は現段階では実装しない。
- キャラのデフォルト値は `Obj Scale`・`Obj Rotation`・`Obj Pos Y` と各リストのラベルによる組み合わせ。高さは従来の相対位置パラメータと同じ。Xは常に `0`（中央）を初期値とする。
- Blockで別のキャラを選択したときにデフォルト値をまとめてコピーする。以降はBlockごとに調整可能で、設定シートのデフォルト変更や既存Blockの読み込みで配置を上書きしない。キャラ選択と初期値の適用は1回のUndoで戻せる。
- キャラobjのInspectorの `Character` グループ末尾に `Set Current as Defaults` ボタンを置く。現在の `Obj Scale`・`Obj Rotation`・`Obj Pos Y`・`Base Name`・`Expression Name`・`Accessory Name` を、選択中キャラのデフォルトとして登録する。確認モーダルに対象キャラと変更前後の値を表示し、`Register Defaults` で確定、Cancelで取り消す。Xのデフォルトは中央（0）のまま。演出・反転・Layer・Start Offsetは登録対象外。登録はCharacter SettingsのUndo/Redoに対応し、`Save` または通常のGodotの保存操作で `.tres` に保存する。
- ラベル自体はBlockに文字列で保存するため、使用中のラベルを改名した場合はBlockとデフォルト組み合わせの選択を更新する。同名ラベルの素材・条件・優先順位の変更は、そのラベルを使うBlockに反映される。
- シート内の変更は `Undo` / `Redo` で戻せる。`Save`、または通常のGodotの保存操作で共有データを保存する。キャラ削除は登録情報のみを対象にし、素材ファイルや既存Blockは削除しない。

この制限はNOVELICAのInspectorで新しく素材を選ぶときに適用する。既存シーンに保存済みの範囲外の参照は保持し、素材の移動や実行時の読み込み制限は行わない。Godot全体のFileSystemドックは変更しない。

### objの追加と編集

Blockを選ぶと、Inspectorの `Objects` にobjの個数分のパネルが縦に並ぶ。各パネルの見出しには種類と名前を表示し、クリックすると折りたたみ／展開できる。`Name`、`Type`、`Layer`、`Start Offset` と、表示内容・配置・演出の各グループをその場で編集する。種類に応じて必要な項目だけを表示する。Inspector・タイムラインの操作ラベルは英語とする。

既存のNodeObj／NodeObjFg由来のプロパティは、監修済みの元のInspector表示名をBlock側でも維持する。例：`Obj Pos X`、`Fade Type`、`Slide From X`、`Q Gain X`、`Base Name`。GainをAmplitudeへ変えるなど、独自の言い換えや省略はしない。内部のリファクタリングは可能だが、ユーザーから変更指示のないラベル・操作感・保存プロパティは維持する。

Inspector上部で種類を選び `+ Add Object` を押すと、新しいパネルが追加される。パネル右端の「×」でそのobjを削除する。タイムラインからの追加・削除も引き続き使える。タイムラインの行を選ぶと、BlockをInspectorに表示したまま対応するパネルを開く。Inspectorでパネルを開くとタイムラインの選択にも反映する。

各パネルの見出しをドラッグ＆ドロップするか、`↑` / `↓` でInspector内の表示順を変更できる。ドラッグ中は挿入位置を線で表示し、Inspectorの上下端に寄せると自動スクロールする。Escapeでキャンセルできる。見出しの通常クリックは従来どおり折りたたみ／展開に使う。この順序はBlockの `inspector_order` としてシーンに保存し、`objects` 配列・Layer・同じLayer同士の描画順・再生順・タイムラインの行順は変更しない。並べ替えは再生をリセットせず、折りたたみ状態を保持し、Undo/Redoに対応する。新規objは一覧末尾に追加し、削除しても残ったobjの表示順を保つ。

追加・削除とプロパティ編集はUndo／Redoに対応する。開始オフセットと演出時間の変更はタイムラインにも反映する。折りたたみ状態はエディタ内で保持し、コンテンツデータには保存しない。保存形式は従来と同じ `objects` 配列内の `NovelicaBlockEntry` で、既存シーンをそのまま編集できる。プラグインを無効にした場合はGodot標準の配列Inspectorに戻る。

各objの `Editor Visible` はエディタの配置確認用の表示チェック。初期値はオンで、オフにするとそのobjだけを配置プレビューで非表示にする。ただしメインテキストでは本文だけを非表示にし、ウィンドウと発話者名は表示したままにする。設定はシーンに保存され、Undo／Redoに対応する。エディタの `Play` とゲーム実行時はこのチェックに関係なく、`Start Offset` に従って表示・再生する。`Reset` で配置プレビューに戻すとチェックの状態を再適用する。タイムラインの行は残し、非表示中も設定を編集できる。

| 種類 | 主なInspector項目 |
| --- | --- |
| 一般 | `scene` に表示用PackedScene、`capture_size` に描画範囲を指定する。Control・Node2D・Node3Dなどのルートを使用できる。3D表示ではシーン内にカメラなど必要な表示構成を用意する |
| 画像 | `image` にTexture2Dを指定する。画像の自然サイズを使用する |
| サブテキスト | `text`、`font`、`font_size`、`font_color` を指定する |
| メインテキスト | 本文と `speaker`、`window_position`、`window_size`、必要に応じて `window_image` と `window_color` を指定する |
| キャラ | `character_id`、`base_name`、`expression_name`、`accessory_name`、`asset_root_path` を指定する |

各演出は `Fade`、`Slide`、`Quake` グループの `Enabled`（`fade_enabled`、`slide_enabled`、`quake_enabled`）で有効化する。メインテキストの `Fade` グループは本文と話者名・話者画像に共通で適用する。本文は一括表示で、タイプライター表示やページ送りは含まない。

各objの `Transform`、`Fade`、`Slide`、`Quake` の末尾と、Main Textの `Text Window` 末尾の `Window Fade` に `Copy` と `Paste` がある。5種類で1つのクリップボードを共有し、最後にコピーした設定だけを保持する。別のobjやBlockでも、同じ種類の欄だけで `Paste` が有効になる。Slideの後にFadeをコピーすると、Slideのコピーは消え、Fadeだけを貼り付けられる。コピー後は `Paste` にカーソルを合わせるとコピー元を確認できる。

- 各演出はEnabledを含む設定一式をコピーする。SlideはFromの開始値、補間、時間を含み、到着時のTransformは維持する。Transformは位置、拡大率、回転、水平・垂直反転だけを扱う。
- Main Textの本文FadeとWindow Fadeは異なる種類として扱う。Window Fadeを貼り付けてもウィンドウの外観・配置・話者は変わらない。
- 貼り付けは確認なしで即時反映する。Start Offset、Layer、他のグループ、Preview Fromのオン・オフはコピー対象外。1回のUndoでグループ全体が貼り付け前に戻る。同じ値の貼り付けは履歴を増やさない。

BlockのInspectorでSlideを開き、`Slide From X`、`Slide From Y`、`Slide From Scale`、`Slide From Rotation` のいずれかをドラッグまたは数値入力すると、そのobjだけが4つの開始値を組み合わせた姿勢になる。ドラッグ終了時や入力欄を離れたときにTransformの到着姿勢へ戻る。Main Textは本文だけが動く。

`Preview From` をオンにすると、操作を終えても開始姿勢を表示する。オフにするか、Slideまたはobjを折りたたむ、Inspectorから離れる、PlayまたはResetを行うと解除される。Blockの再生中は固定表示を使えない。再生後はResetで配置プレビューへ戻す。表示の切り替えは編集履歴・シーン・TXTに記録せず、Fromの数値編集は通常どおり保存する。

時間の通常の操作範囲は10秒までとし、数値入力では10秒を超えて指定できる。Fadeと背景トランジションの時間ラベルは `Fade Duration`、Slideは `Slide Duration`、Quakeは `Q Duration X`／`Q Duration Y` とする。Main Textの `Text Window` グループは、演出設定より後の一番下に表示する。

メインテキストの `Text Window` の `Position`／`Size` はウィンドウの固定配置を設定する。話者名の入力欄 `Speaker` は頻繁に編集するため、`Text` グループ内の本文のすぐ下に置く。描画上は発話者名がウィンドウに付属する。`Transform` と `Slide`／`Quake` は本文だけに適用する。位置0・拡大率1・回転0では従来と同じウィンドウ内配置になり、位置X／Yはその配置からの相対移動となる。移動量は他のobjと同じく `(テキスト領域サイズ × 拡大率 + Blockサイズ) × 位置パラメータ / 1000`。テキスト領域サイズは `window_size` を使用し、ウィンドウの外枠によるクリッピングは行わない。開始オフセットとlayerは本文・ウィンドウ・発話者名を含むobj全体に適用する。

InspectorとTimelineから新しいobjを追加するとき、Main TextはLayer 20、その他はLayer 0から上方向に空き番号を探す。既存のLayerは変更しない。Book内のMain Textでは、[Window NameとSet Current as Defaults](BookTextSync.md#デフォルトと詳細設定)で静的な設定を呼び出し・登録できる。

メインテキストのFadeは、次の2組を独立して設定する。

| 設定場所 | 対象と設定 |
| --- | --- |
| `Fade` | 本文・話者名・話者画像。`Enabled`／`Direction`／`Fade Type`／`Fade Duration` |
| `Text Window` | 本文・ウィンドウ・スピーカーの合成結果全体。`Fade Enabled`／`Direction`／`Fade Easing`／`Fade Duration` |

`Direction`で`Fade In`（0→1）と`Fade Out`（1→0）のどちらかを選ぶ。それぞれ有効／無効、方向、時間、補間を独立して設定でき、同じobjの開始オフセットから1回ずつ再生する。本文・話者名・話者画像には「本文Fade × ウィンドウFade」の不透明度を適用する。本文Fade Outでは本文と話者が一緒に消え、ウィンドウの背景だけが残る。ウィンドウFade Outでは全体が消える。ウィンドウFadeは初期値オフ。`Reset`では両方の透明度を1に戻し、Editor Visibleの設定を再適用する。タイムラインには本文の各演出とウィンドウFadeの最長時間を表示する。

メインテキストobjは1つのBlockに複数追加できる。各objが専用の本文・ウィンドウ・スピーカーとViewportを持ち、オフセット、layer、本文演出、ウィンドウFadeをそれぞれ独立して設定する。

本文の `Horizontal Alignment` は `Left`／`Center`／`Right` を選択する。Godotの `TextParagraph` で折り返した各行の幅を使って配置する。本文中の明示的な改行・空行は保持する。

Main Textの本文・話者名とSub Textは、`Font` が空なら同梱の `res://Resources/mplus-1c-regular.ttf` を使う。指定したフォントがあればそちらを優先する。各行のベースライン（文字を揃える基準線）と行送りは、そのフォントと文字サイズで決める。言語や記号の混在でGodotが一部の文字に別のフォントを使っても、同じ行の他の文字や次の行の基準線を動かさない。

フォント指定が空の作品は、従来と字形や折り返し位置が変わる場合がある。代替フォントの字形・幅は環境によって異なるため、対象言語の文字を収録したフォントを指定すると環境差を抑えられる。

`Speaker` グループには次の表示設定を置く。

| 項目 | 内容 |
| --- | --- |
| `Align to Text Start` | オンで本文1行目の開始位置にスピーカーの横位置を合わせる。揃えと保存された本文の最終配置を使用し、再生中のSlide／Quakeには追従しない。縦位置はウィンドウ内の固定位置を維持する。初期値はオフ |
| `Offset X` | 位置合わせ後に加える横方向のピクセル数。正数で右、負数で左。位置合わせオフ時は従来の固定位置に加える。初期値は0 |
| `Text Visible` | 話者名テキストの表示。初期値はオン。Editor Visibleとは異なり、再生中にも適用する |
| `Image` | スピーカー画像。初期値は空。話者名と同じ位置に画像の自然サイズで表示し、その上に話者名を重ねる |

`Text Window` の `Rect Visible` は色付き矩形の表示を切り替える（初期値オン）。`Image` は初期値が空で、指定時はウィンドウサイズに合わせて矩形の上へ重ねる。`Color` は矩形だけに適用し、画像は元の色・透明度で表示する。スピーカーとウィンドウはそれぞれ、画像のみ・テキスト／矩形のみ・両方の重ね表示に対応する。画像を非表示にする場合は画像指定を空にする。

一般objのシーンは指定した描画範囲でキャプチャする。シーン内部の配置を保持し、その合成結果へNOVELICAの演出を適用する。シーン独自のスクリプト・AnimationPlayerなどの動作内容は、表示用シーン側で構成する。

### Quakeの減衰と終了時刻

`Q Decay Enabled` は初期値オンで、従来どおり指数減衰する。オフではGainを保ったサイン波で揺れ、X／YそれぞれのDurationを最寄りのゼロ交差時刻へ丸めて終了する。Frequencyをfとすると、終了時刻は `round(Duration × 2 × f) / (2 × f)`。ちょうど中間の場合は後ろの時刻へ丸める。

例：Frequencyが2Hzなら0.25秒ごとにオフセット0を通る。Durationが0.61秒なら0.50秒、0.64秒なら0.75秒で停止する。XとYはそれぞれの終了時刻で止まり、両方が停止するとQuakeが終了する。短いDurationが0秒へ丸められた軸は揺れない。Frequencyが0なら変位は常に0とし、指定Durationを保持する。

減衰なしでは `Q Jitter` と `Q Jitter Amount` を編集不可にし、減衰をオフにするとJitterもオフにする。減衰ありのJitterは従来どおり更新ごとのランダム揺れで、Frequencyを使用しない。Timelineは、入力Durationを変更せず、丸めた実際の演出時間を表示区間へ反映する。丸め計算はNodeObjとBlockで同じ実装を使用する。

### 時刻とlayerの扱い

- オフセット入力は最も近い0.1秒へ丸め、負数は0秒とする。同時開始の判定には0.1秒の整数目盛を使用する。
- layerの小さいobjを奥、大きいobjを手前に配置する。同じlayerでは配列の後のobjを手前に表示する。負のlayerでもBgより前に表示する。
- バーの横移動で開始オフセットを編集する。各objのバーは最も長い演出を基準に開始・終端を表示する。演出間の[空白](#wait)はオレンジの帯で示す。
- 演出時間はInspectorで編集する。バーの右端をドラッグして演出時間を変更する機能や、再生位置のシークは含まない。
- 再生開始前のobjは非表示・処理停止とし、オフセットに達した更新で同時刻のobjをまとめて開始する。
- 設定変更時は再生をリセットし、配置のプレビューへ戻す。再生中の位置などは保存用の設定へ書き戻さない。
- `play()` を再度呼ぶと前の演出を停止し、保存された設定から再生し直す。終了時に自動で次のBlockへ移行する処理は持たない。

### 背景トランジション

BlockのBgグループで設定する。

| 項目 | 内容 |
| --- | --- |
| `bg_image` | 遷移先の背景 |
| `bg_mask` | 遷移順を指定する画像。未指定ならクロスフェードする |
| `bg_mask_channel` | `Luminance` は明暗、`Alpha` はアルファ値を使う。値が小さい部分から切り替わる |
| `Fade Duration`（`bg_duration`） | 遷移にかける秒数。0秒なら即時切り替え |
| `bg_softness` | マスクの境界をぼかす幅 |

Segment再生では、直前のBlockで表示したBgを遷移元として自動的に使う。遷移元を手動指定するプロパティは設けない。先頭Blockと単一Block再生は透明から開始する。同じTextureが続く場合は遷移と待ち時間を省く。Bg Imageを空にしたBlockでは、直前のBgから透明へ遷移する。

背景画像とマスクはBlockの表示範囲に合わせて描画する。配置プレビューでは遷移先を表示し、再生時に遷移元から切り替える。マテリアルはBlockごとに独立している。

旧シーンの`background_*`項目は読み込み時に`bg_*`へ変換し、次回保存では新しい名前だけを使う。旧遷移元設定は読み捨てる。TimelineのBgバーは指定されたFade Durationを表示し、同一Bgによって実際の遷移が省略される場合も設定値は保持する。

### 保存と関連ファイル

Blockの `objects` と背景設定をシーンに保存する。同じBlockシーンを複数配置した場合も、各インスタンスの設定と再生状態は独立させる。

### 表示ノードの生成と解放

Bookのツリーと全Blockの設定は編集可能なまま保持する。各再生範囲で選択・再生するBlockが決まった時点で、そのBlockの `Bg` と `Objects`、各objのSubViewportを生成する。これらはシーンやTXTに保存しない。非選択のBlockでは `get_object(index)` が `null` になるため、設定は `objects` を参照する。非選択中の変更も次回表示時に反映する。

停止・再生完了では現在の表示を残す。別のBlockへ移るときは直前のBgとキャラの設定を確保してから元の表示を解放する。通常の連続再生では切り替え処理の間だけキャラ素材の参照も残し、同じ画像の再読込を避ける。表情などの自動切り替え中に必要な旧ポーズは新しいBlock内に一時表示する。任意のBlockの選択やシークのために他のBlockの描画ノードを常駐させる必要はない。

| ファイル | 役割 |
| --- | --- |
| `Runtime/Godot/Block/Block.gd` | obj生成、layer配置、共通時計による再生、リセット |
| `Runtime/Godot/Block/BlockEntry.gd` | Block側に保存するobjごとの設定 |
| `Runtime/Godot/Block/MainTextObj.gd` | 本文専用のTransform、本文と話者の共通Fade、合成後のウィンドウFade |
| `Runtime/Godot/Block/Bg.gd` と `Bg.gdshader` | 背景マスクトランジション |
| `Runtime/Godot/Display/MainTextDisplay.gd` | 本文・発話者名・固定ウィンドウ |
| `Runtime/Godot/Display/DialogueText.gd` | 本文・話者名・Sub Textのフォント選択、行の配置と描画 |
| `addons/novelica_block/` | Godotエディタ用タイムラインとobjごとのInspectorパネル |

## 検証

Godot 4.6.1で、単一Blockの再生、0.1秒単位の同時開始、layer、1回だけの演出、再呼び出し、5種類のobj、設定の独立性、保存・再読み込みを検証済み。

```sh
godot --headless --path . --script tests/test_block.gd
godot --headless --path . --script tests/test_node_obj.gd
godot --path . --resolution 1920x1080 --script tests/test_block.gd
```

最後のコマンドではGPU描画を使用し、背景マスクの明暗・アルファ指定と一般objの3D描画も検証する。確認画像は `/tmp/novelica-block-mid.png` と `/tmp/novelica-block-full.png` に保存する。このmacOS環境では `godot` の実行ファイルは `/Applications/Godot.app/Contents/MacOS/Godot`。

`tests/editor_block_review.gd` は、隔離コピーに一時EditorPluginとして登録して使用するエディタ統合テスト。Inspectorパネルの生成、プロパティ編集、種類による項目切り替え、追加・削除、Undo／Redo、タイムライン選択との連動、数値編集とバーのドラッグの同期、layer変更、プレビューと保存を検証する。通常利用時のプラグインには登録していない。

macOSのCLIからエディタを起動した際に `p_name.is_empty()` のログを確認している。同じログは[Godot本体の既知の報告](https://github.com/godotengine/godot/issues/114631)にもある。エディタ統合テストは成功し、実行時の描画テストではこのログは発生していない。

### Blockの追加・コピー・ペースト・削除

BlockのInspector上部に `Add New Block`、`Copy`、`Paste`、`Delete` を配置する。

- `Add New Block` は現在のBlockの直後へ新しいIDのBlockを追加する。ボタン本体は常に `Objects Only`。右隣の ▾ からは[複製範囲](#複製範囲)を選んで追加できる。Blockがシーンルートのときはどちらも無効。
- `Copy`：obj全件、各種演出、Bg、Inspector内のobj順、Autoplayを含むBlock設定をエディタ内の専用クリップボードへ保存する。
- `Paste`：上書き確認で`Overwrite`を押すと設定全体を置換する。キャンセルでは変更しない。貼り付け先のBlock IDと配置順は維持する。
- `Delete` は確認画面で対象のパスを表示する。`Delete` でBlockを配下のobjごと削除し、残りを連番に振り直す。`Cancel` では変更しない。削除後は次のBlock、末尾なら前のBlock、最後の1件なら親Segmentを選択する。シーンルートでは削除ボタンは無効。

追加・ペースト・削除はUndo／Redoに対応する。obj設定は独立したコピーとし、画像・フォント等のアセットは共有する。実行中の状態やPlay／Reset Triggerはコピー対象外。クリップボードはエディタセッション内で共有し、別Blockや別シーンにも貼り付けられる。

`tests/editor_block_actions_review.gd`で追加位置、ID、設定の独立性、上書き確認、キャンセル、Undo／Redoと追加後のSegment再生を検証する。

### 複製範囲

`Add New Block` と `Add New Segment` で共通の選択肢を使う。Segmentでは全Blockを元の順序で複製し、それぞれに同じ選択を適用する。選択はその1回の追加にだけ有効。

| 引き継ぐ項目 | Objects Only（通常クリック） | Duplicate All |
| --- | --- | --- |
| 素材、本文、話者、ウィンドウ、各objの表示設定 | 維持 | 維持 |
| Transform、Layer、Inspectorの表示順 | 維持 | 維持 |
| Start Offset | 0秒 | 維持 |
| Fade、Slide、Quake、Window Fade | 無効化し、各設定値も初期化 | 維持 |
| Bg画像 | 維持 | 維持 |
| Bg遷移 | 0秒、マスクなし、チャンネルとSoftnessは初期値 | 維持 |
| UI Controls、Block末尾のWait | 命令なし、0秒 | 維持 |

Slideの到着時の位置・大きさ・回転・反転はどちらでも残る。`Objects Only` ではFromの値も初期化する。[キャラの自動切り替え](#キャラの自動切り替え)も含めて演出時間やWaitがない場合、Blockの所要時間は0秒で次のBlockに進む。静止したまま見せたい場合は [Wait](#wait) を設定する。

`Copy` と `Paste`、SectionやBookの一覧にある `Duplicate` は、従来どおり演出を含む全設定を扱う。

## Wait

Block内の間は、次のobjの `Start Offset` で調整する。基準はBlock開始からの経過秒数。例えば前の演出が0.5秒で終わり次の開始が1.5秒なら、間は1秒になる。進行中の演出はそのまま続く。

Block Timelineは、Bg・obj・UIの演出がどれも進行していない区間をオレンジの帯で示す。最初の演出までの空白も含み、バーのドラッグ中に更新する。帯は表示専用で再生時間や保存データには影響しない。General obj内の独自処理は判定対象外。

最後の表示を保つには、そのBlockの `Playback → Wait` を指定する。初期値は0秒。0.1秒単位で、スライダーは10秒まで、直接入力なら10秒を超えられる。正の値では全演出の終了後に指定秒数を加え、Timelineの末尾にオレンジの `Block Wait` 行を表示する。空のBlockは前のobjを引き継がない。
