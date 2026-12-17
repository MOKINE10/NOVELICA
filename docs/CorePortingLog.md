# 作品データの互換性

現行の編集データは `schema_version: 1` です。別の環境で作品を開くには、[保存一式](BookTextSync.md#保存一式)、参照素材、対応するGodot用Runtimeが必要です。初回の読込と保存には作品のコピーを使ってください。

## 一覧

| 対象 | 読込・再生の扱い |
| --- | --- |
| [ファイルの配置](#ファイルの配置) | Book.jsonが指定する相対パスから読み、保存時にSection名のTXTへ揃える |
| [識別子と設定](#識別子と設定) | IDとラベルを使って詳細設定を対応付ける |
| [素材とUI](#素材とui) | 組み込みの型とシーン参照を解決し、編集時のUI初期値を保存する |
| [BlockDemoの表示素材](#blockdemoの表示素材) | Generalオブジェクトの保存済み参照をGodot側で解決する |
| [再生結果](#再生結果) | 経路、順序、演出値、待ち時間、シーク後の状態を比較する |

## ファイルの配置

`Scenario/<Section名>.txt` やIDを使ったファイル名もBook.jsonから参照できます。保存するとSection名のTXTがBook.jsonの隣に作られます。管理対象で内容に変更のない移行元だけを取り除きます。外部編集や未管理の同名ファイルを検出すると保存を中止します。

## 識別子と設定

Sectionの並べ替えや改名で再生経路は変わりません。Segmentの設定は所属Section内のID、Blockの詳細はBook内のIDで照合します。オブジェクト名を台本で変更すると、元の名前に結び付いた詳細設定は引き継がれません。[台本の記法](BookTextSync.md#txtの記法)を参照してください。

## 素材とUI

[Values](../Runtime/Godot/Text/Values.gd)はJSONの組み込み型を、[BookText](../Runtime/Godot/Text/BookText.gd)はUIシーンのスクリプト参照を、[GodotAssets](../Runtime/Godot/Text/GodotAssets.gd)は組み込みシーンのパスを解決します。独自スクリプト内のパスは自動修復されません。プレビュー中に保存しても、一時的なUIの表示や不透明度は初期値に反映されません。

## BlockDemoの表示素材

BlockDemoのGeneralオブジェクトは [GeneralSample.tscn](../Resources/Assets/GeneralSample.tscn) を使います。Godotの台本・JSON読込時には、`res://Scenes/Display/GeneralSample.tscn` と `res://Examples/GeneralSample.tscn` のどちらもこの素材に解決します。書き出しはschema 1の参照を維持します。Coreの再生規則や演出時間に変更はありません。

[素材のテスト](../tests/test_godot_assets.gd)と[Blockの描画テスト](../tests/test_block.gd)で参照先と表示を確認しています。独自シーンから旧パスを直接指定している場合は参照先を更新してください。他のRuntimeでの表示には対応する素材の割り当てが必要です。

## 再生結果

同じ版の作品をシーンと保存データから開き、通常再生と頭出しでBlockの順序、開始時刻、Wait、話者、本文、表情、背景、UI状態を比べます。フォントや画像の見え方は対象環境でも確認します。Jitterの乱数列やGodotのローカルリソースIDは比較対象から除きます。

[保存のテスト](../tests/test_book_text.gd) · [構成のテスト](../tests/test_project_layout.gd) · [再生のテスト](../tests/test_book_compatibility.gd)
