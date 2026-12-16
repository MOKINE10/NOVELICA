# HelloSu 完成版の基準とCore版への移植手順

> 2026年12月16日時点の移植用記録。現在の非Core版は [Books/SuKawaii.tscn](../../Books/SuKawaii.tscn) から再生できる。以下の固定ZIPはローカルの比較用で、Gitには含めない。

2026年12月16日、非コア版での基本ユーザーテスト完了。Core版の改修・再現テストは次の作業。作業先は `novelica_core`、共通の進捗記録は `../novelica/docs/CorePortingLog.md`。移植前にCore版の `HANDOFF.md` と `docs/ArchitectureStrategy.md` を読む。

## 比較の基準

| 項目 | 完成時点の値 |
|---|---|
| 作品 | ハロースウ。保存フォルダは `SuKawaii`、Section名は `HelloSu` |
| 完成版の保存 | 2026-12-16 04:51 JST。シーンは `res://Scenes/Book/TestScenario.tscn`、保存元は `res://Save/SuKawaii` |
| ID | Book `342a1ead7dd516d4`、Section `18973d539ac347eb`、schema_version 1 |
| 構成 | 1 Section、34 Segment、108 Block。Main Text 105件、キャラ91件 |
| 再生 | 作中208.000秒。末尾Waitは74件、計88.700秒。Segment1のBlock1は0秒で通過 |
| 検証環境 | Godot 4.6.1、1920×1080、Apple M1・Metal。時間は再生時計で計測 |
| 非コア版の確認 | シーンと保存一式の読込、全編再生、全34か所へのSeek。再出力したTXTとJSONの内容が保存済みデータと一致。UIシーンの再出力比較とディスクへの再保存はこの確認の対象外 |

旧テストの100／104／107 Blockや207.2秒などの数字は各改修時点の記録。今回の合否には完成版の値を使う。作者が最後に調整した表情、改行、演出を優先する。

- `blocks.tsv` は発火順の全Block。開始時刻は先頭からの累積、所要時間はWait込み。時間はミリ秒。本文中の改行は `\n` で記録。本文や表情の重複も1 Blockずつ照合する。
- `seek.tsv` は先頭から順に34回Seekした結果。Segment番号は1始まり、APIとスライダー値は0始まり。Seek後に2フレーム待ち、スライダーの値・最大値・表示状態・不透明度を記録した。
- `HelloSu-20261216.zip` は固定した受け渡し用コピー。展開した `project/Save/SuKawaii` に保存6ファイル、`project/Resources` に保存データやDBが参照する素材と透明画像の計109点および各 `.import` を収録。ほかに `reference.gd`、`reference/` 内のTSVと基準画像20枚、`SHA256SUMS` がある。フルプロジェクトやエンジンは含まない。

## 作業順

台帳001〜020はすべて移植前。下表は作業順の提案。Coreの計算、Godotの描画、エディタ操作を分け、移植先の実装と既存テストを活かす。非コア版のスクリプト一式を上書きすると分離済みの処理が失われる。

| 順 | 台帳 | 移植先と完了条件 |
|---|---|---|
| 1 | 006、015、017 | `Core/Text/ScenarioParser.gd`・`ScenarioComposer.gd`・`ScenarioWriter.gd`、BookManifest、`Book/Text/` でWait・簡易入力・区切り線に対応。末尾WaitはTXTに保存し、GodotのBlockから `Block/CoreData.gd` を経由して `Core/Block/BlockPlayback.gd` に渡す。最終演出の終了後に一度だけ加算。まず短いテストで往復・時間繰越・Timelineの空白を確認 |
| 2 | 013、014 | CoreのBlockと上位の再生処理で直前のキャラ情報・重なり・経路・Seekを計算。Godot側で旧絵を重ね、本文Fadeを話者にも適用。Window Fadeとの積、手動Fade優先、旧キャラ再出現防止を確認 |
| 3 | 018、019、020 | `Scenes/Display/`、`Block/`、`NodeObj.gd`、Book以下のGodotノードで文字の基準線、表示中のBlockだけの描画、表示初回の更新を実装。全編を実描画する前に、初期化時の一時生成も含めて小規模シーンでVP数を検証 |
| 4 | 001、016、002〜005 | `Book/Text/` と `addons/novelica_block/` で保存先・改名・保存タイミング、Window選択と既定値、Layer、Fade方向を確認。保存ガード、外部変更保護、別名保存を隔離コピーで検証 |
| 5 | 007〜012 | エディタの追加・削除・複製・Undo／Redo・Slide Preview・最新1件の演出クリップボードを移植。複製時はWait・UI・IDも確認。これらは完成作品の再生だけでは判定できない |
| 6 | 全件 | 下記の完成版比較を行う。台帳の各行に反映日・対象テスト・再現結果を記録し、未確認事項を残す。編集機能のテスト結果と完成版での再生結果を区別する |

**実ファイルに基づく事前確認**　現状のCore版には末尾Waitの解析・時間加算がなく、NodeObjはUPDATE_ALWAYS。013の現行値は新絵0〜0.2秒、旧絵0.15〜0.25秒。再生時計は0.25秒、Timelineは0.3秒。移植後に `tests/test_core_*.gd`、互換性テスト、再入テストと該当するエディタテストを実施する。変更前にも代表テストを取り、既存の失敗と区別する。

