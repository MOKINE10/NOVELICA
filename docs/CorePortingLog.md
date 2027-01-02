# 作品データの互換性

現行の編集データは `schema_version: 1` です。別の環境で作品を開くには、[保存一式](BookTextSync.md#保存一式)、参照素材、対応するGodot用Runtimeが必要です。初回の読込と保存には作品のコピーを使ってください。

## 一覧

| 対象 | 読込・再生の扱い |
| --- | --- |
| [起動スライドのSE](#起動スライドのse) | 各ページの任意の効果音。既存作品は無音のまま |
| [復帰時の画面比率](#復帰時の画面比率) | Playerが復帰時にも表示領域を再計算 |
| [動画と起動画像の比率](#動画と起動画像の比率) | 動画はStretch、起動画像はContainを既定に維持 |
| [帯の画像](#帯の画像) | Coverと白を既定とし、TileとRGBA乗算を追加 |
| [UIデータの書き出し](#uiデータの書き出し) | 画面・翻訳・作品別スタイルの収録を共通化 |
| [WebM動画](#webm動画) | VP9の読込、開始待ちと終了時の画像保持。拡張子省略はOGVのまま |
| [モバイル書き出し](#モバイル書き出し) | Androidの描画設定、iOSのPlayback、2種の書き出し設定を追加 |
| [BackendDemo](#backenddemo) | 任意実行のGodotサンプル。接続情報は保存しない |
| [指でのスクロール](#指でのスクロール) | 一覧をボタンの上からなぞって動かせる。選び終えると未入力の知らせが消える |
| [つかめる範囲](#つかめる範囲) | シークバーとスライダーを見た目より広く押せる。既存作品にも初期値が働く |
| [Androidの戻る操作](#androidの戻る操作) | Escと同じ働き。戻る先がないときだけ終了 |
| [ゲームデータの取得](#ゲームデータの取得) | 任意のRuntimeノード。既存作品では無効 |
| [不透明度](#不透明度) | オブジェクトとUIの部品に追加。100%は書かず、既存作品の表示は変わらない |
| [文字の縦の位置とSizingの保存](#文字の縦の位置とsizingの保存) | 縦の位置をスタイルに追加。既定は従来のまま。場面選びの `Fit Node` がシーンに残る |
| [部品どうしの値の受け渡し](#部品どうしの値の受け渡し) | つなぎに `from`、部品に `ValueText`、ボタンのない場面選びを追加。使わない作品のファイルと表示は変わらない |
| [縦に長い画面の絵](#縦に長い画面の絵) | Responsiveで、絵を拡大せず上下を広く見せる設定を追加。既定は従来の拡大 |
| [画面比率のプレビュー](#画面比率のプレビュー) | 画面の外を塗らず、枠線と赤字で示す。UIの部品も選んだ比率で並べる。エディタの表示のみ |
| [Inspectorの区切り線](#inspectorの区切り線) | エディタの表示のみ。保存・再生への影響なし |
| [ファイルの配置](#ファイルの配置) | Book.jsonが指定する相対パスから読み、保存時にSection名のTXTへ揃える |
| [識別子と設定](#識別子と設定) | IDとラベルを使って詳細設定を対応付ける |
| [素材とUI](#素材とui) | 組み込みの型とシーン参照を解決し、編集時のUI初期値を保存する |
| [選択状態の保存](#選択状態の保存) | 選択中のSegment、シークバーの位置、UIの一時的なIDを保存結果に含めない |
| [BlockDemoの表示素材](#blockdemoの表示素材) | Generalオブジェクトの保存済み参照をGodot側で解決する |
| [Controllerの入力パネル](#controllerの入力パネル) | Section移動後のページ表示と、数値演出・場面選択のプレビュー |
| [曲を止めるFunction](#曲を止めるfunction) | On StartとOn EndでBGMとAmbientの停止を指示し、移動先の音量を復元する |
| [Segmentの音声](#segmentの音声) | 操作と同期先をBook.jsonに保存し、継続音と待ち時間を再計算する |
| [Videoオブジェクト](#videoオブジェクト) | 動画素材から尺を取得し、Blockの進行と音声同期に反映する |
| [MP4の直接再生](#mp4の直接再生) | VideoでH.264・HEVCとAACを扱い、OGVの短縮記法を維持する |
| [入力待ちと分岐](#入力待ちと分岐) | Blockの表示を通してクリックを受け取り、確定したRouteに応じてシーク範囲を更新する |
| [入力部品と再入力](#入力部品と再入力) | Wait Inputの回答を変数に記録し、制限時間、再入力、Routeの選び直しを扱う |
| [再生速度と一時停止](#再生速度と一時停止) | 速度をBlock単位で反映し、声は高さを保って伸縮する。速度と停止の状態は保存しない |
| [移動時のBGM](#移動時のbgm) | シークやジャンプの先でも同じ曲なら、BGMとAmbientを途切れさせない |
| [停止中とロード時のBGM](#停止中とロード時のbgm) | 一時停止、画面、シークバーの操作、ロードの間もBGMとAmbientを流し続ける |
| [ループ範囲](#ループ範囲) | BGMとAmbientの途中だけを繰り返す |
| [変数と本文の記法](#変数と本文の記法) | 変数の型と初期値を保存し、本文の `{名前}` と `^{ }` を表示時に解釈する |
| [シークバーのプレビュー](#シークバーのプレビュー) | 行き先の画像、番号、章名を表示する。総数は表示しない |
| [文字の装飾](#文字の装飾) | 本文のタグとInspectorの設定で文字を装飾し、使った行だけ高さを広げる |
| [クリックで読み進めるモード](#クリックで読み進めるモード) | Segmentの最後でクリックを待ち、続きの文を同じウィンドウに書き足す。[待つ場所をSegmentの最後だけにした](#操作の単位をsegmentにする)のはv3.0.0-alpha.11 |
| [動画のスキップ](#動画のスキップ) | 動画ごとの設定か条件に従い、Blockを途中で終えて次へ進む |
| [読者の設定](#読者の設定) | 言語、再生速度、文字速度をBookの外で持つ。Auto Advanceは廃止 |
| [音量と演出の上書き](#音量と演出の上書き) | 種類ごとの音量と、演出の一時的な差し替えを設定に持つ。作品と時間は変えない |
| [ブックマークと変数の保存先](#ブックマークと変数の保存先) | 場面をIDで記録して途中から再開し、変数をブックマークかゲーム全体に保存する |
| [Bookをまたぐ変数](#bookをまたぐ変数) | 複数のBookで同じ値を使い、選べるBookを条件で決める |
| [素材の条件](#素材の条件) | キャラクターの素材の行を、変数の条件で選ぶ |
| [本文とUIを隠す](#本文とuiを隠す) | 絵だけを表示する。作品とブックマークには残さない |
| [右クリックの働き](#右クリックの働き) | 物語の途中の右クリックで、メニューを開くか、絵だけにするか、何もしないかを `Screens.json` に持つ |
| [書き出したゲームのMP4](#書き出したゲームのmp4) | 書き出したファイルの中の動画を取り出してから再生する |
| [アプリ形式の書き出し](#アプリ形式の書き出し) | エディタだけの機能への参照を除き、macOSのアプリで再生できるようにする |
| [Assetsへの集約](#assetsへの集約) | 作品の要素を `Assets` にまとめ、素材を `Assets` から見た場所で保存する。以前の書き方も読む |
| [ゲームの画面のデータ](#ゲームの画面のデータ) | タイトル、メニュー、ギャラリー、図鑑、ページなどの画面を `Screens.json` に持つ。物語から開くFunction |
| [UIのデータ](#uiのデータ) | 作品のUIを `UI.json`、見た目と並べ方を `Style.json` に持つ。UI.tscnだけの作品も読む |
| [シークバーの数字の位置](#シークバーの数字の位置) | 番号を画面の中央に大きく出す設定と、画像を左上に固定する設定を `UI.json` に持つ |
| [物語の中の部品](#物語の中の部品) | 窓、地図、フォーム、知らせと、ボタンの機能を `UI.json` に持つ。移植の基準を決めた |
| [フォームの場面選びと音、画面の翻訳](#フォームの場面選びと音画面の翻訳) | フォーム、音、見た目の設定を `UI.json`・`Style.json`・`Screens.json` に、画面の訳を `Assets/UI/Translations` に持つ |
| [立ち絵の先読みと書き出しの高速化](#立ち絵の先読みと書き出しの高速化) | 次に出る立ち絵を裏で読み込み、保存と再生前の確認を速くする。保存内容と再生結果は変えない |
| [題の長いフォームの大きさ](#題の長いフォームの大きさ) | ページを切り替えても、フォームが置いた大きさのままになるようにする。保存内容は変えない |
| [背景の合わせ方とA01で足りなかった設定](#背景の合わせ方とa01で足りなかった設定) | 背景の縦横比を保つ。Autoの途中のクリック待ち、窓の余白、音の区間、UIの文字の変数を加える |
| [画面の大きさと、部品の位置の基準](#画面の大きさと部品の位置の基準) | ゲーム全体の合わせ方と倍率を `Screens.json` に、並び順、位置の基準、重なりの順を `Style.json` に持つ |
| [画面の部品の自由な配置と、まとめて答える窓](#画面の部品の自由な配置とまとめて答える窓) | `Screens.json` の画面に部品を並べ、下の画面に重ねる。縁取り、現れ方、文末の印、`InputPanel` のページを加える |
| [話者名の大きさと、入力部品の細かな見た目](#話者名の大きさと入力部品の細かな見た目) | 話者名の大きさと本文との間、一覧の矢印、斜体の案内文、つまみの拡大、端末に合わせた最初の言語を加える |
| [NovelicaPlayerと部品の位置](#novelicaplayerと部品の位置) | 画面をノードで編集し、画面の大きさを選び、部品の位置を測る所と距離で書く。前の版の画面のシーンは作り直しが要る |
| [翻訳](#翻訳) | 言語ごとの訳をIDで保存し、表示するときだけ差し替える |
| [Groupの連番](#groupの連番) | SectionとRouteごとにGroupを採番し、TXTにはラベルを保存する |
| [SegmentからのGroup追加](#segmentからのgroup追加) | 同じSectionまたはRouteで選択中のSegmentの直後に分岐を挿入する |
| [UIの表示と入力の部品](#uiの表示と入力の部品) | どの部品も `is_shown` で表示し、入力の部品はWait Inputなしでも使える |
| [イベントとつなぎ](#イベントとつなぎ) | 部品のイベントから、部品の機能と変数の操作を呼ぶ。`UI.json` と `Screens.json` を2にし、1は読むときに置き換える |
| [保存の確認の廃止と、重なったID](#保存の確認の廃止と重なったid) | TXTのハッシュを持たず、後から操作した方で書き換える。同じIDは後の方に新しく付ける |
| [台詞の履歴](#台詞の履歴) | 読んだ台詞をIDで記録し、ブックマークの任意の項目 `log` に残す。部品 `Log` と、Main Textの `show_in_log` を加える |
| [キーとホイールの読み進め](#キーとホイールの読み進め) | Enter、Space、ホイールをクリックとして扱い、押している間は繰り返す。連打と押しっぱなしの間は文字送りをしない |
| [Inspectorの整理](#inspectorの整理) | 部品の設定を部品のInspectorに集め、呼び名を揃える。保存の形と再生は変わらない |
| [部品だけの見た目](#部品だけの見た目) | 部品に `changes` と、スタイルなしの `design: 0` を加える。使ったファイルの `ui_version` は3。`area` は読むときに置き換える |
| [見た目のInspector](#見た目のinspector) | スタイルの見た目をInspectorのLookで編集する。`Style.json` の形と再生は変わらない |
| [画像のつまみの大きさ](#画像のつまみの大きさ) | 画像のつまみの大きさを `Style.json` の `knob_image_size` で決める。省けばこれまでと同じ |
| [UIの復元](#uiの復元) | 復元中の変数更新を防ぎ、停止の理由とEventsの連鎖を追う。複製した音声の同期先は同じSegment内に保つ |
| [操作の単位をSegmentにする](#操作の単位をsegmentにする) | クリックで待つのはSegmentの最後だけにし、履歴、再開、続きの文もSegmentを単位にする。`[click]` は廃止 |
| [Functional SegmentとFade](#functional-segmentとfade) | 引数を渡して呼び出すSegmentを `Functional` に持ち、画面を絵や色で覆うFunctionを加える。使わない作品のファイルは変わらない |
| [回答を保存する設定](#回答を保存する設定) | Wait Inputの `ask_again` を、意味が逆の `save_answer` に改める。前の書き方も読む |
| [Wait For Clickの廃止](#wait-for-clickの廃止) | Blockの `wait_for_click` と、TXTの `[Wait]… [Click]true` をなくす。古いTXTはエラーで知らせる |
| [Groupの終了音声](#groupの終了音声) | BGMとAmbientのフェード完了まで最後の画面を保持する |
| [エディタの操作盤](#エディタの操作盤) | 再生時のUI操作と設定を作品から分離し、単独再生でもSection内を移動できるようにする |
| [再生結果](#再生結果) | 経路、順序、演出値、待ち時間、シーク後の状態を比較する |

## 動画と起動画像の比率

- Coreの保存処理、Godotの描画とInspectorが対象。schema 1の動画配置は[保存仕様](BookTextSync.md)、Screens.jsonの各slides要素は `picture_fit`（Contain省略、Cover指定）。旧作は従来の比率で再生する。
- 移植時はCoverを中央切抜き、Containを全体表示とする。動画の余白は透明か指定色で、演出前に合成する。起動画像は文字の領域を除く。再生時間は変えない。
- [検証記録](worklog/2027-01-01-media-fit.md)。Macで描画・保存読込を確認。iOSは未確認。

## 帯の画像

CoreのScreenFitでScreens.jsonのdisplayにbars_image_modeとbars_image_tintを追加。既定のCoverと不透明な白は保存時に省略する。旧版は新しいキーを受け付けない。GodotのPlayerとScreenFileで編集・復元し、ScreenViewで帯に描く。移植時は画面全体で共通の原点を使い、Tileなら画像を原寸で繰り返し、RGBA乗算後に単色の帯へ合成する。作品の進行や本文の表示域は変えない。保存と左右の描画を確認。iOSは未確認。

alpha.15まで、GodotのCompatibility描画（Androidとブラウザ）では、帯に色や画像を付けた作品で帯が出ると、ゲームの画面が消えていた。この描画方式は、画面全体を覆わないビューポートを映すたびに全体を消すため。Compatibilityでは、帯とゲームの絵を一つのビューポートにまとめて映す。保存形式とほかの描画方式は変更なし。[確認結果](worklog/2027-01-02-android-bars.md)

## ファイルの配置

`Scenario/<Section名>.txt` やIDを使ったファイル名もBook.jsonから参照できます。保存するとSection名のTXTがBook.jsonの隣に作られます。管理対象で内容に変更のない移行元だけを取り除きます。外部編集や未管理の同名ファイルを検出すると保存を中止します。

## 識別子と設定

Sectionの並べ替えや改名で再生経路は変わりません。Segmentの設定は所属Section内のID、Blockの詳細はBook内のIDで照合します。オブジェクト名を台本で変更すると、元の名前に結び付いた詳細設定は引き継がれません。[台本の記法](BookTextSync.md#txtの記法)を参照してください。

## 素材とUI

[Values](../Runtime/Godot/Text/Values.gd)はJSONの組み込み型を、[BookText](../Runtime/Godot/Text/BookText.gd)はUIシーンのスクリプト参照を、[GodotAssets](../Runtime/Godot/Text/GodotAssets.gd)は組み込みシーンのパスを解決します。独自スクリプト内のパスは自動修復されません。プレビュー中に保存しても、一時的なUIの表示や不透明度は初期値に反映されません。

## 選択状態の保存

- **保存**　Book内のSection、Segment、Blockの `visible` と `process_mode` はシーンに保存しません。読込時に先頭を選び直すため、以前の値も使われていませんでした。シークバーは値0、最大値1、ツールチップなしで保存します。テキストウィンドウに追従する設定なら、位置は作品内で最初に見つかる対象のウィンドウに合わせます。`UI.tscn` の素材IDは `ext_1`、`sub_2` のような連番です。
- **既存作品**　schema 1のまま読み込めます。再生も変わりません。対応後の最初の保存で、上の行を整理する差分が一度だけ出ます。再生前の未保存チェックは旧形式との違いを無視します。
- **移植**　変更はGodotのRuntimeとエディタだけで、Coreにはありません。別のRuntimeでは、保存された表示状態やシークバーの値に頼らず、読込時に先頭のSegmentとBlockを選んでください。
- **確認**　Godot 4.6.1のコピー上の[エディタテスト](../tests/editor_stable_save_review.gd)で、三つのサンプルの選択を変えて保存し、全ファイルが一致することを確認しました。保存中もプレビューの画面と選択は保たれます。「ハロースウ」を含む三作品は、エディタを起動し直しても一致しました。画面付きのエディタでの目視は未確認です。

## BlockDemoの表示素材

BlockDemoのGeneralオブジェクトは [GeneralSample.tscn](../Examples/GeneralSample.tscn) を使います。Godotの台本・JSON読込時には、`res://Scenes/Display/GeneralSample.tscn` と 以前の `res://Resources/Assets/GeneralSample.tscn` もこの素材に解決します。書き出しはschema 1の参照を維持します。Coreの再生規則や演出時間に変更はありません。

[素材のテスト](../tests/test_godot_assets.gd)と[Blockの描画テスト](../tests/test_block.gd)で参照先と表示を確認しています。独自シーンから旧パスを直接指定している場合は参照先を更新してください。他のRuntimeでの表示には対応する素材の割り当てが必要です。

## Controllerの入力パネル

GodotのUILayerは再生用のInput Panelを開くときに現在ページを再表示します。Gaugeは再生用の写しで数値を動かし、Scene Pickerはページ表示時に候補を取得します。他環境でも編集データから独立した表示を使い、Controllerのスライダーと順位を実際の回答に接続します。ボタンのTextが空欄なら操作欄と回答候補にButtonを表示します。Core、保存形式、既存の作品データとゲームの操作は変わりません。[確認結果と未確認事項](worklog/2026-12-30-controller-survey.md)。

## 曲を止めるFunction

- CoreのFunctionsが BGM Stop と Ambient Stop を順に発行し、SegmentPlaybackは任意の真偽値 `wait_for_completion` が有効なときだけ、対象の残りフェード時間と音源の残り時間の短い方を待ちます。移植時は一時停止中にも残り時間を再確認し、シーク計算でも同じ時間を進めます。指定のない旧データは待ちません。追加キーを持つデータは旧版では読めません。AudioStateは通常のStopを使い、Functionで始めたフェードだけをFunctionの経過秒でも進めます。
- GodotのAudioSessionは同じプレイヤーに音量を反映します。移植時は呼び出し先の経過を二重に加算せず、選択されたRouteのOn Start前と最初のBlockの音声状態を区別します。シーク時はFadeとWait Timerの指定時間を反映し、未知の入力待ち時間は加えません。
- InspectorとBook.jsonの既存のFunction配列に `action`、`fade_duration`、`fade_curve` を保存します。新しい操作を使った作品は旧版では読めません。既存作品の変換は不要です。ブックマークの形式は維持し、Section入口で進行中の曲には再生状態の `function_stop` が付く場合があります。
- [検証記録](worklog/2026-12-30-music-stop-functions.md)に自動テスト、エディタ確認と聴感確認の範囲を記載しました。

## Segmentの音声

- **保存**　schema 1の `Book.json` 内で `sections[].segments[Segment ID].audio_controls` に[操作](Audio.md)を配列で保存します。`asset` は `Audio/Chime.wav` のような[`Assets`から見た場所](#assetsへの集約)、`block_id` は同期先ID、空文字はSegment基準です。音量は1.0が100%です。操作が空なら項目を省き、従来作品のTXT、ハッシュ、再生時間を維持します。音声を設定した作品の読込には対応版と参照音源が必要です。
- **Core**　[AudioPlan](../Core/Audio/AudioPlan.gd)と[AudioState](../Core/Audio/AudioState.gd)が操作順、音量、ループ位置、停止、完了待ち、各Segmentの開始状態を計算します。VoiceとSEはSegment末尾で終了します。操作に設定した完了待ちだけがBlockを延長します。
- **移植**　[Godot側](../Runtime/Godot/Audio/)は音源長と実効演出時間を渡し、出力と停止を担当します。別環境でも連続再生時は同じ音源を維持し、シーク時は曲中位置とフェード途中の音量を復元します。Inspectorと時間軸は同じ配列を更新し、Segment複製時には同期先IDを対応付けます。
- **確認**　[Core](../tests/test_core_audio.gd)、[Godot再生](../tests/test_audio.gd)、[エディタ](../tests/editor_audio_review.gd)で同時再生、フェード、待機、頭出し、コピー、Undo、シーンとBook.jsonの往復を確認しました。既存のBookDemoとSuKawaiiの保存互換性も確認しました。長尺作品での実時間のずれ、音源の聴感、他環境への書き出しは未確認です。

## Videoオブジェクト

- **保存**　schema 1のTXTに `[Type]Video`、`[Video]`、任意の `[Mute]true` を追加しました。シーンとBlocks.jsonには素材参照と消音設定を保存し、Durationは素材から求めます。既存のオブジェクトに動画用の設定を書き足しません。動画を使う作品には対応版と動画ファイルが必要です。
- **Coreと移植**　[ObjectEffects](../Core/Effects/ObjectEffects.gd)が動画と演出の尺、再生位置、終了を決めます。別のRuntimeでも素材の再生時間を秒で渡し、Start Offset、停止、頭出し、最終フレーム保持を[Godot側の実装](../Runtime/Godot/Display/VideoDisplay.gd)と合わせます。動画が長い場合は次のBlockやそこに同期する音声の開始も遅くなります。
- **編集と確認**　[再生テスト](../tests/test_video.gd)と[エディタ検証](../tests/editor_video_review.gd)で追加、動画の選択、Undo／Redo、Duration、画面サイズ、Fade、Wait、Block切り替え、シーンとTXTの往復を確認しました。Godot 4.6.1の実画面で先頭・途中・最終フレーム、Reset、キャラクターとの重なりを確認し、別の音声付き動画でゲーム実行時の出力と消音を確認しました。長尺・高解像度の動画や他環境への書き出しは未確認です。

## MP4の直接再生

- **実装**　[Native Video v0.4.1](https://github.com/claytercek/godot-native-video/releases/tag/v0.4.1) のデスクトップ向け公式配布物を `addons/native_video/` に同梱しました。配布ZIPのSHA-256は `667c2b594aa2e60388f7c71db10ec37519ec4043032590762e2c65c3c24ec6e9` です。[Inspector](../addons/novelica_block/AssetPicker.gd)は登録済みのOGVとMP4を表示し、選択時に動画の長さを確認します。[VideoDisplay](../Runtime/Godot/Display/VideoDisplay.gd)はネイティブ再生時の先頭と最終フレームを描画します。
- **保存と移植**　schema 1とCoreの時刻計算は共通です。MP4は `[Video]MotionAudio.mp4` のように拡張子まで指定します。拡張子を省略した既存の短い素材名は引き続きOGVに解決します。別環境でも動画ファイルをデコーダーから読み取れる場所に配置し、再生位置、消音、停止中の画像を復元してください。書き出したゲームでの扱いは[書き出したゲームのMP4](#書き出したゲームのmp4)を参照してください。
- **確認**　macOSのApple M1、Godot 4.6.1、Forward+とMetalでH.264＋AACの動画を使い、選択、Undo／Redo、Duration、プレビュー、Reset、シーンとTXTの再読込を確認しました。ゲーム実行時にはHEVC Main＋AACも再生し、両形式の音声出力とMuteを確認しました。OGVの既存テストも通過しました。Windows、Linux、Web、配布ビルド、長尺・高解像度、HEVC Main10は未検証です。
- **再検証**　インポート済みのプロジェクトコピーで `godot --path . --script tests/test_video.gd -- --mp4` を実行します。`--mp4` を省くとOGVを使います。[エディタ検証](../tests/editor_video_review.gd)も同じ引数で素材を切り替えます。

## 入力待ちと分岐

- **クリックの扱い**　Godotの[NodeObj](../Runtime/Godot/Obj/NodeObj.gd)はBlock管理下のときだけマウス入力を通します。ほかのRuntimeでも本文や立ち絵の描画面はクリックを消費せず、ボタンやシークバーが使用しなかった入力をSegmentの **Wait Click** に渡します。既存の保存形式、単独のNodeObj、待ちのない作品の進行は変わりません。
- **実演確認**　Godot 4.6.1のコピー上で[放課後スキップ](Interaction.md#サンプル放課後スキップを再生する)の本文クリック、両ボタン、シーク制限、巻き戻し後の経路維持、再選択、合流、TXTの再読込を確認しました。音声はミックス出力と再生状態を確認し、実機スピーカーでの音量バランスは未確認です。

- **保存**　schema 1の[Section TXT](BookTextSync.md#分岐とfunctionの保存)にGroup、Routeと閉じタグを追加し、Book.jsonのSegmentごとに空でない `on_start`、`on_end` を保存します。既存の分岐なし作品に追加記述は不要です。新記法を使った作品は対応版で開いてください。
- **Core**　[Interaction](../Core/Interaction/)が式の評価、実行済みの位置、待ち時間、条件順、ジャンプの経路、仮の長さを管理します。未確定区間を通常のシークから除外し、選択したRouteだけで後続の演出を計算します。合流で初期状態に戻し、選択と変数は維持します。
- **移植**　[Godot](../Runtime/Godot/Book/)はツリーを開始・終了の列に変換し、UI入力、メッセージ、描画と音声を接続します。別のRuntimeでも[操作仕様](Interaction.md)の式の範囲、入力の消費、ジャンプ優先と代替先、確定済み経路とシーク区間の対応を揃えます。Inspectorの複製時は新しいIDへ内部の参照を張り替えます。
- **確認**　[再生](../tests/test_interaction.gd)でクリック、ボタン、条件待ち、通知、入れ子、シーク拒否、ジャンプと代替先、合流時のUI・音声、保存往復を検証しました。[エディタ](../tests/editor_interaction_review.gd)ではGodot 4.6.1のコピー上でGroupの追加、Undo／Redo、入れ子の選択、保存、再読込、入力待ちの解除を確認しました。モバイルのタッチ実機と大規模な分岐の性能は未確認です。

## 入力部品と再入力

- **保存**　schema 1の `on_start`、`on_end` に `{"action":"Wait Input","input":"Choice","variable":"answer","save_answer":true,"time_limit":0.0,"timeout_value":""}` を追加しました。`input` はUILayerのRootからのパスです。後ろの三つは省略でき、上の値になります。部品の内容と配置はUI.tscnの[各ノード](../Runtime/Godot/UI/Kit/)が持ちます。既存作品に追加記述は不要で、再生も変わりません。Wait Inputを使った作品は対応版で開いてください。
- **サンプル**　「放課後スキップ」の `decided` による待機と手書きの選択ボタンをWait Inputに置き換えました。台本と分岐条件は同じです。巻き戻すと選び直せるようになりました。
- **Core**　[Functions](../Core/Interaction/Functions.gd)が入力待ち、制限時間、回答の記録と再利用を決めます。記録の鍵はSegment ID、On Start／On End、順番です。回答が変わると `reroute` を返し、[Routes](../Core/Interaction/Routes.gd)がそのSegmentより後ろのGroupを未確定に戻します。[InputRules](../Core/Interaction/InputRules.gd)が書式、値の型、全角数字の変換、複数トグルの変数名を、[Press](../Core/Interaction/Press.gd)が長押しと連打の進み具合を扱います。
- **移植**　別のRuntimeでは、入力待ちの間だけ部品を表示し、値を `submit` に渡します。受け付けるのは真偽値、数値、文字列と、それらを名前付きでまとめた辞書です。毎フレームの更新前に途中の値を `draft` に入れ、`time_left()` で残り時間を描画します。回答の辞書はBookの再生ごとに一つ用意し、最初から再生するときに空にします。`reroute` を受けたら経路、シーク区間、音声の計画を更新し、ほかのSectionの選択も初期化してから処理を続けます。Godotでは[InputControl](../Runtime/Godot/UI/Kit/InputControl.gd)を継承すると、独自の部品もWait Inputから選べます。
- **確認**　Godot 4.6.1のコピー上で[選択肢と再入力](../tests/test_choice.gd)、[全部品](../tests/test_input_kit.gd)、[エディタ](../tests/editor_choice_review.gd)での追加、Undo／Redo、保存、プレビューを確認しました。実画面では二つのサンプルを通し、マウスでの選択、ドラッグ、長押し、連打、キー入力、時間切れ、巻き戻しと選び直しを確認しました。MP4とBGM・環境音を再生した状態でも、選び直しの前後でミックス出力が続きました。日本語入力の変換中の操作、タッチ、画面キーボード、ゲームパッドの実機、スピーカーでの聴感は未確認です。

## 再生速度と一時停止

- **保存**　形式の変更はありません。速度は[読者の設定](#読者の設定)が持ち、速度と一時停止は再生中だけの状態で、作品には保存しません。操作部品の内容と配置はUI.tscnの各ノードが持ちます。部品を置いた作品は対応版で開いてください。
- **既存作品**　「ふつう」の速度では、時間配分、音の位置、停止の時期は以前と同じです。操作部品は[テンプレート](../Templates/Book.tscn)にだけ追加し、既存の作品には加えていません。
- **Core**　[PlaybackSpeed](../Core/Book/PlaybackSpeed.gd)が7段階を、[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が作品の時間と現実の時間の変換を、[AudioState](../Core/Audio/AudioState.gd)がトラックごとの進み方を決めます。[TimeStretch](../Core/Audio/TimeStretch.gd)が声を伸縮し、[Routes](../Core/Interaction/Routes.gd)の `following` が次に来る可能性のあるSegmentを返します。詳細は[Segmentの時間配分](core/CoreSegment.md#再生速度)を参照してください。
- **移植**　別のRuntimeでは、Blockを開始する前に `next_rate` を渡し、動画を含むBlockに `fixed_speed` を付けます。声は音源を数値の配列に展開して `TimeStretch` に渡し、結果を普通の音声として等速で鳴らします。計算は描画と別のスレッドで先に済ませてください。Godotでは[VoiceCache](../Runtime/Godot/Audio/VoiceCache.gd)が担います。声を鳴らす時刻に間に合わなければ、できるまで作品の時間を止めてください。一時停止では、時間を進めず、[BGMとAmbient以外の音](#停止中とロード時のbgm)、動画、素材側のアニメーション、入力をまとめて止めます。
- **確認**　Godot 4.6.1のコピー上で[速度の計算と声の伸縮](../tests/test_core_speed.gd)、[再生と一時停止](../tests/test_playback_controls.gd)を確認しました。実画面ではPlaybackDemoを3段階の速度で通し、尺が設定どおりで動画のBlockだけ等速になること、録音した声の高さのずれが中央値で最大2セントであることを測りました。声の用意がない状態からの開始では、進行が待ってから同じ音で始まりました。一時停止中は画面が変わらず無音で、OGVとMP4のどちらも同じ位置から再開しました。macOS以外のOS、スマートフォン、Webでの動作と計算時間、タッチとゲームパッド、実際の収録音声を作品に入れたときの聴感は未確認です。

## 移動時のBGM

- **保存**　形式の変更はありません。
- **既存作品**　Book再生中のシークとジャンプの動作が変わります。以前は音をすべて止め、移動先の計画上の曲中位置から鳴らし直していました。今は同じ曲が続くため、移動後の曲中位置は通しで再生した場合と一致しません。移動しない再生と、別の曲や無音への移動は変わりません。Section単体の再生での移動は、以前どおり鳴らし直します。
- **移植**　規則は[AudioState](../Core/Audio/AudioState.gd)の `carry` と `adopt` にあります。別のRuntimeでは、移動の前に `carry` を呼んでVoiceとSEだけを止め、移動先の計画が決まったら `adopt` で外れた曲を止めます。識別番号が同じトラックの再生は作り直さないでください。詳細は[音声の仕様](Audio.md#再生と頭出し)を参照してください。
- **確認**　Godot 4.6.1のコピー上で[Core](../tests/test_core_audio.gd)と[再生](../tests/test_audio.gd)のテストを更新しました。PlaybackDemoでやり直し、前後の移動、シーク、速度変更を続けて行ったBGMの録音が、移動しない再生の録音と完全に一致しました。スピーカーでの聴感は未確認です。

## 停止中とロード時のBGM

- **保存**　形式の変更はありません。
- **既存作品**　一時停止とシークバーのドラッグの間、以前はすべての音が止まりました。今はBGMとAmbientだけが流れ続けます。以前の動作には `book.music_paused = true` で戻せます。停止しない再生は変わりません。Groupを抜けるときのフェードアウトも変わりません。
- **Core**　[AudioState](../Core/Audio/AudioState.gd)の `play_on(delta)` が、作品の時間を進めずにBGMとAmbientの位置、ループ、進行中のフェードだけを進めます。`adopt(plan, time)` と `enter(plan, time)` は、Segmentの途中から始めるとき、その時点で鳴る曲と比べて残すかを決めます。
- **移植**　別のRuntimeでは、停止中にVoiceとSEだけを止め、毎フレーム `play_on` を呼んでください。ブックマークの読み込みでは、シークと同じく `carry` を呼んでから止めます。
- **確認**　Godot 4.6.1のコピー上で[Core](../tests/test_core_bookmark.gd)、[一時停止とシークバー](../tests/test_playback_controls.gd)、[画面とロード](../tests/test_game.gd)を確認しました。変更前の版とは、4作品の再生の記録と保存内容が一致しました。実際のゲーム画面では、BookmarkDemoの一時停止、メニュー、コンフィグ、シークバー、ロードで、BGMが同じ再生のまま続きました。スピーカーでの聴感、macOS以外の環境は未確認です。

## ループ範囲

- **保存**　BGMとAmbientのPlayに `loop_start` と `loop_end`（秒、0は末尾）を追加しました。`schema_version` は1のままで、値のない既存作品は開いて保存しても変わりません。この版で追加または音源を選び直したPlayは値を保存するため、v3.0.0-alpha.3以前では未知の項目として読み込めません。
- **既存作品**　影響はありません。Loopは以前から標準でオンで、範囲がなければファイル全体を繰り返します。
- **移植**　位置の計算は[AudioState](../Core/Audio/AudioState.gd)が担います。別のRuntimeでは、先頭からループ終点まで鳴らし、始点へ戻る設定を再生機能に渡してください。GodotのOggとMP3には終点の設定がないため、1拍の長さを終点に合わせた `bpm` と `beat_count` で代用しています。
- **確認**　Godot 4.6.1のコピー上でWAV、Ogg、MP3を録音し、1.2秒から3.456秒の範囲が2.256秒周期で繰り返すことを測りました。Inspectorの編集、Undo、Book.jsonの往復も確認しました。実際の楽曲でのつなぎ目の聴感は未確認です。

## 変数と本文の記法

- **保存**　変数の一覧を保存する `Variables.yaml` と、Update Variableの `operation` と `run_again` を追加しました。`schema_version` は1のままです。一覧のSave Inは後の変更で加えたもので、[ブックマークと変数の保存先](#ブックマークと変数の保存先)に記します。一覧が空ならファイルを作らず、Update Variableに項目がなければSetと、毎回の計算として扱います。どちらかを使った作品は対応版で開いてください。Update Variableは、v3.0.0-alpha.3までのSet Variableを改名したものです。以前の `"action": "Set Variable"` も同じ動作で読み込み、その項目を編集するまで保存内容を変えません。別のRuntimeでも両方の名前を受け付けてください。変数の値と計算の記録は作品に保存しません。v3.0.0-alpha.3以前は `Variables.yaml` を読まずに作品を開くため、一覧がない状態になります。
- **既存作品**　再生結果と保存内容は変わりません。例外は、本文、話者名、Sub Textに `^{…}` か、値のある変数と同じ名前の `{…}` を文字として書いていた場合です。先頭に `\` を付けると元の表示に戻ります。式では、`min(` のように[関数名](Variables.md#条件と計算式)の直後に括弧がある場合だけ関数になります。
- **Core**　[Variables](../Core/Interaction/Variables.gd)が型、初期値、四則の更新、変更の検出、保存用の辞書を、[InlineText](../Core/Text/InlineText.gd)が本文の解釈を、[VariableFile](../Core/Text/VariableFile.gd)が `Variables.yaml` の読み書きを担います。[Functions](../Core/Interaction/Functions.gd)は計算結果を回答と同じ辞書に `result:` で始まる鍵で記録します。
- **移植**　別のRuntimeでは、本文を翻訳した後に `InlineText.parse` へ渡し、返された `{"text","sup"}` の並びを描画します。上付きの大きさと高さは[TextLayout](../Core/Layout/TextLayout.gd)の値を使い、行の基準線は動かさないでください。最初からの再生では `begin(true)` でBookmarkの変数を戻し、シークでは `begin()` で足りない値だけを補います。`VariableFile.write` には前回のファイルの内容も渡すと、コメントと空行を保てます。作品側のジャンプでは `Functions.repeat_results(answers, true)`、利用者による移動では `false` を渡すと、繰り返しと巻き戻しを区別できます。
- **確認**　Godot 4.6.1のコピー上で[計算と記法](../tests/test_core_variables.gd)、[再生、保存、ゲームとの連携](../tests/test_variables.gd)、[Variables.yaml](../tests/test_core_variable_file.gd)、[Inspectorと外部編集の読み込み](../tests/editor_variables_review.gd)を確認しました。変更前の版と、4作品の再生の記録と保存内容、台詞の出た画面121枚の画素が一致しました。実際のエディタ画面では、一覧、Update Variableの項目、本文の表示を確認しました。macOS以外の環境、M+以外のフォントでの上付き文字の見え方は未確認です。

## シークバーのプレビュー

- **保存**　Segmentの `chapter`、`seek_label`、`seek_preview`、`seek_image` は、初期値と違うときだけBook.jsonのSegmentの設定に入ります。これらを使った作品は、v3.0.0-alpha.3以前では未知の項目として読み込みに失敗します。使わない作品の保存内容は、シークバーのツールチップを除いて変わりません。
- **既存作品**　シークバーの操作中に、プレビューが出るようになります。総数の入ったツールチップ（`Segment 3 / 10`）は廃止しました。古いシーンに残った文字も、実行時に消します。再生の進行、演出、音は変わりません。
- **Core**　[SeekPreview](../Core/UI/SeekPreview.gd)が、行き先の番号、文字、章名、画像の種類、表示位置を決めます。画像はSegmentの番号で示します。
- **移植**　別のRuntimeでは、行き先のSegmentの最初のBlockを、再生せずに小さく描いて表示します。Godotの[SeekPictures](../Runtime/Godot/UI/SeekPictures.gd)は、別の描画領域に1枚ずつ描き、結果を128枚まで覚えます。言語、変数、装飾の登録が変わると描き直します。動画と独自シーンは動き出すため除きます。立ち絵は別スレッドで読み込みます。
- **確認**　Godot 4.6.1のコピー上で[計算](../tests/test_core_seek_preview.gd)、[表示、操作、保存](../tests/test_seek_preview.gd)、[Inspector](../tests/editor_seek_preview_review.gd)を確認しました。M1のMacの実画面では、81 Segmentを毎フレーム動かしたときの最長フレームが約9ミリ秒でした。ハロースウでは画像が出るまで約0.1〜0.3秒、描画中の最長フレームが約28ミリ秒でした。変更前の版とは、4作品の再生の記録が一致しました。タッチ端末の実機、macOS以外の環境は未確認です。

## 文字の装飾

- **保存**　装飾のタグは本文の一部としてTXTに入ります。文章全体の設定（`bold`、`italic`、`edge`、`edge_color`、`edge_size`、`shadow`、`shadow_color`、`shadow_offset`、`line_spacing`、`letter_spacing`、`ruby_size`）は、初期値と違う項目だけBlocks.jsonまたはWindows.jsonに入ります。Bookの `text_colors`、`text_fonts`、`text_images` は、登録があるときだけBook.jsonに入ります。これらを使った作品は、v3.0.0-alpha.3以前では未知の項目として読み込みに失敗します。
- **既存作品**　使わない作品の再生、保存内容、表示は変わりません。例外は、本文に `[b]…[/b]` や `[red]…[/red]`、`_{2}` のような、新しい記法と同じ文字列がある場合です。これまではそのまま表示していましたが、装飾になります。閉じていないタグや一覧にない名前は、これまでどおり文字として表示します。
- **短い書き方**　行の先頭がタグの台詞も本文として読みます。これまではエラーになった行です。
- **Core**　[InlineText](../Core/Text/InlineText.gd)が本文を、文字と装飾の組に分けます。色、フォント、画像は名前のまま返します。行の高さ、ルビの字間、改行したときの読みの分け方は[TextLayout](../Core/Layout/TextLayout.gd)が決めます。
- **移植**　別のRuntimeでは、Coreの組を順に組版し、`line_room` の分だけ行の上下を広げます。描く順は、影、縁取り、文字です。Godotでは[DialogueText](../Runtime/Godot/Display/DialogueText.gd)が担い、装飾のない文は以前と同じ経路で描きます。Godotの縁取りの値は、見た目の太さの4倍です。
- **確認**　Godot 4.6.1のコピー上で[記法と配置](../tests/test_core_decoration.gd)、[表示と保存](../tests/test_decoration.gd)、[Inspector](../tests/editor_decoration_review.gd)を確認しました。変更前の版とは、4作品の再生の記録、保存内容、台詞の出た画面121枚の画素が一致しました。すべての装飾を実際のゲーム画面で、ボタンと一覧を実際のエディタで確認しました。macOS以外の環境、同梱のM+以外のフォント、右から左に書く文字は未確認です。

## クリックで読み進めるモード

- **保存**　Segmentの `advance_mode` は、`Click` のときだけBook.jsonに入ります。Main Textの `typewriter` と `text_speed` は、初期値と違うときだけBlocks.jsonまたはWindows.jsonに、`append` はTXTの `[Append]` に入ります。これらを使った作品は、v3.0.0-alpha.3以前では未知の項目として読み込みに失敗します。
- **既存作品**　使わない作品の再生と表示は変わりません。例外は、本文に `[speed=50%]…[/speed]`、`[nowait]…[/nowait]` と同じ文字列がある場合です。タグとして扱うため表示されなくなります。
- **Core**　[Typing](../Core/Text/Typing.gd)が各文字の出る時刻を、[Reading](../Core/Text/Reading.gd)が出した文字数を決めます。[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が待ち時間を、[AudioState](../Core/Audio/AudioState.gd)が待つ間と進んだ後の音を扱います。詳細は[Segmentの時間配分](core/CoreSegment.md#クリックで読み進める)を参照してください。
- **移植**　別のRuntimeでは、全文を先に組版し、出ていない文字を描かずに場所だけ空けてください。文字数は、画像と改行を1つと数えます。続きの文は、前の文と合わせて一つの文として組みます。尺は、元の文、変数の初期値、作者の文字速度から計算し、訳文は同じ時間に収めます。Godotでは[DialogueText](../Runtime/Godot/Display/DialogueText.gd)が描画を担います。タッチがマウスの操作としても届く環境では、1回のタップを二重に数えないでください。
- **確認**　Godot 4.6.1のコピー上で[計算](../tests/test_core_reading.gd)、[再生と保存](../tests/test_click_reading.gd)、[エディタ](../tests/editor_click_review.gd)を確認しました。変更前の版とは、4作品の再生の記録と、台詞の画面121枚の画素が一致しました。実際のゲーム画面で、装飾のある文の文字送り、クリック待ち、追記を、実際のエディタでTimelineとClickボタンを確認しました。声を付けた作品での聴感、タッチ端末の実機、macOS以外の環境、右から左に書く文字は未確認です。

## 動画のスキップ

- **保存**　動画の `skip` と `skip_condition` は、TXTの `[Skip]` に入ります。Offなら何も書きません。使った作品は、v3.0.0-alpha.3以前では未知のタグとして読み込みに失敗します。
- **既存作品**　初期値はOffで、再生、保存内容、表示は変わりません。
- **Core**　[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が飛ばせるかの判定とBlockの切り上げを、[AudioState](../Core/Audio/AudioState.gd)が止める音を決めます。詳細は[Segmentの時間配分](core/CoreSegment.md#動画を飛ばす)を参照してください。
- **移植**　別のRuntimeでは、UIが使わなかったクリックで `skip()` を呼び、`cut_from` を音声に渡します。動画の映像と音声は、Blockを終えるときに解放して止めます。Godotでは[Segment](../Runtime/Godot/Book/Segment.gd)が入力を受け取ります。
- **確認**　Godot 4.6.1のコピー上で[計算](../tests/test_core_skip.gd)、[再生と保存](../tests/test_video_skip.gd)、[エディタ](../tests/editor_skip_review.gd)を確認しました。変更前の版とは、4作品の再生の記録と保存内容が一致しました。実際のゲーム画面で音声付きMP4とOGVを途中で飛ばし、エディタでInspectorとSkipボタンを確認しました。1分を超える動画、飛ばした瞬間の聴感、タッチ端末の実機、macOS以外の環境は未確認です。

## 読者の設定

- **保存**　BookとSectionの `auto_advance` を廃止しました。旧作品のBook.jsonに残る行は読み飛ばし、次に保存したときに消えます。行が残っていても保存し直す必要はありません。この版で保存した作品をv3.0.0-alpha.3以前で開くと、以前の初期値のオンになります。設定の初期値はproject.godotの `novelica/settings/` に入ります。
- **既存作品**　Auto Advanceがオンの作品の再生は変わりません。オフにしていた作品は自動で進むようになります。待たせる場面は、Segmentの `Click` かOn Endの `Wait Click` で指定してください。
- **スクリプト**　`book.language`、`book.speed_level` とそのシグナルは `NovelicaSettings.shared()` に移りました。`Book.next_section()`、`Section.next_segment()`、`next_trigger` はなくなりました。移動ボタンが使う `Book.next_segment()` は残ります。
- **移植**　別のRuntimeでも、設定は作品全体で一つにし、Bookのない画面から変えられるようにします。文字速度の範囲は[TextSpeed](../Core/Text/TextSpeed.gd)が決めます。Godotでは[PlayerSettings](../Runtime/Godot/Settings/PlayerSettings.gd)が担います。
- **確認**　上のモードと同じテストで、初期値、変更の反映、Bookのない画面のスライダー、旧形式の読み込みを確認しました。設定の保存は次の項目で加えました。

## 音量と演出の上書き

- **保存**　作品の形式は変わりません。設定は `user://novelica/settings.json` に、初期値と違う項目だけを書きます。音量の初期値はproject.godotの `novelica/settings/volume_*` に入ります。
- **既存作品**　初期値では、再生結果と音量は変わりません。音声は `Master` に直接ではなく、`NOVELICA_BGM` などのバスを通ります。自作のスクリプトがバスの番号を決め打ちしている場合は、名前で探してください。
- **Core**　[Overrides](../Core/Block/Overrides.gd)が、上書きできる項目、型、対象、優先順位を決めます。[BlockPlayback](../Core/Block/BlockPlayback.gd)は作者の値から時間を求め、`shown` の値から演出を求めます。
- **移植**　別のRuntimeでは、上書きした値を表示と `shown` にだけ使い、尺、音声の計画、立ち絵の切り替えの判定には元の値を渡してください。色は `rrggbbaa` の文字列です。音量は作品の音量とフェードに掛けます。Godotでは[PlayerSettings](../Runtime/Godot/Settings/PlayerSettings.gd)と[Mixer](../Runtime/Godot/Audio/Mixer.gd)が担います。
- **確認**　Godot 4.6.1のコピー上で[上書きの規則](../tests/test_core_overrides.gd)、[設定の保存](../tests/test_settings.gd)、[音声](../tests/test_audio.gd)を確認しました。変更前の版とは、4作品の再生の記録と保存内容が一致しました。MP4の音声は、バスを20dB下げると出力のピークも20dB下がりました。実際のゲーム画面でコンフィグの表示と、起動し直した後の音量を確認しました。実際の聴感、全画面への切り替え、macOS以外の環境は未確認です。

## ブックマークと変数の保存先

- **保存**　変数の一覧の `reset` を `save_in`（`Bookmark` か `System`）に変え、`Variables.yaml` の見出しを `bookmark:` と `system:` にしました。以前の `reset` と `reset:`、`keep:` も読み込み、一覧を編集するまで `Variables.yaml` を書き換えません。ブックマークは作品とは別のファイルで、`format` は `novelica-bookmark`、`version` は1です。
- **既存作品**　再生結果は変わりません。以前のResetがオフの変数はSystemになり、巻き戻して同じ計算をもう一度通ったときに、前の結果へ戻さず今の値を保ちます。
- **Core**　[Bookmark](../Core/Book/Bookmark.gd)が形式、検査、場面の検索を担います。詳細は[ブックマーク](core/CoreBookmark.md)を参照してください。
- **移植**　別のRuntimeでは、Segmentの開始直前に、変数と回答を控えます。再開時はSectionの入口の状態から既存のシークと同じ計算をするため、途中の絵や音は保存しません。画面、ファイル、画像は環境ごとに実装します。Godotでは[Game](../Runtime/Godot/Game/Player.gd)と[Bookmarks](../Runtime/Godot/Game/Bookmarks.gd)が担います。
- **確認**　Godot 4.6.1のコピー上で[形式と場面の検索](../tests/test_core_bookmark.gd)、[Bookの保存と再開](../tests/test_bookmark.gd)、[起動から終わりまでのゲーム](../tests/test_game.gd)、[エディタ](../tests/editor_game_review.gd)を確認しました。変更前の版とは、4作品の再生の記録と保存内容が一致しました。シークを繰り返した記録も一致しました（鳴り終わる瞬間のSEの再生中フラグだけは、同じ版でも実行ごとに変わります）。実際のゲーム画面で各画面を確認し、起動し直して続きから再開しました。書き出したpckでも、別々に起動した2回で保存と再開を確認しました。長い作品での読み込み時間、ゲームパッドの実機、macOS以外の環境は未確認です。

## Bookをまたぐ変数

- **保存**　変数の `save_in` に `Shared` を加え、`Variables.yaml` に `shared:` の見出しを加えました。使わない作品のファイルは変わりません。`shared:` のある作品は、この変更より前の版では読めません。値はゲームの `system.json` の `shared` に入り、`version` は1のままです。以前のファイルもそのまま読めます。`NovelicaBookEntry` には `condition`、`while_locked`、`locked_description` を加えました。
- **既存作品**　再生も保存内容も変わりません。SystemからSharedに変えた変数は、そのBookで残っていた値を引き継ぎます。
- **Core**　[Variables](../Core/Interaction/Variables.gd)の `system()` はSystemとSharedの両方を返し、巻き戻しでの扱いも同じです。`share()` が値を共有側へ移します。型の違う値では共有の値を書き換えません。
- **移植**　別のRuntimeでは、Bookを開くときに、そのBookがSharedとして登録した名前だけに共有の値を入れます。値が変わったときと、Bookを閉じるときに書き戻します。
- **確認**　Godot 4.6.1のコピー上で[変数](../tests/test_core_variables.gd)、[ファイル](../tests/test_core_variable_file.gd)、[ゲーム](../tests/test_game.gd)を確認しました。選べないBookの表示は実際のゲーム画面でも確認しました。

## 素材の条件

- **保存**　`condition` の形式は変わりません。これまでは空欄以外の行を常に飛ばしていました。
- **既存作品**　条件を書いた行がある作品では、条件が真になると、その行の素材に変わります。同梱の作品に該当する行はなく、再生は変わりません。
- **Core**　[CharacterCatalog](../Core/Assets/CharacterCatalog.gd)に変数を渡し、Routeの条件と同じ式で評価します。
- **移植**　Blockの表示を作る時点の変数で決め、選んだ素材をBlockが終わるまで保ちます。前のBlockとの比較にも、その時に表示していた素材を使います。同じラベルでも素材が変われば自動切り替えが働きます。
- **確認**　[データベース](../tests/test_character_database.gd)、[切り替え](../tests/test_character_transition.gd)、[エディタの未登録変数](../tests/editor_variables_review.gd)を確認しました。Sectionの途中で値が変わり、ほかに演出も待ち時間もないBlockでは、切り替えの0.25秒だけ、先に計算した音声の予定とずれる可能性があります。

## 本文とUIを隠す

- **保存**　ありません。隠している間に保存したブックマークも、表示中と同じ内容です。
- **既存作品**　変わりません。`NovelicaHideButton` はゲームのテンプレートとBookmarkDemoにだけ加えました。
- **移植**　Coreに変更はありません。物語を一時停止し、Main TextとUILayerを隠します。最初の入力は表示を戻すことだけに使い、物語や画面には渡しません。シーク、読み込み、停止では先に表示を戻します。
- **確認**　[ゲーム](../tests/test_game.gd)と実際のゲーム画面で、表示、BGMの継続、戻した後に読み進まないことを確認しました。タッチとゲームパッドの実機は未確認です。

## 書き出したゲームのMP4

- **原因**　Native Videoは動画をディスクから直接開くため、書き出したファイル（pck）の中のMP4を読めず、動画の長さも0秒になっていました。
- **対応**　[VideoFile](../Runtime/Godot/Display/VideoFile.gd)が `user://video_cache/` に取り出し、その写しを再生します。プロジェクトのフォルダから動かすときは取り出しません。同梱の拡張は変更していません。
- **既存作品**　保存内容とエディタでの再生は変わりません。
- **移植**　デコーダーがパッケージの中を読める環境では不要です。
- **確認**　macOS、Godot 4.6.1で、コピーを `--export-pack` で書き出し、プロジェクトの外から起動しました。InteractionDemoのMP4が2秒の長さで再生され、2回目は取り出し済みの写しを使いました。取り出しと入れ替えは[動画のテスト](../tests/test_video.gd)で確認しています。macOSのアプリ形式でも再生できました。大きな動画の待ち時間、Windows、Linuxは未確認です。

## アプリ形式の書き出し

- **原因**　RuntimeのBookとCharacterDatabaseが `EditorInterface` を直接参照していました。書き出したゲームにはこの名前がなく、スクリプト全体が読み込めないため、物語が始まりませんでした。
- **対応**　エディタの中だけで `Engine.get_singleton()` から取得します。macOSのアプリに必要な `import_etc2_astc` も `project.godot` で有効にしました。
- **既存作品**　保存内容と再生は変わりません。
- **確認**　Godot 4.6.1の公式Export Templatesで、macOSのreleaseのアプリを書き出し、起動、再生、MP4、保存を確認しました。Core、Runtime、Examplesの全スクリプトがアプリの中で読み込めます。[構成のテスト](../tests/test_project_layout.gd)は、CoreとRuntimeでのエディタ専用の名前を検出します。公証、ダウンロードしたアプリの起動、Windows、Linuxは未確認です。

## 翻訳

- **保存**　言語ごとに `Translations/<言語>.json` を追加しました。`{"schema_version":1,"language":"en","entries":[{"key","source","text"}]}` の形で、必要な項目にだけ `note`、`other`（採用しなかった訳）、`review` が付きます。Book.jsonとTXTは変わりません。翻訳のない作品にはファイルを作りません。v3.0.0-alpha.3以前は訳を読まずに作品を開きます。
- **キー**　台詞は `<Block ID>/<Main TextまたはSub TextのName>`、話者名は `speaker:<名前>`、UIは `ui:<Rootからのパス>:<項目>`、選択肢とトグルはその後ろに値かキー、画像と動画は `asset:<パス>` です。
- **既存作品**　再生、保存内容、表示は変わりません。
- **Core**　[Localization](../Core/Text/Localization.gd)が訳の検索、状態の判定、CSVとの突き合わせを、[CsvText](../Core/Text/CsvText.gd)が表の読み書きを担います。CSVのCheck列には、書き出した時点の訳、状態、メモの短いハッシュを入れ、翻訳者の変更と古い表を見分けます。
- **移植**　別のRuntimeでは、表示する直前に `Localization.text(entries, key, source)` で文字を置き換え、その後で変数と上付き文字を解釈します。演出、尺、キャラクターの切り替えの判定には元の設定を使ってください。Godotでは[Translations](../Runtime/Godot/Text/Translations.gd)が台詞の収集とファイル操作を、[UiText](../Runtime/Godot/UI/UiText.gd)がUIの差し替えを担います。
- **確認**　Godot 4.6.1のコピー上で[突き合わせ](../tests/test_core_localization.gd)、[表示と保存](../tests/test_translations.gd)、[Inspector](../tests/editor_translations_review.gd)を確認しました。元の言語と英語で、Segmentの切り替わる時刻が一致しました。変更前の版とは、4作品の再生の記録、保存内容、台詞の出た画面121枚の画素が一致しました。実際のエディタとゲームの画面で英語の表示を確認しました。Excelなど表計算ソフトでの往復、macOS以外の環境、書き出したゲーム、日本語と英語以外の文字の見え方は未確認です。

## Groupの連番

- **実装と移植**　Godotの[BranchTree](../Runtime/Godot/Book/BranchTree.gd)とInspectorで、SectionまたはRoute直下のGroupをSegmentと別に1から数えます。別のエディタでも、表示名はその時点の並び順と任意のラベルから組み立てます。ラベルの重複を許し、複製時も維持します。
- **保存と再生**　schema 1のGroupヘッダーを維持します。旧シーンの `Bell` は `Group1 Bell` と表示し、台本は `[Group Bell]` のままです。既定名の `Group` は空欄扱いです。Coreの分岐条件、シーク順、ジャンプ先のSegment IDは変わりません。独自スクリプトが旧ノード名を直接参照している場合はパスを見直してください。
- **確認**　Godot 4.6.1で[採番と再生](../tests/test_interaction.gd)、[既存作品のTXT往復](../tests/test_project_layout.gd)、[エディタ](../tests/editor_interaction_review.gd)での追加、複製、並べ替え、Undo／Redo、入れ子、保存と再読込を確認しました。外部の独自スクリプトからの参照は未確認です。

## SegmentからのGroup追加

- **実装と移植**　Godotの[Segment Inspector](../addons/novelica_block/SegmentActions.gd)から、[SectionとRouteで使うGroup](../addons/novelica_block/SectionActions.gd)を追加できます。別のエディタでも、選択中のSegmentの直後に同じ親を持つGroupを挿入し、配下のRouteAとRouteBを含めて一度のUndoで取り消せるようにします。
- **保存と再生**　既存のGroupと同じschema 1の記法を使います。既存作品の変更やCoreの移植作業は不要です。追加したGroupでは、先にRouteAの `choice` 条件を評価し、成立しなければRouteBに進みます。
- **確認**　Godot 4.6.1のコピー上で[Section直下の挿入とUndo／Redo](../tests/editor_segment_actions_review.gd)、[Route内の挿入、採番、保存と再読込](../tests/editor_interaction_review.gd)を確認しました。Segment単体のシーンでの無効表示は実画面で未確認です。

## Assetsへの集約

- **配置**　`Resources/` をやめ、素材、台本、演出を `Assets/` にまとめました。UI.tscn、共通のキャラクター設定、GeneralSampleはGodot専用なので外に置きます。[配置の考え方](ProjectLayout.md#assetsに入れるもの)を参照してください。
- **保存**　`schema_version` は1のままです。TXTの素材タグ、JSONの `Asset` の `path`、`asset_root_path`、`asset_folder`、`material`、音声操作の `asset`、翻訳の素材のキーを `Bg/genkan.png` のような場所で書きます。`DataResource` の `script` は `CharacterDatabase`、`CharacterProfile`、`CharacterMaterial`、`UiControl` という型名になります。新しい形式の作品は、以前の版のNOVELICAでは開けません。
- **既存作品**　`res://Resources/…` と、`res://Character/CharacterProfile.gd` などの以前の型名も読めます。元の場所にファイルがあればそれを使い、なければ `Assets` の対応する場所に読み替えます。シーンに残る以前のパスとブックマークの曲も同じです。次の保存で新しい書き方になります。Script Rootが `res://Assets/` の外にある作品は、UI.tscnの場所も変わりません。Script Rootを明示していなかったプロジェクトは初期値が `res://Assets/Books` に変わるので、以前の場所を使い続けるなら `res://Books` を指定してください。
- **Coreと移植**　[CharacterData](../Core/Text/CharacterData.gd)が新旧の型名を受け付けます。場所の読み替えは[GodotAssets](../Runtime/Godot/Text/GodotAssets.gd)が担い、Coreの再生規則は変わりません。別のランタイムは `Assets` を基準に素材を探し、UIを独自に用意します。
- **確認**　Godot 4.6.1のコピー上で、五作品の通常再生、シーク、Section再生が変更前と一致しました（以前から実行ごとに揺れる、シーク直後の効果音の再生中フラグを除く）。七つのBookで、以前の形式と新しい形式の読込結果が同じになることも確かめました。`Assets` とランタイムだけの空のプロジェクトでは、「ハロースウ」とBookDemoの再生とシークが変更前と一致しました。[素材](../tests/test_godot_assets.gd)、[以前の参照](../tests/test_asset_compatibility.gd)、[構成](../tests/test_project_layout.gd)、[改名](../tests/editor_book_rename_review.gd)のテストがあります。Godot以外のランタイムでの再生は未確認です。

## ゲームの画面のデータ

- **保存**　`Assets/UI/Screens.json`（`ui_version: 1`）に、Bookの一覧、使う画面、文字、背景、曲、デザインの番号を持ちます。[仕様](UiSpec.md#ゲームの画面)で決めた画面だけを書けます。ブックマーク、設定、作品の保存形式は変わりません。
- **既存作品**　`NovelicaGame` の `screens_file` が空なら、これまでどおり直下の `NovelicaScreen` を使います。設定すると、Bookの一覧、画面の名前、確認の窓の文字、自動保存、暗転の長さは `Screens.json` が優先します。
- **デザイン**　`Style.json` に `Menu`、`Screen`、`Settings`、`Slides`、`StoryButtons`、`Gallery`、`Encyclopedia`、`Page` が各2種類加わりました。以前からあるデザインは変わりません。`Menu`、`Screen`、`Settings`、`StoryButtons` は[後になくなりました](#novelicaplayerと部品の位置)。
- **Core**　[UiScreens](../Core/UI/UiScreens.gd)が検査と、省いた値の補完、使わない画面へのボタンの除去を担い、作る画面をすべて書いた辞書を返します。
- **Function**　`Open Screen`（`screen` に画面の名前）が加わりました。[Functions](../Core/Interaction/Functions.gd)が `screen` のコマンドを一度返し、受け手が `hold_screen(true)` を呼ぶと、`hold_screen(false)` まで待ちます。呼ばなければ進みます。v3.0.0-alpha.3以前は、このFunctionを含む作品を開けません。
- **右クリック**　画面を開いている間の右クリックは、部品が受け取ってしまい戻れませんでした。以前からある `BookmarkDemo` を含めて直しました。
- **移植**　別のランタイムは、返された画面を部品で組み立て、ボタンの行き先を実装します。Godotでは[ScreenBuilder](../Runtime/Godot/Game/ScreenBuilder.gd)が担います。`scene` はGodotだけの項目です。`Screens.gd`はエディタだけの道具で、移植は不要です。
- **最初に開くゲーム**　`Assets/UI/Screens.json` は `NovelicaProject.tscn` のデータになり、GameDemoのデータは `Assets/UI/GameDemo/GameDemo.json` に移りました。形式は同じです。`Style.json` の `BookList1` のカードは、3枚が横に収まるように幅を590から568に縮めました。標準のデザインを使う話の一覧は、カードが22px狭くなります。
- **確認**　Godot 4.6.1のコピー上で、[画面のテスト](../tests/test_screens.gd)、[編集のテスト](../tests/editor_player_review.gd)、[Functionの編集のテスト](../tests/editor_interaction_review.gd)を含む111件が通りました。以前からある60画面は画素まで一致し、書き出したmacOSのアプリで再生したSuKawaiiの映像と音も変わりません。GameDemoの各画面を2種類のデザインで表示し、エディタの画面と、アプリに書き出したGameDemoのタイトルまでを実際に確認しました。マウスでの編集の操作感、ゲームパッドでの操作とスクロール、別のランタイムでの再現は未確認です。

## UIのデータ

- **保存**　Save TXTで `UI.json`（`ui_version: 1`）を加えて書き出します。部品の種類、位置、設定、操作を[UIの仕様](UiSpec.md)の形で持ちます。UI.tscnはGodot用に残します。`Style.json` はデザインの編集用シーンかテキストで変え、Save TXTでは変えません。Book.jsonの `schema_version` は1のままです。v3.0.0-alpha.3以前は両方を読まずに作品を開きます。
- **既存作品**　`UI.json` がなければ、これまでどおりUI.tscnを使います。再生前の確認でも、`UI.json` がないことを未保存とは扱いません。ノードに設定したThemeと、Themeの以前の型名も使えます。標準の見た目は、色を16進で書いたための1/255までの差と、シークバーのつまみの縁の1ピクセルの濃さを除いて変わりません。
- **デザイン**　小さなフレームは4種類、大きなフレームは2種類のデザインを `Style.json` の `designs` に持ち、大きさもそこで決めます。部品には `sizing` と `design`、UILayerには `seek_bar_design`、NovelicaGameには `dialog_design` が加わりました。以前からある部品は `sizing` が `Fit Node`、番号が1になり、`fit_node` のルールでこれまでどおり置いた枠に広がります。1番のデザインは以前と同じ見た目です。以前のThemeの型名は、どの番号のデザインにも効きます。
- **素材**　ボタンとウィンドウの画像を `Assets/Others` から `Assets/UI` に移しました。
- **Core**　[UiStyle](../Core/UI/UiStyle.gd)が `Style.json` の検査、重ね合わせ、標準の配置を、[UiLayout](../Core/UI/UiLayout.gd)が横、縦、格子の並べ方の計算を、[UiFile](../Core/UI/UiFile.gd)が `UI.json` の検査を担います。値はすべて数値、文字、辞書です。
- **移植**　別のランタイムは、部品の作成、描画、入力を実装し、各部の最小の大きさを `UiLayout` に渡して位置を受け取ります。Godotでは[UiStyles](../Runtime/Godot/UI/UiStyles.gd)がThemeへの変換を、[UiElements](../Runtime/Godot/UI/UiElements.gd)がノードとの変換を担います。`Custom` は作者の独自UIで、位置だけが分かります。編集用シーンと[保存の処理](../addons/novelica_block/DesignData.gd)はGodotのエディタだけの道具で、移植は不要です。
- **確認**　Godot 4.6.1のコピー上で、[データのテスト](../tests/test_ui_data.gd)と[デザインの編集](../tests/editor_design_review.gd)を含む109件が通りました。変更前と66画面を比べ、部品の位置と大きさは完全に一致し、色の差は上記の範囲でした。通常再生とSection再生の記録も一致しました。シークの記録の差は、変更前から揺れる効果音の再生中フラグだけです。書き出したmacOSのアプリでは音が一致し、映像の差はつまみの縁だけでした。編集用シーンの表示は実際のエディタ画面でも確認しました。別のランタイムでの再現と、マウスでの編集の操作感は未確認です。

## シークバーの数字の位置

- **保存**　`UI.json` の `SeekBar` に `number_place`（`Knob`、`Center`）と `picture_place`（`Knob`、`Top Left`）、`Style.json` の `SeekBar` に `center_number` が加わりました。設定が `Knob` なら `UI.json` に書きません。
- **既存作品**　再生結果と保存内容は変わりません。表示では、前へ・Again・次へのボタンかシークバーで移動した直後に、移動先の番号が一瞬出るようになりました。`seek_preview` がオフか、シークバーを隠している作品では出ません。
- **移植**　`Center` は、ドラッグしている間だけ画面の中央に番号を出します。画像は番号の手前に描きます。画面幅の90%を超える文字は[SeekPreview](../Core/UI/SeekPreview.gd)の `fitting` で縮めます。`Top Left` は画面の角から48pxに置きます。移動した直後の番号は0.2秒そのまま出し、次の0.1秒で薄れさせます（`STAY`、`FADE`、`strength`）。画像と章名は出しません。マウスを乗せただけでは、プレビューも番号も出しません。自動で進んだとき、ブックマークを開いたとき、Functionで移動したときは出しません。
- **確認**　Godot 4.6.1のコピー上で、[プレビューのテスト](../tests/test_seek_preview.gd)と[UIのデータのテスト](../tests/test_ui_data.gd)が通りました。二つのデザインの表示を画面で確認しました。別のランタイムは未確認です。

## 物語の中の部品

- **保存**　`UI.json`（`ui_version: 1`）に `Panel`、`List`、`InputPanel`、`FreeMap`、`Toast`、`Form`、`Dropdown` が加わりました。`Button` の `actions` は複数を順に書け、`Panel` と `Button` には `condition` を書けます。`Style.json` のデザインは12個増えました。Bookには、`toast` コマンドを返すFunction `Show Toast` が加わりました。これらを含む作品は、v3.0.0-alpha.3以前では開けません。
- **既存作品**　以前からあるデザイン、`UI.json`、再生結果は変わりません。`TextInput` の `lines`、`Gauge` の `reveal` と `reveal_seconds` は、初期値なら書き出しません。
- **Core**　[UiActions](../Core/UI/UiActions.gd)が機能の検査とリンクの組み立てを、[FormRules](../Core/Interaction/FormRules.gd)が質問の検査、未入力の判定、答えの組み立てを、[UiTexts](../Core/UI/UiTexts.gd)が質問と場所の文字の翻訳を担います。
- **状態**　読者が開いた窓、決定前の入力、表示中の知らせは保存しません。シークすると消えます。
- **翻訳**　質問と場所の文字は `ui:<部品>:pages/0/questions/<名前>/label` のようなキー（同じ値の選択肢は二つ目から `0#2` のように数えます）、機能とFunctionの文は `message:<原文>` のキーで書き出します。答えの値は言語によらず同じです。
- **移植**　ランタイムは、[A01の再現に必要な部品と機能](UiSpec.md#移植の基準)をすべて実装します。Godotでは[Actions](../Runtime/Godot/UI/Actions.gd)が機能を行い、部品は[Kit](../Runtime/Godot/UI/Kit/)にあります。外部のページは、URLを見せて確認してから開いてください。日本語入力の変換中に欄の外を押したとき、入力欄によっては変更が通知されません（Godot 4.6.1の `LineEdit` と `TextEdit` も同じ）。ページを進む前に欄の文字を読み直してください。地図の上でのドラッグと、行き先の一覧はエディタだけの道具です。
- **確認**　Godot 4.6.1のコピー上で、[部品と機能のテスト](../tests/test_story_parts.gd)、[編集のテスト](../tests/editor_story_parts_review.gd)を含む113件が通りました。以前からある73画面は画素まで一致し、書き出したmacOSのアプリで再生したSuKawaiiの映像と音も変わりません。UiPartsDemoを最後まで進めて各画面を表示し、エディタの画面と、書き出したアプリでの冒頭も実際に確認しました。マウスでの編集の操作感、日本語入力での複数行の入力、ゲームパッドでの操作、外部のページが実際に開くこと、A01そのものの再現、別のランタイムでの再現は未確認です。

## フォームの場面選びと音、画面の翻訳

- **保存**　`UI.json` に、`Form` の質問の種類 `Scene`（と `sections`）、`confirm_text`、`yes_text`、`no_text`、`sent_text`、`close_text`、`cancel_text`、`cancel_question`、`SeekBar` の `knob_zoom`、`Gauge` の `reveal_sound`、`SpeedSlider` の `icons` と `hide_after`、全部品の `press_sound` が加わりました。`Style.json` には押せる部分の `sound` と、`Form`・`Slider`・`Menu` の新しい部分が、`Screens.json` の `Title` には `press_twice`、`icons`、`select_sound` が、音声の操作には `fade_curve` が加わりました。初期値なら書きません。使った作品は、v3.0.0-alpha.3以前では開けません。画面の訳は `Assets/UI/Translations/<言語>.json` にあり、形はBookの訳と同じです。各訳に、使っている場所の一覧 `places` が付きます。
- **既存作品**　再生結果、保存内容、見た目は変わりません。設定画面だけは、列の幅より長い項目名があると、その列のスライダーをそろえて右へずらすようになりました。Godotのプロジェクトに登録した訳は、`Translations` に訳がない文字に引き続き使います。
- **Core**　[FormRules](../Core/Interaction/FormRules.gd)が場面選びの検査と答えを、[FadeCurve](../Core/Audio/FadeCurve.gd)が曲線を、[SeekPreview](../Core/UI/SeekPreview.gd)の `knob_scale` がつまみの大きさを、[ScreenTexts](../Core/UI/ScreenTexts.gd)が画面の文字の一覧と差し替えを担います。曲線の途中の値はフレームレートによりません。
- **移植**　`Scene` の場面は、通ってきた経路のうち、今のSegmentより前のものです。絵と章名はシークバーのプレビューと同じ規則です。確認の窓を出している間はフォームを操作させません。部品の `press_sound`、デザインの `sound` の順に探し、効果音の音量で鳴らします。画面の文字は、`source` と一致する訳に差し替えます。曲線の名前はWwiseに合わせましたが、式は独自です。
- **確認**　Godot 4.6.1のコピー上で、[フォームと音](../tests/test_story_parts.gd)、[画面と翻訳](../tests/test_screens.gd)、[曲線](../tests/test_core_audio.gd)、[デザイン](../tests/editor_design_review.gd)と[画面の編集](../tests/editor_player_review.gd)を含む113件が通りました。以前からある73画面は画素まで一致し、書き出したmacOSのアプリで再生したSuKawaiiの映像も変わりません。場面選び、確認の窓、英語の各画面、二度押しのタイトル、速度のボタン、大きくなったつまみを実画面で確認しました。音の聴感、Wwiseの曲線との差、マウスやゲームパッドでの操作感、別のランタイムは未確認です。

## 立ち絵の先読みと書き出しの高速化

- **保存と既存作品**　保存形式、保存内容、再生結果は変わりません。
- **先読み**　[Prefetch](../Runtime/Godot/Character/Prefetch.gd)が、今のBlockから6つ先までと、前後のSegmentの先頭に出る立ち絵を、別スレッドで1枚ずつ読みます。非圧縮の計算で512MBに達したところで止め、離れた絵は手放します。Bookの再生中だけ働き、SegmentやBlockの単独再生では使いません。
- **書き出し**　[Values](../Runtime/Godot/Text/Values.gd)が、保存する項目の一覧をスクリプトごとに一度だけ調べます。再生前の確認では、Bookの書き出しを2回から1回に減らしました。
- **ゲームの画面**　作り方を[Screens.json](Game.md#画面を作る)に一本化し、`Templates/Game.tscn` と `Examples/BookmarkDemo.tscn` を廃止しました。`NovelicaScreen` による[完全カスタマイズ](Game.md#完全カスタマイズ)は、推奨しない方法として動作を保ち、`tests/fixtures/CustomGame.tscn` で確かめます。
- **移植**　Coreは変わりません。先読みは任意です。大きな立ち絵を表示の瞬間に読むと再生が止まるので、別のランタイムでも先に読むことを勧めます。
- **確認**　Godot 4.6.1のコピー上で、[先読みのテスト](../tests/test_prefetch.gd)を含む114件が通りました。BooksとExamplesのBookの設定672個を、変更前後の処理で書き出し、差はありませんでした。計測値は[作業記録](worklog/2026-12-26-smooth-playback.md)にあります。他の環境と、編集画面での体感は未確認です。

## 題の長いフォームの大きさ

- **不具合**　`Form` のページを切り替えると、折り返す題の幅が決まる前に高さを計算し、枠が下へ伸びたままになることがありました。必要な大きさが前のページと同じとき（「答えずに進む」のようなボタンがあると起きやすい）や、フォームを開き直したときに起き、下にある「次へ」を押せなくなります。
- **変更**　[KitControl](../Runtime/Godot/UI/Kit/KitControl.gd)が、文字の部品の幅が決まった後に、枠と部品の大きさを測り直します。Kitの全部品に共通の処理です。
- **保存と既存作品**　保存形式、保存内容、再生結果は変わりません。
- **移植**　Coreは変わりません。別のランタイムでも、文字の幅が決まってから高さを計算してください。
- **確認**　Godot 4.6.1のコピー上で、[フォームのテスト](../tests/test_story_parts.gd)を含む114件が通りました。追加したテストは、変更前の処理では失敗します。詳細は[作業記録](worklog/2026-12-26-form-size.md)にあります。

## 背景の合わせ方とA01で足りなかった設定

- **背景**　[PictureFit](../Core/Layout/PictureFit.gd)が、絵と画面の大きさから、見せる範囲を割合で返します。Bookの `bg_fit` は `Cover`（初期値）、`Contain`、`Stretch` で、初期値以外のときだけBook.jsonに入ります。切り替えのマスクは今までどおり画面の全体に広げます。
- **クリック待ち（[廃止](#wait-for-clickの廃止)）**　Blockの `wait_for_click` を、TXTに `[Wait]1.0 [Click]true` と書きます。Block全体を選んだ速度で再生し、終わりの直前で時計を止めます。次のBlockの音は、クリックの後に始まります。
- **Wait**　0.1秒単位から0.01秒単位になりました。
- **窓の余白**　Main Textの `window_padding_left`、`_top`、`_right`、`_bottom`。初期値は28、14、28、20で、初期値以外のときだけBlocks.jsonとWindows.jsonに入ります。
- **音の区間**　Playの `play_from` と、VoiceとSEの `play_to`（秒）。0なら書きません。待ち時間は区間の長さで計算します。
- **UI**　`Text` の `{変数}` は再生中に値へ置き換え、保存する文字は変えません。`SpeedSlider` の `names` は `ui:<場所>:names:<番号>` のキーで訳せます。
- **既存作品**　画面と比率の違う背景は、引き伸ばしから、中央を残して切る表示に変わります。元の表示に戻すには `bg_fit` を `Stretch` にします。比率が同じ背景は変わりません。手書きのTXTの `[Wait]1.54` は1.5秒でなく1.54秒になります。UIの `Text` に変数と同じ名前を `{ }` で書いていた作品は、値の表示に変わります。ほかの保存内容と再生結果は変わりません。
- **移植**　Coreの範囲の計算、時計、音の開始位置と長さをそのまま使います。画面の大きさが変わったら範囲を計算し直し、切り替え中は前後の絵を別々に合わせてください。
- **確認**　[背景](../tests/test_bg_fit.gd)と[ほかの設定](../tests/test_block_details.gd)のテストを加えました。詳細と未確認事項は[作業記録](worklog/2026-12-26-responsive-bg.md)にあります。

## 画面の大きさと、部品の位置の基準

- **対象**　計算は[ScreenFit](../Core/Layout/ScreenFit.gd)、検査は[UiScreens](../Core/UI/UiScreens.gd)と[UiStyle](../Core/UI/UiStyle.gd)、表示は[ScreenView](../Runtime/Godot/Game/ScreenView.gd)、編集は `Screens.gd`、`Design.gd`、`plugin.gd` にあります。
- **保存**　`Screens.json` に任意の[`display`](UiSpec.md#画面の大きさ)。`Style.json` のデザインに任意の `order` と[`screen`](UiSpec.md#枠組みと配置ルール)。Main Textの `window_reference` は初期値の `Auto` 以外のときだけBlocks.jsonとWindows.jsonに入ります。読者の倍率は設定の `ui_scale` です。どれも初期値なら書きません。
- **既存作品**　初期値の `Contain` は、16:9の画面で以前と同じ配置です。デザイン68通りの部品の位置と大きさが、変更前と一致することを確かめました。
- **移植**　`layout` で画面の広さを決め、絵は `pictures`、本文のウィンドウと部品は `texts` と `moved` で置きます。部品の基準は、一つずつではなく `anchors` でまとめて決めてください。倍率は `roomy` で抑えます。画面か読者の倍率が変わるたびに計算し直します。
- **重なり**　`layer` は描く順だけでなく、押したときに受け取る順にも使います。
- **確認**　[計算と表示](../tests/test_screen_fit.gd)と[エディタでの保存](../tests/editor_display_review.gd)のテストを加えました。詳細と未確認事項は[作業記録](worklog/2026-12-26-responsive-bg.md)にあります。

## 画面の部品の自由な配置と、まとめて答える窓

- **対象**　検査は[UiFile](../Core/UI/UiFile.gd)の `check_screen`、[UiScreens](../Core/UI/UiScreens.gd)、[UiStyle](../Core/UI/UiStyle.gd)、[UiActions](../Core/UI/UiActions.gd)、濃さの計算は[UiMotion](../Core/UI/UiMotion.gd)、表示は[ScreenElements](../Runtime/Godot/Game/ScreenElements.gd)と[Kit](../Runtime/Godot/UI/Kit/)、編集は `ScreenLayout.gd`、`Screens.gd`、`Design.gd` にあります。
- **保存**　`Screens.json` の画面とページに[`elements` と `over`](UiSpec.md#画面を作る部品)。`UI.json` に部品 `Effect`、`ScenePicker`、機能 `NextPage`、`PreviousPage` と、`area`、`close_after`、`answer_name`、`required`、`paged`、`missing_element`、`knob_icon`、`name_place`、`place_at`、`gap`、`image_last`、`pulse_from`、`pulse_to`、`outline`、`outline_color`。`NewGame` に `music_fade`、`transition`。`Submit` の `value` は省略できます。`Style.json` にフレーム `Scene`、`SeekBar` の `frame`、`outline`、`outline_color`、`knob_offset`、`mark_images`、`mark_size`、`paused_design`、`corner`。`Scene` と `frame` 以外は、初期値なら書きません。
- **既存作品**　再生結果、保存内容、見た目は変わりません。`Style.json` に `Scene` がなければ `Form` の見た目を使い、`frame` がなければ枠を描きません。使った作品は、これより前の版では開けません。
- **移植**　重ねた画面は、下のものを描いたまま、入力だけを止めてください。`Effect` の濃さは描くときにだけ掛け、UI Controlsが変える部品の色とは別に持ちます。文末の印は、見えている最後の文字の右端と、その行の中央に置きます。`image_last` は、同じ窓に続きの文字がないときに使います。まとめた答えの検査と形は[FormRules](../Core/Interaction/FormRules.gd)で、フォームと同じです。
- **確認**　[画面](../tests/test_screen_elements.gd)、[窓と文末の印](../tests/test_input_panel.gd)、[画面の編集](../tests/editor_player_review.gd)、[デザインの編集](../tests/editor_design_review.gd)のテストを加えました。結果と未確認事項は[作業記録](worklog/2026-12-26-a01-screens.md)にあります。

## 話者名の大きさと、入力部品の細かな見た目

- **対象**　話者名の位置は[TextLayout](../Core/Layout/TextLayout.gd)、最初の言語は[StartLanguage](../Core/Text/StartLanguage.gd)、検査は[UiStyle](../Core/UI/UiStyle.gd)、表示は[ArrowMark](../Runtime/Godot/UI/Kit/ArrowMark.gd)、[SeekKnob](../Runtime/Godot/UI/SeekKnob.gd)、[KitControl](../Runtime/Godot/UI/Kit/KitControl.gd)、編集は `Design.gd` にあります。
- **保存**　Main Textの `speaker_font_size` と `speaker_gap` は、初期値の0と54以外のときだけBlocks.jsonとWindows.jsonに入ります。`UI.json` の `ScenePicker` に `shown_text` と `lines`、`Style.json` に `arrow`、`arrow_size`、`knob_zoom`、`placeholder_italic`。どれも初期値なら書きません。
- **既存作品**　`Dropdown` の `▼` は、文字のすぐ後ろから欄の右端に移ります。トグルと、フォームの選択肢の表示に `\n` と書いてあれば、改行になります。ほかの見た目と再生結果は変わりません。新しい設定を使った作品は、これより前の版では開けません。
- **移植**　トグルの `\n` は表示するときだけ改行に替え、値や翻訳の照合には書かれたままの文字を使います。つまみは部品の大きさを変えずに、上に重ねて描き、その間は元のつまみを同じ大きさの透明な絵にします。場面選びで飛ばす文は、翻訳前の文で[SeekPreview](../Core/UI/SeekPreview.gd)の `new_texts` が決めます。
- **不具合の修正**　Bookだけを再生したとき、`Panel` を開くボタンが消えていました（v3.0.0-alpha.7）。UIより先に部品の準備が終わり、開く相手を探せないためです。相手がいるかは、部品がすべて揃ってから調べます。`shown_text` の `All` では、画面に残すために出し直した台詞が2回出ていました。`knob_zoom` で大きくした半透明のつまみには、元のつまみが透けていました。どちらも保存形式と本編の再生には影響しません。
- **確認**　[テスト](../tests/test_ui_details.gd)と、[デザインの編集](../tests/editor_design_review.gd)の項目を加えました。結果と未確認事項は作業記録の[追加](worklog/2026-12-26-a01-small-gaps.md)と[修正](worklog/2026-12-27-scene-text-knob.md)にあります。

## NovelicaPlayerと部品の位置

- **対象**　位置の書き方は[ScreenPlace](../Core/Layout/ScreenPlace.gd)、画面の大きさは[ScreenFit](../Core/Layout/ScreenFit.gd)、検査は[UiFile](../Core/UI/UiFile.gd)と[UiScreens](../Core/UI/UiScreens.gd)、テンプレートは[ScreenTemplates](../Core/UI/ScreenTemplates.gd)。Godotでは[Player](../Runtime/Godot/Game/Player.gd)、[Screen](../Runtime/Godot/Game/Screen.gd)、[ScreenFile](../Runtime/Godot/Game/ScreenFile.gd)、[UiPlaces](../Runtime/Godot/UI/UiPlaces.gd)、[ShownAlone](../Runtime/Godot/UI/ShownAlone.gd)。編集は[ScreenDesk](../addons/novelica_block/ScreenDesk.gd)、[ScreenTools](../addons/novelica_block/ScreenTools.gd)、[NewScreen](../addons/novelica_block/NewScreen.gd)、[NewPlayer](../addons/novelica_block/NewPlayer.gd)、[ScreenSize](../addons/novelica_block/ScreenSize.gd)、[PlaceEditor](../addons/novelica_block/PlaceEditor.gd)にあります。
- **名前**　`NovelicaGame` は `NovelicaPlayer`、Bookの `UILayer` ノードは `UI` に変わりました。`UILayer` は、Bookのシーンを開いたときに名前を替えます。`NovelicaBookEntry` はリソースからノードになりました。
- **保存**　`UI.json` と `Screens.json` の `place` は[`from`、`distance`、`size`、`stretch`、`margin`](UiSpec.md#部品の位置)で書きます。以前の `anchor` と `offset` も読めます。`Screens.json` の `display` に `size`、`Book.json` に `screen_size` が加わり、どちらも1920×1080なら書きません。`Style.json` の `screen`（`reference` と `layer`）はなくなりました。測る所は部品の `from`、重なりは並び順で決めます。
- **画面**　どの画面も `elements` に並べた部品だけでできます。題名やボタンを持つ画面ごとの枠と、`Screens.json` の `pages`、`story_buttons`、`ending_page`、画面の `title`、`buttons`、`items`、`entries`、`slides`、`design`、`list_design` はなくなりました。代わりに、部品の[`Slides`、`Gallery`、`Encyclopedia`、`PageText`、`UiScaleSlider`](UiSpec.md#画面を作る部品)、画面の `role` と `icon_size`、`ending_screen` があります。書かない画面は作られず、ボタンも自動では並びません。
- **既存作品**　`UI.json` は、そのまま読めます。`Screens.json` は、画面をすべて `elements` で書き直す必要があります。以前の項目が残っていると、名前を挙げて止まります。`Style.json` の `Menu`、`Screen`、`Settings`、`StoryButtons` のデザインもなくなったので、書いてあれば消してください。`Designs/Screens.tscn`、`Designs/Layouts/` と **Edit Screens** はなくなりました。`Style.json` に `screen` を書いていた作品は、その項目を消して、部品で測る所を選んでください。台本と演出の再生結果は変わりません。新しい書き方の作品は、これより前の版では開けません。
- **移植**　部品は `ScreenPlace.read()` の「割合 × 親の大きさ + px」だけで置けます。再生中に近い端を推測する処理は、本文のウィンドウの `Auto` だけに残ります。`text_window` の部品は、本文のウィンドウと同じ量だけ動かします。Bookの大きさがゲームと違うときは、Bookを丸ごとゲームの画面に収めます。画面は、開いた順に手前へ重ねます。`role` が `Story` の画面には `ui_scale` を掛けます。行き先のない `Open` は警告にとどめ、画面は出します。テンプレートは編集用なので、移植は要りません。
- **確認**　[ゲームと画面](../tests/test_player.gd)、[エディタの操作](../tests/editor_player_review.gd)のテストを加えました。結果と未確認事項は[作業記録](worklog/2026-12-27-novelica-player.md)にあります。

## UIの表示と入力の部品

- **対象**　Godotでは[Shown](../Runtime/Godot/UI/Shown.gd)、[NovelicaUI](../Runtime/Godot/UI/UILayer.gd)、[入力の部品](../Runtime/Godot/UI/Kit/InputControl.gd)、[Segment](../Runtime/Godot/Book/Segment.gd)。編集は[ShownEditor](../addons/novelica_block/ShownEditor.gd)と[NewUi](../addons/novelica_block/NewUi.gd)にあります。Coreの変更は、画面に置ける部品の一覧だけです。
- **名前**　`NovelicaUILayer` クラスは `NovelicaUI` に変わりました。ノード名 `UI` とシーンのファイル名は同じです。入力の部品の `open()` と `close()` はなくなり、`is_shown`、`value`、`reset()`、`submitted` を使います。
- **保存**　入力の部品の `settings` に `start_open` が加わりました。初期値の `false` は、既にある `UI.json` を保存し直しても書き足しません。窓は以前から `start_open`、地図は `always_shown`、ほかの部品は `visible` を使います。Inspectorではどれも **Is Shown** です。目のアイコンの状態は、どのファイルにも残りません。
- **再生**　入力の部品は、表示していれば操作できます。Wait Inputは、部品の表示を覚えてから見せ、答えの後に戻します。隠れていた部品は、隠し終えてから入力を空にします。借りている間の表示は、物語の状態として記録しません。
- **既存作品**　`UI.json` は、そのまま読めます。入力の部品は以前と同じく、待つ間だけ現れます。以前の版で目のアイコンを閉じて保存した部品は、Is Shownがオフとして開きます。始めから出す部品は、チェックを入れてください。
- **移植**　`start_open`（地図は `always_shown`）が真の入力の部品は始めから表示し、いつでも操作できるようにします。答えは、Wait Inputが始まってから決定したものだけを受け取ります。
- **確認**　[部品とWait Input](../tests/test_shown.gd)と、[エディタの操作](../tests/editor_player_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-27-ui-elements.md)にあります。

## イベントとつなぎ

- **対象**　規則は[UiLinks](../Core/UI/UiLinks.gd)、以前の形からの置き換えは[UiUpgrade](../Core/UI/UiUpgrade.gd)、検査は[UiFile](../Core/UI/UiFile.gd)と[UiScreens](../Core/UI/UiScreens.gd)にあります。Godotでは[Links](../Runtime/Godot/UI/Links.gd)がつなぎを行い、以前のシーンは[Legacy](../Runtime/Godot/UI/Legacy.gd)が読みます。編集は[EventsEditor](../addons/novelica_block/EventsEditor.gd)です。
- **保存**　`UI.json` と `Screens.json` は `ui_version: 2` になり、部品、UI、画面に `events` を持ちます。`Button` の `actions`、部品の `condition`、`pauses_story` はなくなり、機能付きのボタンと `StoryPanel` が加わりました。`Screens.json` の `variables` は、プレイヤーの変数です。イベントも新しい部品もない `UI.json` は、これまでと同じ1で書きます。
- **既存作品**　1のファイルとシーンは、開くときに置き換え、保存すると2になります。`SendMessage` のボタンだけは置き換えられず、警告が出ます。2のファイルは、この変更より前の版では読めません。
- **名前**　`NovelicaMenuButton` は `NovelicaButton` と[機能付きのボタン](Game.md#画面の部品)に分かれました。`NovelicaUiAction` はなくなりました。
- **再生**　シークとロードの後は、つなぎで変えた表示、文字、画像を最初に戻し、UIのイベントを今の変数と一時停止で一度ずつ出します。入力の途中の値は変えません。`Panel` は物語を止めず、`StoryPanel` は読者が開いている間だけ止めます。
- **セーブ**　プレイヤーの変数は、`system.json` のこれまでの `shared` に入ります。ブックマークの形は変わりません。
- **移植**　[イベントと基本機能の表](UiSpec.md#イベントとつなぎ)をすべて実装します。Godotのスクリプトを呼ぶつなぎはJSONに入らないので、対応は要りません。
- **確認**　[つなぎと置き換え](../tests/test_events.gd)と、[エディタの操作](../tests/editor_events_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-27-ui-events.md)にあります。

## 画像のつまみの大きさ

- **対象**　規則は[UiStyle](../Core/UI/UiStyle.gd)、描画は[UiStyles](../Runtime/Godot/UI/UiStyles.gd)と[UILayer](../Runtime/Godot/UI/UILayer.gd)、編集は[Design](../addons/novelica_block/Design.gd)と[DesignLinks](../addons/novelica_block/DesignLinks.gd)にあります。
- **保存**　スライダーとシークバーの `look` に、任意の `knob_image_size`（長い辺のpx）が加わりました。書いた `Style.json` は、この変更より前の版では読めません。
- **既存作品**　省くか0なら、画像の大きさのままです。画像のつまみに `size` が書いてあっても、これまでどおり使いません。
- **移植**　縦横の比を保って画像を拡大縮小します。本文ウィンドウに付くシークバーは、線の縦の位置を、画像が元の大きさのときと同じに保ちます。
- **確認**　[大きさと規則](../tests/test_ui_details.gd)と、[デザインの編集](../tests/editor_design_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-27-seek-knob-size.md)にあります。

## 保存の確認の廃止と、重なったID

- **対象**　保存は[BookText](../Runtime/Godot/Text/BookText.gd)、IDを分ける規則は[BookManifest](../Core/Text/BookManifest.gd)、[ScenarioParser](../Core/Text/ScenarioParser.gd)、[UniqueIds](../Runtime/Godot/Book/UniqueIds.gd)にあります。再生前に保存を求める `PlaybackGuard` と `EditorPlayback` はなくしました。
- **保存**　Bookのシーンに `text_sync_hashes` を書きません。以前のシーンにあれば、読み飛ばして次の保存で消します。TXTとJSONの形は変わりません。書き換える前の一式を `PreviousText/` に1回分残します。
- **既存作品**　再生は変わりません。IDが重なってエラーになっていたTXTは、読めるようになりました。
- **移植**　TXTを読むCoreは、重なったIDを空にし、`copy_of` に元のIDを入れて返します。IDのない項目と同じように、ランタイムが新しいIDを付けます。
- **確認**　[エディタ](../tests/editor_save_review.gd)、[TXT](../tests/test_book_text.gd)、[Core](../tests/test_core_book_manifest.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-28-save-without-hashes.md)にあります。

## 台詞の履歴

- **対象**　記録の規則は[ReadingLog](../Core/Text/ReadingLog.gd)、記録する時点は[Segment](../Runtime/Godot/Book/Segment.gd)、文の準備と取り出しは[Book](../Runtime/Godot/Book/Book.gd)の `record_texts` と `read_texts`、表示は[Log](../Runtime/Godot/UI/Kit/Log.gd)にあります。
- **保存**　`UI.json` に部品 `Log`、`Style.json` にフレーム `Log1` と `Log2` が加わりました。`show_in_log` は、`typewriter` と同じく初期値と違うときだけ書きます。ブックマークの `log` は任意で、記録があるときだけ入ります。どの形式の版の番号も変わりません。前の版は `Log` のある `UI.json` を読めません。
- **既存作品**　再生は変わりません。前に作ったブックマークは、履歴が空のまま読めます。壊れた `log` は、読める項目だけを使います。`Style.json` に `Log` がなければ `Toast` の見た目を借ります。
- **移植**　[記録の規則](UiSpec.md#log)を備えてください。項目は `{"segment", "window", "parts": [{"block", "values"}]}` です。文は持たないので、見せるときに台本と訳から探します。
- **確認**　[記録、表示、再開](../tests/test_log.gd)と[台本の往復](../tests/test_click_reading.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-29-reading-log.md)にあります。

### 履歴の見た目の調整

- **変更**　スクロールバーの見た目、件数が少ないときの下寄せ、`keep_speaker_space`、`hide_others` を加えました。字間 `letter_spacing` は文字のある部分すべて、行間 `line_spacing` は文字だけに書けます。
- **対象**　項目と初期値は[UiStyle](../Core/UI/UiStyle.gd)、Godotでの描き方は[UiStyles](../Runtime/Godot/UI/UiStyles.gd)、編集は `addons/novelica_block/` のLookです。
- **保存**　`keep_speaker_space` と `hide_others` は、初期値と違うときだけ `UI.json` に入ります。`letter_spacing` と `line_spacing` も、決めたときだけ `Style.json` に入ります。前の版は、これらと `scroll_bar` のある `Style.json` を読めません。
- **既存作品**　`Log` の `body` の `padding` は、一覧の外枠にも二重に掛かっていました。中身だけに掛かるようにしたので、`padding` を付けた `Log` は大きさか余白の調整が要ります。ほかの見た目は変わりません。
- **移植**　[Logの規則](UiSpec.md#log)と[見た目](UiSpec.md#見た目)に従ってください。`hide_others` では描かないだけで、保存する表示の状態は変えません。
- **確認**　[見た目と隠し方](../tests/test_log.gd)と[Look](../tests/editor_look_review.gd)のテストがあります。

## キーとホイールの読み進め

- **変更**　[クリックで読み進める](Segment.md#クリックで読み進める)場面で、ホイールの下回しと押し込みも使えます。Enter、Space、ホイールの押し込みは、押している間クリックを繰り返します。Functionの `Wait Click` はEnterとSpaceでも進みます。
- **対象**　[Segment](../Runtime/Godot/Book/Segment.gd)、[HeldKey](../Runtime/Godot/Book/HeldKey.gd)、[Wheel](../Runtime/Godot/UI/Wheel.gd)。Coreはこれまでどおり `click()` だけを受け取ります。
- **保存と既存作品**　保存の形は変わりません。`Wait Click` をEnterで抜けられる点と、押し続けると進む点が変わります。`Wait Button` を決めたキーは、その押下で次のクリック待ちまで進めません。
- **移植**　繰り返しは0.25秒後から0.1秒ごとです。ホイールも0.1秒に1回までにし、トラックパッドの細かな動きは1段にまとめます。スクロールできるものの上では進めません。
- **確認**　[押し続ける操作とホイール](../tests/test_log.gd)のテストがあります。

### 急いで読む間の文字送り

- **変更**　[クリックで読み進める](Segment.md#クリックで読み進める)場面で、連打か押しっぱなしの間は、現れた本文を文字送りなしで出します。設定はなく、いつも働きます。
- **対象**　全文を出す処理は[Reading](../Core/Text/Reading.gd)の `hurried`、急いでいるかの判断は[HeldKey](../Runtime/Godot/Book/HeldKey.gd)の `hurries()` です。
- **保存と既存作品**　保存の形は変わりません。時間で進む場面も変わりません。ゆっくり1回ずつ押す読み方も同じです。
- **移植**　0.3秒より短い間隔で3回目のクリックから、最後のクリックの0.3秒後まで `hurried` を `true` にします。押しっぱなしでは、繰り返しが始まってから離すまでです。フレームごとと、Segmentを始める直前に渡してください。
- **確認**　[Core](../tests/test_core_reading.gd)と[ゲーム](../tests/test_log.gd)のテストがあります。

## Inspectorの整理

- **変更**　シークバーの設定を `SeekBar` に、見た目に関わる設定とSizing、Press Soundを **Look** に集めました。`UI` とゲームの画面には部品の一覧 **Elements** と、置ける部品を全部選べる **+ New UI** があります。部品の種類の名前と、エディタの言語に合わせた説明も出ます。Inspectorに出る呼び名は **Style**、**Fade Duration** などに揃えました。
- **保存**　変わりません。シークバーの値は、これまでどおり `UI` のノードが持ち、`UI.json` では `SeekBar` の `settings` に書きます。`sizing` の `Design` や `design` などの保存上の名前も同じです。
- **既存作品**　再生も見た目も変わりません。Wait Inputの **New** で作る部品のノード名だけが、`Button` は `PressButton`、`Text` は `TextInput` になります。作成済みの部品は変わりません。
- **移植**　エディタだけの機能なので、ほかの環境での対応は要りません。
- **確認**　[Inspector](../tests/editor_inspector_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-29-inspector-order.md)にあります。

## 部品だけの見た目

- **対象**　重ねる計算と確認は[UiStyle](../Core/UI/UiStyle.gd)、保存は[UiFile](../Core/UI/UiFile.gd)、描画は[UiStyles](../Runtime/Godot/UI/UiStyles.gd)の `with`、編集は[StyledElement](../addons/novelica_block/StyledElement.gd)と[ElementLook](../addons/novelica_block/ElementLook.gd)にあります。`Text`、`Image`、`Box` の **Look** は[BasicLook](../addons/novelica_block/BasicLook.gd)です。
- **保存**　[`changes` と `design: 0`](UiSpec.md#部品だけの見た目)を使った `UI.json` と `Screens.json` だけが `ui_version` 3になります。前の版では読めません。使わないファイルの形は変わりません。`Style.json` は1のままです。
- **既存作品**　再生と見た目は変わりません。`area` のボタンは、JSONもシーンも読むときに `design: 0` へ置き換えます。スクリプトから使っていた `area` は、`true` を入れるとスタイルなしになり、読むと常に `false` です。
- **移植**　スタイルの上に `changes` を重ねる処理と、スタイルなしのボタンが要ります。重ね方は作品の `Style.json` と同じです。
- **確認**　[保存と描画](../tests/test_element_style.gd)、[編集](../tests/editor_look_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-28-element-style.md)にあります。

## 見た目のInspector

- **対象**　値の読み書きは[Look](../addons/novelica_block/Look.gd)、表示は[LookPanel](../addons/novelica_block/LookPanel.gd)、保存は[Design](../addons/novelica_block/Design.gd)にあります。部品からの編集は、[部品だけの見た目](#部品だけの見た目)に変わりました。
- **保存**　`Style.json` の形は変わりません。通常と同じ見た目の状態（Hoverなど）は、新しくは書きません。省いた状態が通常に従うのは、これまでの規則です。何も変えずに保存したときは、ファイルを書き直しません。
- **既存作品**　再生と見た目は変わりません。`UI` の `seek_bar_height` と `seek_knob_zoom` は、表示名だけが **Line Above Window** と **Knob Zoom While Held** になりました。
- **移植**　エディタだけの機能なので、ほかの環境での対応は要りません。
- **確認**　[Look](../tests/editor_look_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-27-look-inspector.md)にあります。

## UIの復元

- **対象**　CoreのAudioPlan、GodotのBook・Segment・Player、UIのLinks・UILayer・入力部品・StoryPanel、TXTのScenarioとシーンのUniqueIdsです。エディタの遅延処理では生存中のノードだけを参照し、別タブの保存ではツリー外のCanvasを参照しません。
- **保存と既存作品**　作品、翻訳、ブックマークのファイル形式は変わりません。Segmentを複製すると、音声の `block_id` はそのSegment内で振り直したIDを指します。移動先や翻訳の参照先は従来どおりです。
- **再生と移植**　[UIの復元](UI.md#uiの状態をどう決めるか)で生じる通知には、次のフレームまで復元中の印を渡し、Bookの `SetVariable` を実行しません。値・変数・一時停止の変更に由来する連鎖は32段で止めます。読者が開いた各窓と手動停止を区別し、最後の理由がなくなるまで再開しません。
- **確認**　[Events](../tests/test_events.gd)、[音声](../tests/test_audio.gd)に回帰テストを追加しました。エディタのUndo／Redoは実際のショートカットから検証します。確認結果と未確認の範囲は[作業記録](worklog/2026-12-29-ui-restoration.md)にあります。

## 操作の単位をSegmentにする

- **変更**　Segmentの中は、Blockがいくつあっても時間で進みます。`advance_mode` の `Click` は、BlockごとではなくSegmentの最後でクリックを待ちます。途中のクリックはSegmentの最後まで進みます。本文のタグ `[click]` は廃止しました。`append` は、同じSectionの前のSegmentの文にも続けられます。
- **対象**　Coreの[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)、[Reading](../Core/Text/Reading.gd)、[Typing](../Core/Text/Typing.gd)、[InlineText](../Core/Text/InlineText.gd)、[ReadingLog](../Core/Text/ReadingLog.gd)、[AudioState](../Core/Audio/AudioState.gd)。Godotの[Segment](../Runtime/Godot/Book/Segment.gd)、[Section](../Runtime/Godot/Book/Section.gd)、[Block](../Runtime/Godot/Block/Block.gd)、[Book](../Runtime/Godot/Book/Book.gd)です。
- **保存**　ファイルの形は変わりません。ブックマークの `block_id` は空、`block_index` は0になります。以前の、途中のBlockを指すブックマークも読めます。
- **既存作品**　`Click` のSegmentに本文のBlockが2つ以上ある作品は、**再生が変わります**。途中の文は時間で流れます。文ごとにSegmentを分けてください。本文の `[click]` は、書いたとおりの文字として表示されます。`Auto` の作品と、文が1つだけの `Click` のSegmentの尺は変わりません。
- **残した例外**　Blockの `wait_for_click` だけは、Segmentの途中で待つ設定として残しました。その後、[廃止しました](#wait-for-clickの廃止)。
- **移植**　履歴は、Segmentの最初のBlockを始めるときに全文を記録します。続きの文は、通ってきた道筋の前のSegmentからさかのぼり、画面を初期化する所で止めます。
- **確認**　[Core](../tests/test_core_reading.gd)、[再生](../tests/test_click_reading.gd)、[履歴](../tests/test_log.gd)、[エディタ](../tests/editor_click_review.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-29-segment-unit.md)にあります。

## Functional SegmentとFade

- **変更**　`on_start` と `on_end` に2つのFunctionを加えました。`{"action":"Fade","to":"Color","picture":"","color":"#000000","duration":0.5}` の `to` は `Picture`、`Color`、`Current Background` です。`{"action":"Call Segment","call_id":"…","segment":"…","arguments":{"引数のID":値}}` は、`segment` のSegmentを呼びます。`arguments` にない引数は初期値です。
- **保存**　`Book.json` に任意の項目 `functional`（`name`、`segment_id`、`scenario`、`properties` の列）、`Functional/<名前>.txt` に1つのSegmentを持ちます。引数は `properties.arguments` の `{"id","name","type","value"}` で、`type` は `Picture`、`Sound`、`Text`、`Number` です。絵と音は `Bg/genkan.png` のように `Assets` から見た場所で書きます。つなぎは `Direction/Blocks.json` のBlockとオブジェクトの `argument_links`（項目名と引数のID）、音声操作の `argument` に入ります。どれも使わなければ書きません。`Functional` はSectionの名前に使えなくなります。
- **翻訳**　文字の引数は `argument:<call_id>/<引数のID>`、初期値は `argument:<segment_id>/<引数のID>` を鍵にします。中の台詞は、呼び出しがいくつあっても1つの訳です。
- **Core**　[Functions](../Core/Interaction/Functions.gd)がFadeの進み具合と呼び出しの待ちを、[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が `fade` と `call` の指示と、余った時間の受け渡しを扱います。引数は `locals` として式に見せ、書き換えを拒みます。[BookModel](../Core/Book/BookModel.gd)はシークのUI Controlsに、呼び出したBlockの分を順に挟みます。[AudioPlan](../Core/Audio/AudioPlan.gd)は、引数につないだ空の音を長さ0の `unset` にします。
- **移植**　呼び出しは、元のSegmentの写しに引数を入れて再生します。写しのSegmentとBlockのIDは、元のIDに `@<call_id>` を付け、回答と履歴を呼び出しごとに分けます。訳は元のIDで引きます。Segmentが終わった後の背景は、最後のBlockの背景に、On EndのFadeと呼び出しを順に当てた結果です。通して再生したときと、シークしたときで、同じ規則を使います。Fadeは、次のBlockが始まるまで残します。Godotでは[Calls](../Runtime/Godot/Book/Calls.gd)が写しを、[Cover](../Runtime/Godot/Book/Cover.gd)が覆いを、[Functional](../Runtime/Godot/Book/Functional.gd)が置き場所を受け持ちます。
- **既存作品**　再生も、保存されるファイルも変わりません。使った作品は、対応版で開いてください。
- **確認**　[再生と保存](../tests/test_functional.gd)、[エディタ](../tests/editor_functional_review.gd)、[ブックマーク](../tests/test_bookmark.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-29-functional-segment.md)にあります。

## 回答を保存する設定

- **変更**　Wait Inputの `ask_again` を `save_answer` に改めました。意味は逆で、初期値は `true` です。`ask_again: false` と `save_answer: true` は同じです。どちらも省いたときの再生は変わりません。
- **移植**　前の `ask_again` も読みます。Godotでは、Segmentに入れるときに `save_answer` へ置き換え、次の保存から新しい名前で書きます。両方あれば `save_answer` を使います。

## Wait For Clickの廃止

- **変更**　Blockの `wait_for_click` をなくしました。入力を待つのは、Segmentの前後だけです。
- **対象**　Coreの[ScenarioParser](../Core/Text/ScenarioParser.gd)、[ScenarioWriter](../Core/Text/ScenarioWriter.gd)、[ScenarioComposer](../Core/Text/ScenarioComposer.gd)と、Godotの[Block](../Runtime/Godot/Block/Block.gd)、[Scenario](../Runtime/Godot/Text/Scenario.gd)です。
- **既存作品**　TXTに `[Click]` があれば、読み込みを止めて直し方を知らせます。黙って外すと、待つはずの所を通り過ぎるためです。Godotのシーンに残った `wait_for_click` は無視されるので、**先に作品を直してください**。Segmentを分けるか、[Functional Segment](#functional-segmentとfade)に移します。使っていない作品は変わりません。
- **移植**　Blockの `hold` は、クリックで読むSegmentの最後のBlockだけに付きます。
- **確認**　[TXTの読み書き](../tests/test_block_details.gd)と全テスト。結果は[作業記録](worklog/2026-12-29-remove-wait-for-click.md)にあります。

## 右クリックの働き

- **対象**　Coreの[UiScreens](../Core/UI/UiScreens.gd)が値を確かめ、[ScreenFile](../Runtime/Godot/Game/ScreenFile.gd)が読み書きし、[Player](../Runtime/Godot/Game/Player.gd)が入力を受けます。
- **保存**　`Screens.json` の一番上に `story_right_click` を加えました。値は `Open Menu`、`Hide Interface`、`Nothing` です。初期値の `Open Menu` は書きません。ほかの値を書いたファイルは、以前の版では知らない項目として読み込みを止めます。`ui_version` は変わりません。
- **既存作品**　書かれていなければ、これまでどおりメニューを開きます。再生結果とブックマークは変わりません。
- **移植**　物語の途中の副ボタンだけに効かせます。画面、窓、確認を開いている間は前に戻るか閉じ、キャンセルキーは値によらず `Menu` を開きます。`Hide Interface` は[本文とUIを隠す](#本文とuiを隠す)と同じ処理です。
- **確認**　[画面](../tests/test_screens.gd)と[プレイヤー](../tests/test_player.gd)のテストがあります。結果と未確認事項は[作業記録](worklog/2026-12-29-right-click.md)にあります。

## Groupの終了音声

- **保存と再生**　schema 1の[Groupヘッダー](BookTextSync.md#分岐とfunctionの保存)に任意の `BGMFadeOut`、`AmbientFadeOut` を秒で記録します。既存のGroupで指定がなければ各2秒になり、音が鳴っている場合だけ終了時の尺が延びます。0は即停止です。Groupのない作品の尺と書式は変わりません。
- **Coreと移植**　Routesで最も内側の終了境界を特定し、AudioStateで各トラックにStopを適用します。SectionPlaybackは両方の停止を待ち、余った時間を次の通常再生に渡します。Runtimeは読者を再利用して音量を反映し、最後の画面とシーク位置を保ちます。別環境でも[音声の規則](Audio.md#group終了時のフェードアウト)に従い、作者のジャンプと利用者のシークを区別します。
- **確認**　[Core](../tests/test_core_audio.gd)、[再生](../tests/test_interaction.gd)、[エディタ](../tests/editor_interaction_review.gd)で音量、並行処理、即停止、合流、Section末尾、ジャンプ、シーク、InspectorとTXTの往復を確認しました。実音の聴感と他環境への書き出しは未確認です。

## エディタの操作盤

- **対象**　[Controller](Interaction.md#controller)はGodotのエディタ拡張です。Runtime/GodotのBook、Segment、Functional、UIと部品に、エディタ再生用の処理を追加しました。Coreの進行規則は従来どおりです。
- **移植**　再生する範囲を一つ決め、UIの写しで入力とEventsを処理します。保存は編集元から行います。写しから外への操作や任意のスクリプト実行を禁止し、終了時に写しを破棄して速度、文字の速さ、言語を戻します。操作盤の位置は利用者別に保持します。
- **単独再生**　Sectionは既存のシーク処理を使い、Segmentは親Sectionの経路を再生用に組み立てます。前後移動とシークは同じ経路の区間番号を使い、未確定のGroupを除外します。移動先のUIはBookと共通の `BookModel.seek_commands` で復元します。一時停止中は進行、回答、動画、声と効果音を止め、音楽は設定に従います。再生速度の変更はBook専用です。
- **互換性**　Book、UI、ブックマークの形式に変更はなく、既存作品の変換は不要です。ゲームの操作は従来どおりです。GodotのシーンではFunctionalにもSectionの保存規則を適用するため、過去に記録された一時的な `visible` と `process_mode` が通常保存で外れることがあります。
- **検証**　Godot 4.6.1で作品のコピーを使用。入力待ち、一時停止、UI変更中、Preview With、終了・停止後の保存を再生前の通常保存と比較しました。4作品を最後まで進め、実画面で単独再生中の移動、一時停止・再開と2D選択を確認しました。OSからの直接入力、他OS、個別作品の独自処理は未確認です。[検証の詳細](worklog/2026-12-30-editor-controller.md)

## 再生結果

同じ版の作品をシーンと保存データから開き、通常再生と頭出しでBlockの順序、開始時刻、Wait、話者、本文、表情、背景、UI状態を比べます。フォントや画像の見え方は対象環境でも確認します。Jitterの乱数列やGodotのローカルリソースIDは比較対象から除きます。

[保存のテスト](../tests/test_book_text.gd) · [構成のテスト](../tests/test_project_layout.gd) · [再生のテスト](../tests/test_book_compatibility.gd)

## Inspectorの区切り線

Godotのエディタ拡張で、項目間と項目内の設定グループに濃さの違う横線を表示する。他環境で同じ表示にする場合も、線は表示専用とし、並べ替えや保存の対象に含めない。保存形式、既存作品の読込、再生処理に変更はない。

コピーでSegmentのFunctionとBlockの設定を目視し、Inspectorの並べ替えと保存・再読込を確認した。全画面・全テーマの見え方は未確認。

## ゲームデータの取得

Godot Runtimeの任意ノード [NovelicaGameData](GameData.md) が現在値と通知を辞書で渡す。移植時はPlayerのBook切替に合わせて購読を替え、入力受理時と変数反映後を区別する。回答の復元では入力通知を発行しない。設定はシーンにだけ置き、初期状態は無効。既存のBook、TXT、セーブ、再生規則に変更なし。

コピーで入力、シーク、変数選択、通知、Player連携を確認。実SDK、実機、Inspectorの操作は未確認。

alpha.15まで、分岐で飛ばしたSegmentがあると、`seek` の `details.segment_id` が実際の移動先と異なっていた。シークの位置は通った道の上の番号で、作品に並ぶ全Segmentの番号ではない。移植時も道の上の番号からIDを求める。[確認結果](worklog/2027-01-02-review-fixes.md)

## BackendDemo

[送信例](BackendTrial.md)はExamples内だけで動く。移植時はGameDataのBlock開始通知から4項目を選び、送信先ごとの匿名認証と書き込みに変換する。既存作品・再生・保存形式の変更なし。模擬通信に加え、利用者がSupabaseとFirestoreで保存結果を確認した。

## モバイル書き出し

[モバイル設定](Mobile.md)はGodotプロジェクトと書き出しプリセットに適用。Core、台本とセーブの形式、再生規則は変更なし。移植時はUI用JSONを同梱し、対象端末に対応する描画方式と動画デコーダーを選ぶ。Android仮想端末で作品選択・本文・立ち絵を確認。iOSは署名なしビルドまで。iPhoneで旧設定の消音解除時に音が出ることを確認。iOSの音声セッションはPlaybackを標準に変更。他環境でも同等の動作にはメディア再生用の設定を使う。変更後の実機とMP4は未検証。

## 指でのスクロール

- **対象**　Godotの `KitControl` が作るボタン、`Dropdown` の一覧、`List`、`InputPanel`。Core、台本は変更なし。
- **保存**　変更なし。
- **既存作品**　タッチ画面で、`Dropdown`、`Form`、`BookmarkList`、`BookList`、`Gallery`、`Encyclopedia`、`List` をボタンの上からスクロールできる。`InputPanel` の `missing_element` は、足りない答えがなくなった時点で消える。マウスでの操作は同じ。
- **移植**　スクロールする部品の中のボタンは、20pxを超えて動いた指をスクロールに渡し、押したことにしない。
- **確認**　[結果と未確認事項](worklog/2027-01-02-finger-scroll.md)

## つかめる範囲

- **対象**　GodotのUILayer、UI Kitのスライダー、Inspector。Core、台本、再生規則は変更なし。
- **保存**　`UI.json` と `Screens.json` の `SeekBar` と5種類のスライダーに、任意の `grab_height`。初期値（シークバー96、ほかは48）は書き出さない。旧版はこのキーを受け付けない。
- **既存作品**　見た目は変わらず、[つかめる範囲](UI.md#つかめる範囲を広げる)だけが広がる。シークバーのすぐ上下のクリックは、本文を進めずにシークになる。
- **移植**　バーの矩形の上下と左右を広げて判定し、ボタンと入力欄、より近いスライダーを優先する。広げた部分のホイール操作は、下にあるものに渡す。
- **確認**　[結果と未確認事項](worklog/2027-01-02-grab-height.md)

## 不透明度

- **対象**　CoreのScenarioParser、ScenarioComposer、ObjectLayout、UiFile。GodotのBlockEntry、NodeObj、UILayer、UiElements、Opacityと、Inspector。[オブジェクト](Block.md#オブジェクトを配置する)と[UIの部品](UI.md#表示と非表示を切り替える)に **Opacity** を追加。背景は対象外。
- **保存**　台本の `[OP]`、本文の枠の既定値の `obj_opacity`、`UI.json` と `Screens.json` の部品の `opacity`。どれも0～100で、100は書かない。旧版は新しい項目を受け付けない。
- **再生**　フェード、表情の切り替え、Window Fadeの値に掛ける。同じキャラクターの不透明度だけが変わるときも滑らかに切り替わる。しおりに入るUIの濃さは、掛ける前の値のまま。
- **移植**　合成し終えた絵とUIの部品を描くとき、`ObjectLayout.opacity` の値をアルファに掛ける。`ObjectEffects` とUIの状態の値には含まれない。
- **確認**　[作業記録](worklog/2027-01-02-opacity.md)

## 縦に長い画面の絵

- **対象**　CoreのScreenFit、GodotのPlayer、ScreenFile、ScreenView、Block。[Pictures](Game.md#画面の大きさに合わせる)を追加。
- **保存**　Screens.jsonの `display` に任意の `pictures`。既定の `Zoom` は書かず、既存作品の表示は変わらない。旧版は新しいキーを受け付けない。
- **移植**　`ScreenFit.pictures` に設定と、背景・動画かどうかを渡し、返った枠に置く。
- **確認**　[作業記録](worklog/2027-01-02-show-more.md)

## 文字の縦の位置とSizingの保存

- **対象**　`Core/UI/UiStyle.gd`、`Runtime/Godot/UI/`（`UiStyles`、`KitControl` と部品）、スタイルの編集。
- **変更**　`Style.json` の文字の `look` に `vertical_align` を加えた。場面選びの **Sizing** を `Fit Node` にして保存すると、開き直したとき `Design` に戻る不具合を直した。起動スライドの部品も同じ。
- **再生**　`vertical_align` を省くか `auto` にすると、表示は変わらない。
- **保存**　`vertical_align` は決めたときだけ `Style.json` と部品の `changes` に入る。前の版は、これのある `Style.json` を読めない。初めから `Design` の部品が `Fit Node` のときだけ、シーンに `fits_node = true` が入る。スクリプトの初期値と同じ値をGodotがシーンに書かないため。`UI.json` は今までどおり `sizing` だけを使い、`fits_node` は入らない。前の版で保存したときに消えた `Fit Node` は戻らないので、選び直す。
- **移植**　文字を、`padding` を除いた場所の中で上、中央、下に置く。`auto` は部品ごとの普段の位置。`fits_node` はGodotのシーンだけの値で、対応は要らない。
- **確認**　`test_input_panel`、`test_log`、`editor_look_review`。A01のコピーで、場面の文が1〜4行のどれでも絵に対して同じ高さに揃うこと、`Books/A01.tscn` を保存して開き直しても4つの場面選びが `Fit Node` のままなことを見た。
- **未確認**　エディタの画面で、Inspectorの見た目と操作感。実機。

## 部品どうしの値の受け渡し

- **対象**　`Core/UI/UiLinks.gd`、`UiFile.gd`、`Core/Interaction/FormRules.gd`、`Runtime/Godot/UI/`（`Links`、`UiElements`、`UiText`、`InputPanel`、`ScenePicker`、新しい `ValueText`）、Eventsの欄、**+ New UI**、Controllerのプレビュー。
- **変更**　つなぎの `from`（Inspectorでは **Value From**）で、ほかの部品の今の値を読む。`buttons` を空にした `ScenePicker` は、番号を値に持つスライダーになる。`ValueText` は渡された値を見せて覚え、`InputPanel` の答えになる。規則は[UIの仕様](UiSpec.md#イベントとつなぎ)。
- **再生**　`from` のないつなぎと、ボタンのある `ScenePicker` の動きと答えは変わらない。ボタンのある `ScenePicker` への `SetValue` は、スライダーだけを動かす。
- **保存**　`UI.json` に `from`、種類 `ValueText`、空の `buttons` が入る。使わなければファイルは変わらない。`ui_version` は変えないが、前の版は `from` と `ValueText` のあるファイルを読めない。Godotのシーンでは `from` を `NodePath` で持ち、名前の変更に付いていく。`ValueText` の今の文字はシーンに保存しない。
- **移植**　つなぎを行う直前に `from` の部品の値を読み、値がなければ何もしない。`ValueText` は値がない状態と空の文字を区別し、`InputPanel` を空に戻すときに値をなくす。答えは `FormRules` の種類 `Value` として、値をそのまま渡す。この種類は `Form` の質問には使えない。
- **確認**　[作業記録](worklog/2027-01-02-value-text-design.md#実装と確認)

## 画面比率のプレビュー

Godotエディタの `Block.gd`、`ScreenView.gd`、`UILayer.gd`、`UiPreview.gd`、`ControllerUI.gd`、`ScreenDesk.gd`、`plugin.gd` が対象。[Screen: …](Game.md#画面の大きさに合わせる)で選んだ画面の外を暗く塗るのをやめ、外へ出た絵を切り、枠線を描く。UIは保存されない複製を作り、ゲームと同じ `ScreenFit` の計算で並べ、赤字で比率を示す。Core、保存形式、ゲームの再生と表示は変更なし。移植時は不要。確認結果は[枠線](worklog/2027-01-02-preview-edge.md)と[UI](worklog/2027-01-02-preview-ui.md)

## Androidの戻る操作

GodotのPlayerが対象。[「戻る」をEscと同じ規則](Game.md#androidの戻る操作)で扱い、戻る先がない画面でだけ終了する。Core、保存形式、既存作品の再生は変更なし。移植時は、OSの戻る通知を画面を閉じる処理につなぐ。通知を送るテストで確認。実機は未確認。[確認結果](worklog/2027-01-02-review-fixes.md)

## WebM動画

- **対象**　GodotのVideoDisplay、Inspectorの動画選択、WebM GDExtension v1.7。Coreとschema 1は変更なし。既存のOGV、デスクトップMP4、拡張子なしの参照は維持。
- **移植**　明示した `.webm` をVP9・Opus対応のデコーダーで開き、長さ、開始位置、消音、停止中の表示を復元する。Godotでは先頭を一時停止で保持し、終了時に巻き戻る場合は末尾近くの表示可能な画像を使う。厳密な最終コマは保証しない。
- **確認**　Macで3形式の再生・TXT往復とスキップのテスト、WebMの描画を確認。Android仮想端末は低速。SH-54B実機で12秒の等速再生とシークを確認。iOSは別途内部配布で起動を確認。長時間の音声同期・ブラウザは未確認。[検証記録](worklog/2026-12-31-webm.md)

## UIデータの書き出し

- GodotのEditorExportPluginで、[実行時に読むJSON](Game.md#書き出す)を元のパスに収録する。別環境のパッケージ生成時も、共通スタイルに加えて作品別の差分と画面翻訳を保持する。
- Core・保存形式・既存の素材参照は変更なし。作品別スタイルが欠落していた場合、再書き出し後は作者が指定した表示になる。標準の台本フォルダにある編集用JSONはmacOSでも除外する。
- 3環境のパックで収録内容を確認。実機表示・外部フォルダは未確認。[検証記録](worklog/2026-12-31-runtime-files.md)

## 起動スライドのSE

Coreの素材一覧、GodotのSlides、Inspectorが対象。Screens.jsonの各ページに任意の `se`（Assetsからの相対パス）、`se_volume`（既定100%）、`se_offset`（既定0秒）を追加。既定値は保存しない。表示開始から指定秒後にSEバスで一度だけ鳴らし、スキップ・終了時に停止する。ページの長さ以上のオフセットでは再生しない。編集時は無音。[検証結果](worklog/2027-01-02-slide-se.md)

## 復帰時の画面比率

Godot RuntimeのPlayerとScreenViewで復帰通知をまとめ、2回のフレーム開始を待って現在の寸法で表示と帯を再計算する。その後も復帰から2秒間は遅れて入る変更を検出する。iOSでは2回続けて同じ有効なビュー寸法が報告されたら、Windowの寸法と照合する。別環境ではサイズ変更通知が届かない復帰時も、有効な描画寸法を取り直す。Core、保存形式、再生位置は変更なし。既存作品にも適用する。Macの模擬復帰と画面テストで確認。iPad実機は未確認。[検証記録](worklog/2027-01-01-resume-fit.md)
