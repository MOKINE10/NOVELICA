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
- **保存と移植**　schema 1とCoreの時刻計算は共通です。MP4は `[Video]MotionAudio.mp4` のように拡張子まで指定します。拡張子を省略した既存の短い素材名は引き続きOGVに解決します。別環境でも動画ファイルをデコーダーから読み取れる場所に配置し、再生位置、消音、停止中の画像を復元してください。動画を含む配布版はパッケージ内の参照を含めて別途確認が必要です。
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