## 移植後の再現テスト

1. **隔離して準備。** Core版を作業用に複製し、ZIPはその外へ展開する。展開先で `shasum -a 256 -c SHA256SUMS` を実行する。2026-12-16の照合でCore版に不足していた素材は `Resources/Assets/Bg/aka_black.png` とその `.import` のみ。残り108点と各設定は一致した。下の例は未使用の一時コピーを用意し、既存の素材を上書きしない。既存の同名評価データがある場合は別の一時コピーで入れ替える。
2. **初回比較。** 下のコマンドで保存一式を読み込み、所要時間と順序を照合する。整理後のScript Rootは `res://Books`。検証スクリプトは `res://Save/SuKawaii` を直接指定する。検証専用の `reference.gd` はGodot側のAPIを利用する。Core移植でAPIが変わった場合は呼び出し側だけ調整する。
3. **実描画。** 同じ一時プロジェクトで描画コマンドを実行。PNG名はSegment、Block、Block開始からのミリ秒。全編を手動で時間送りして撮った基準画像と見比べる。切り替え時のちらつきは別途、再生時刻を固定して1枚目と2枚目を比較する。端末差やJitterによりPNGのハッシュ一致は必須にしない。
4. **エディタで往復。** 一時コピーで評価用Bookシーンを別名保存し、`Open TXT…` でコピーした `Save/SuKawaii` を開く。Script Rootの切り替え先を確認してSave TXT、閉じて再読込、再生とSeekをもう一度行う。再保存後にも下のTSV比較を実施。UIはノード構成、同期命令、表示とSeek位置を比較。自動採番されたリソースIDの違いだけで不合格にしない。
5. **差異を記録。** 最初に異なったSegment・Block ID、時刻、期待値、実測値、再現操作と該当台帳番号を控える。TSVが一致しても描画・エディタ・再保存は別に確認する。

### 実行例（macOS、Coreの作業場所から）

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
KIT=$(mktemp -d /tmp/hellosu-kit-XXXXXX)
RUN=$(mktemp -d /tmp/hellosu-core-XXXXXX)
unzip -q ../novelica/docs/HelloSu/HelloSu-20261216.zip -d "$KIT"
(cd "$KIT" && shasum -a 256 -c SHA256SUMS) || exit 1
cp -R . "$RUN/" || exit 1
cd "$RUN" || exit 1
test ! -e Save/SuKawaii && test ! -e reference.gd || exit 1
mkdir -p Save .baseline
cp -R "$KIT/project/Save/SuKawaii" Save/
cp -Rn "$KIT/project/Resources/." Resources/
diff -qr "$KIT/project/Resources" Resources | grep '^Files ' || true
sed 's@res://Book/Text/BookText.gd@res://Runtime/Godot/Text/BookText.gd@g' "$KIT/reference.gd" > reference.gd
"$GODOT" --headless --editor --path . --import
"$GODOT" --headless --path . --resolution 1920x1080 --script reference.gd
diff -u "$KIT/reference/blocks.tsv" .baseline/blocks.tsv
diff -u "$KIT/reference/seek.tsv" .baseline/seek.tsv
"$GODOT" --path . --resolution 1920x1080 --script reference.gd -- --capture
```

素材に差が出たら同名ファイルの内容を確認し、必要なものだけ一時コピー側で揃える。スクリプトのPASSは総数・時間とTXT／JSON再出力の検査を示す。TSVの差分とログも確認する。非コア版で実行確認済み。Core版での実行は移植後に行う。

### 比較する場面

| 場面 | 確認内容 |
|---|---|
| S1 B1〜B2、S2 B3 | 先頭0秒のBlockを一度だけ通過。S1の頭出し先の表示はB2。Window表示とSeek Barの同期、S2からS3への再表示 |
| S4 B1 | 「あ、おはよ」。開始0.15秒で新旧75％／100％、0.175秒で87.5％／75％、0.2秒で100％／50％、0.25秒で100％／0％ |
| S5 B2、S6 B1〜B2 | 話者と本文が同時に消え、ウィンドウは残る。次の地の文2枚の文字の高さが揃う |
| S13 B4 → S14 B1 | シオは前の末尾0.4秒で退場。66.600秒から「ふむ」を0.85秒表示。頭出しでもシオが再出現しない |
| S29 B5 → S30 B1、S33 B5 → S34 B1 | 頭出しで前のキャラを引きずらない。S30の三点リーダーの行数も保存内容に合わせる |
| S31 B1 | 「おまえ――――――！！！！」。Slide 7秒、本文は0.9秒後から6秒のJitter。X/Y Gain各10、倍率3.3で減衰。乱数列の一致は不要 |
| S32 B4〜B5、S34 B1 | 3人のLayerと表情、退場時の重なり、204.950秒から「終劇」。208.000秒で完走 |

### Core版チャットの開始文

> 非コア版でHelloSuが完成し、基本ユーザーテストが完了しました。`HANDOFF.md`、`docs/ArchitectureStrategy.md`、`../novelica/docs/CorePortingLog.md` と `../novelica/docs/HelloSu/README.md` を確認してください。台帳001〜020をCore分離の方針に沿って移植し、固定したHelloSuのコピーで再現テストを行ってください。非コア版の作品データと基準一式は保持し、反映内容と確認結果は共通台帳に記録してください。
