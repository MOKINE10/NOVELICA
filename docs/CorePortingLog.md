# 作品データの互換性

現行の編集データは `schema_version: 1` です。別の環境で作品を開くには、[保存一式](BookTextSync.md#保存一式)、参照素材、対応するGodot用Runtimeが必要です。初回の読込と保存には作品のコピーを使ってください。

## 一覧

| 対象 | 読込・再生の扱い |
| --- | --- |
| [ファイルの配置](#ファイルの配置) | Book.jsonが指定する相対パスから読み、保存時にSection名のTXTへ揃える |
| [識別子と設定](#識別子と設定) | IDとラベルを使って詳細設定を対応付ける |
| [素材とUI](#素材とui) | 組み込みの型とシーン参照を解決し、編集時のUI初期値を保存する |
| [選択状態の保存](#選択状態の保存) | 選択中のSegment、シークバーの位置、UIの一時的なIDを保存結果に含めない |
| [BlockDemoの表示素材](#blockdemoの表示素材) | Generalオブジェクトの保存済み参照をGodot側で解決する |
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
| [クリックで読み進めるモード](#クリックで読み進めるモード) | 文字送りとクリック待ちを扱い、続きの文を同じウィンドウに書き足す |
| [動画のスキップ](#動画のスキップ) | 動画ごとの設定か条件に従い、Blockを途中で終えて次へ進む |
| [プレイヤーの設定](#プレイヤーの設定) | 言語、再生速度、文字速度をBookの外で持つ。Auto Advanceは廃止 |
| [音量と演出の上書き](#音量と演出の上書き) | 種類ごとの音量と、演出の一時的な差し替えを設定に持つ。作品と時間は変えない |
| [ブックマークと変数の保存先](#ブックマークと変数の保存先) | 場面をIDで記録して途中から再開し、変数をブックマークかゲーム全体に保存する |
| [Bookをまたぐ変数](#bookをまたぐ変数) | 複数のBookで同じ値を使い、選べるBookを条件で決める |
| [素材の条件](#素材の条件) | キャラクターの素材の行を、変数の条件で選ぶ |
| [本文とUIを隠す](#本文とuiを隠す) | 絵だけを表示する。作品とブックマークには残さない |
| [書き出したゲームのMP4](#書き出したゲームのmp4) | 書き出したファイルの中の動画を取り出してから再生する |
| [アプリ形式の書き出し](#アプリ形式の書き出し) | エディタだけの機能への参照を除き、macOSのアプリで再生できるようにする |
| [翻訳](#翻訳) | 言語ごとの訳をIDで保存し、表示するときだけ差し替える |
| [Groupの連番](#groupの連番) | SectionとRouteごとにGroupを採番し、TXTにはラベルを保存する |
| [SegmentからのGroup追加](#segmentからのgroup追加) | 同じSectionまたはRouteで選択中のSegmentの直後に分岐を挿入する |
| [Groupの終了音声](#groupの終了音声) | BGMとAmbientのフェード完了まで最後の画面を保持する |
| [再生結果](#再生結果) | 経路、順序、演出値、待ち時間、シーク後の状態を比較する |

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

BlockDemoのGeneralオブジェクトは [GeneralSample.tscn](../Resources/Assets/GeneralSample.tscn) を使います。Godotの台本・JSON読込時には、`res://Scenes/Display/GeneralSample.tscn` と `res://Examples/GeneralSample.tscn` のどちらもこの素材に解決します。書き出しはschema 1の参照を維持します。Coreの再生規則や演出時間に変更はありません。

[素材のテスト](../tests/test_godot_assets.gd)と[Blockの描画テスト](../tests/test_block.gd)で参照先と表示を確認しています。独自シーンから旧パスを直接指定している場合は参照先を更新してください。他のRuntimeでの表示には対応する素材の割り当てが必要です。

## Segmentの音声

- **保存**　schema 1の `Book.json` 内で `sections[].segments[Segment ID].audio_controls` に[操作](Audio.md)を配列で保存します。`asset` は `res://Resources/` 以下のパス、`block_id` は同期先ID、空文字はSegment基準です。音量は1.0が100%です。操作が空なら項目を省き、従来作品のTXT、ハッシュ、再生時間を維持します。音声を設定した作品の読込には対応版と参照音源が必要です。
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

- **保存**　schema 1の `on_start`、`on_end` に `{"action":"Wait Input","input":"Choice","variable":"answer","ask_again":false,"time_limit":0.0,"timeout_value":""}` を追加しました。`input` はUILayerのRootからのパスです。後ろの三つは省略でき、上の値になります。部品の内容と配置はUI.tscnの[各ノード](../Runtime/Godot/UI/Kit/)が持ちます。既存作品に追加記述は不要で、再生も変わりません。Wait Inputを使った作品は対応版で開いてください。
- **サンプル**　「放課後スキップ」の `decided` による待機と手書きの選択ボタンをWait Inputに置き換えました。台本と分岐条件は同じです。巻き戻すと選び直せるようになりました。
- **Core**　[Functions](../Core/Interaction/Functions.gd)が入力待ち、制限時間、回答の記録と再利用を決めます。記録の鍵はSegment ID、On Start／On End、順番です。回答が変わると `reroute` を返し、[Routes](../Core/Interaction/Routes.gd)がそのSegmentより後ろのGroupを未確定に戻します。[InputRules](../Core/Interaction/InputRules.gd)が書式、値の型、全角数字の変換、複数トグルの変数名を、[Press](../Core/Interaction/Press.gd)が長押しと連打の進み具合を扱います。
- **移植**　別のRuntimeでは、入力待ちの間だけ部品を表示し、値を `submit` に渡します。受け付けるのは真偽値、数値、文字列と、それらを名前付きでまとめた辞書です。毎フレームの更新前に途中の値を `draft` に入れ、`time_left()` で残り時間を描画します。回答の辞書はBookの再生ごとに一つ用意し、最初から再生するときに空にします。`reroute` を受けたら経路、シーク区間、音声の計画を更新し、ほかのSectionの選択も初期化してから処理を続けます。Godotでは[InputControl](../Runtime/Godot/UI/Kit/InputControl.gd)を継承すると、独自の部品もWait Inputから選べます。
- **確認**　Godot 4.6.1のコピー上で[選択肢と再入力](../tests/test_choice.gd)、[全部品](../tests/test_input_kit.gd)、[エディタ](../tests/editor_choice_review.gd)での追加、Undo／Redo、保存、プレビューを確認しました。実画面では二つのサンプルを通し、マウスでの選択、ドラッグ、長押し、連打、キー入力、時間切れ、巻き戻しと選び直しを確認しました。MP4とBGM・環境音を再生した状態でも、選び直しの前後でミックス出力が続きました。日本語入力の変換中の操作、タッチ、画面キーボード、ゲームパッドの実機、スピーカーでの聴感は未確認です。

## 再生速度と一時停止

- **保存**　形式の変更はありません。速度は[プレイヤーの設定](#プレイヤーの設定)が持ち、速度と一時停止は再生中だけの状態で、作品には保存しません。操作部品の内容と配置はUI.tscnの各ノードが持ちます。部品を置いた作品は対応版で開いてください。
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
- **既存作品**　シークバーの操作中とマウスを乗せたときに、プレビューが出るようになります。総数の入ったツールチップ（`Segment 3 / 10`）は廃止しました。古いシーンに残った文字も、実行時に消します。再生の進行、演出、音は変わりません。
- **Core**　[SeekPreview](../Core/UI/SeekPreview.gd)が、行き先の番号、文字、章名、画像の種類、ポインタの位置に当たる区間、表示位置を決めます。画像はSegmentの番号で示します。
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
- **既存作品**　使わない作品の再生と表示は変わりません。例外は、本文に `[speed=50%]…[/speed]`、`[nowait]…[/nowait]`、`[click]` と同じ文字列がある場合です。タグとして扱うため表示されなくなります。
- **Core**　[Typing](../Core/Text/Typing.gd)が各文字の出る時刻を、[Reading](../Core/Text/Reading.gd)がクリックで進む段階を決めます。[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が待ち時間を、[AudioState](../Core/Audio/AudioState.gd)が待つ間と進んだ後の音を扱います。詳細は[Segmentの時間配分](core/CoreSegment.md#クリックで読み進める)を参照してください。
- **移植**　別のRuntimeでは、全文を先に組版し、出ていない文字を描かずに場所だけ空けてください。文字数は、画像と改行を1つと数えます。続きの文は、前の文と合わせて一つの文として組みます。尺は、元の文、変数の初期値、作者の文字速度から計算し、訳文は同じ時間に収めます。Godotでは[DialogueText](../Runtime/Godot/Display/DialogueText.gd)が描画を担います。タッチがマウスの操作としても届く環境では、1回のタップを二重に数えないでください。
- **確認**　Godot 4.6.1のコピー上で[計算](../tests/test_core_reading.gd)、[再生と保存](../tests/test_click_reading.gd)、[エディタ](../tests/editor_click_review.gd)を確認しました。変更前の版とは、4作品の再生の記録と、台詞の画面121枚の画素が一致しました。実際のゲーム画面で、装飾のある文の文字送り、クリック待ち、追記を、実際のエディタでTimelineとClickボタンを確認しました。声を付けた作品での聴感、タッチ端末の実機、macOS以外の環境、右から左に書く文字は未確認です。

## 動画のスキップ

- **保存**　動画の `skip` と `skip_condition` は、TXTの `[Skip]` に入ります。Offなら何も書きません。使った作品は、v3.0.0-alpha.3以前では未知のタグとして読み込みに失敗します。
- **既存作品**　初期値はOffで、再生、保存内容、表示は変わりません。
- **Core**　[SegmentPlayback](../Core/Segment/SegmentPlayback.gd)が飛ばせるかの判定とBlockの切り上げを、[AudioState](../Core/Audio/AudioState.gd)が止める音を決めます。詳細は[Segmentの時間配分](core/CoreSegment.md#動画を飛ばす)を参照してください。
- **移植**　別のRuntimeでは、UIが使わなかったクリックで `skip()` を呼び、`cut_from` を音声に渡します。動画の映像と音声は、Blockを終えるときに解放して止めます。Godotでは[Segment](../Runtime/Godot/Book/Segment.gd)が入力を受け取ります。
- **確認**　Godot 4.6.1のコピー上で[計算](../tests/test_core_skip.gd)、[再生と保存](../tests/test_video_skip.gd)、[エディタ](../tests/editor_skip_review.gd)を確認しました。変更前の版とは、4作品の再生の記録と保存内容が一致しました。実際のゲーム画面で音声付きMP4とOGVを途中で飛ばし、エディタでInspectorとSkipボタンを確認しました。1分を超える動画、飛ばした瞬間の聴感、タッチ端末の実機、macOS以外の環境は未確認です。

## プレイヤーの設定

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
- **移植**　別のRuntimeでは、Segmentと、クリックで読み進めるBlockの開始直前に、変数と回答を控えます。再開時はSectionの入口の状態から既存のシークと同じ計算をするため、途中の絵や音は保存しません。画面、ファイル、画像は環境ごとに実装します。Godotでは[Game](../Runtime/Godot/Game/Game.gd)と[Bookmarks](../Runtime/Godot/Game/Bookmarks.gd)が担います。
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

## Groupの終了音声

- **保存と再生**　schema 1の[Groupヘッダー](BookTextSync.md#分岐とfunctionの保存)に任意の `BGMFadeOut`、`AmbientFadeOut` を秒で記録します。既存のGroupで指定がなければ各2秒になり、音が鳴っている場合だけ終了時の尺が延びます。0は即停止です。Groupのない作品の尺と書式は変わりません。
- **Coreと移植**　Routesで最も内側の終了境界を特定し、AudioStateで各トラックにStopを適用します。SectionPlaybackは両方の停止を待ち、余った時間を次の通常再生に渡します。Runtimeはプレイヤーを再利用して音量を反映し、最後の画面とシーク位置を保ちます。別環境でも[音声の規則](Audio.md#group終了時のフェードアウト)に従い、作者のジャンプと利用者のシークを区別します。
- **確認**　[Core](../tests/test_core_audio.gd)、[再生](../tests/test_interaction.gd)、[エディタ](../tests/editor_interaction_review.gd)で音量、並行処理、即停止、合流、Section末尾、ジャンプ、シーク、InspectorとTXTの往復を確認しました。実音の聴感と他環境への書き出しは未確認です。

## 再生結果

同じ版の作品をシーンと保存データから開き、通常再生と頭出しでBlockの順序、開始時刻、Wait、話者、本文、表情、背景、UI状態を比べます。フォントや画像の見え方は対象環境でも確認します。Jitterの乱数列やGodotのローカルリソースIDは比較対象から除きます。

[保存のテスト](../tests/test_book_text.gd) · [構成のテスト](../tests/test_project_layout.gd) · [再生のテスト](../tests/test_book_compatibility.gd)
