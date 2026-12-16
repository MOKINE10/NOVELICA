# 非Core版のプロジェクト構成

## 作品を開く

| 用途 | Godotシーン | TXT・JSONの保存先 |
| --- | --- | --- |
| ハロースウ（F5） | [Books/SuKawaii.tscn](../Books/SuKawaii.tscn) | [Books/SuKawaii/](../Books/SuKawaii/) |
| プリン争奪戦（F6） | [Examples/BookDemo.tscn](../Examples/BookDemo.tscn) | [Books/BookDemo/](../Books/BookDemo/) |
| 新しい作品 | [Templates/Book.tscn](../Templates/Book.tscn) を別名保存 | `Books/<Book Name>/` |

ハロースウは旧 `Scenes/Book/TestScenario.tscn` と `Save/SuKawaii/`、プリン争奪戦は旧 `Scenes/Book/BookDemo.tscn` と `Resources/Books/BookDemo/` から移した。各シーンは別のUIDを持つ。

両作品の保存済みBook IDは従来どおり同じ値になっている。現行の同期は保存先とファイルのハッシュで確認する。Book ID単独で作品を区別する仕組みを導入する際は別途移行方法を決める。

- Script Rootの初期値は `res://Books`。**Open TXT…** で別のフォルダを開くと設定が変わるため、保存時はInspectorの **Save Path** を確認する。
- シーンと保存一式は別々に管理する。**Rename Book…** が移動するのは保存一式のフォルダ。シーンを保存フォルダの中に入れると、そのフォルダの移動時に開いているシーンまで移動するため、例ではシーンをフォルダの隣に置いた。
- Bookの子はInspectorから追加する。単体の空シーンが必要な場合は `NovelicaSection`、`NovelicaSegment`、`NovelicaBlock` をルートノードにする。演出の確認には [Examples](../Examples/) を使う。

## 実装の配置

| 場所 | 内容 |
| --- | --- |
| `Runtime/Godot/Effects/` | Quakeの揺れ計算 |
| `Runtime/Godot/Book/` | Book、Section、Segmentの各ノードと進行管理 |
| `Runtime/Godot/Block/` | Block、BlockEntry、背景描画、演出と表示の接続 |
| `Runtime/Godot/Obj/` | NodeObj、NodeObjFg、各シーン、出力シェーダー |
| `Runtime/Godot/Display/` | テキスト・画像などの表示部品 |
| `Runtime/Godot/Character/`、`Runtime/Godot/UI/` | キャラクターDBとUI関連のGodotクラス・シーン |
| `Runtime/Godot/Text/` | Bookの読み書き、素材解決、旧形式との変換 |
| `addons/novelica_block/` | Godotプラグイン。Runtime/Godotの各クラスを利用 |
| `Resources/` | 既定DB、フォント、画像と共有素材。既存の素材パスを維持 |
| `tests/` | ヘッドレステスト、エディタ確認、比較用ファイル |

旧 `QuakeMotion.gd` を直接参照していたコードは `res://Runtime/Godot/Effects/QuakeMotion.gd` を使う。組み込みのGeneralサンプルは `Examples/GeneralSample.tscn` にある。

## 保存形式と互換性

現在の保存形式はschema 1。JSONの `script` に残る `res://Character/…` と `res://UI/UiControl.gd` は既存の型識別子として扱う。[Values.gd](../Runtime/Godot/Text/Values.gd) が許可された4種類を新しいクラスに変換する。旧UIのスクリプト参照は [BookText.gd](../Runtime/Godot/Text/BookText.gd) が読込用の一時コピーで変換する。[GodotAssets.gd](../Runtime/Godot/Text/GodotAssets.gd) は組み込みの表示用シーンの旧参照と現在のパスを相互変換する。

任意の外部Godotプロジェクトや独自スクリプトに書かれた旧パスを自動修復する機能はない。旧版の作品を試すときは、元の保存一式をコピーし、共有素材が揃った状態で **Open TXT…** を使う。初回保存の前に変更を確認する。

配布用の自己完結したBookは[次の設計課題](ARCHITECTURE.md)。現時点では編集用の保存フォルダだけを持ち出しても、共有素材やRuntimeは含まれない。

## 整理したローカルファイル

未使用の空シーン3件、テスト用の `control.tscn` と関連5ファイル、Unityのメタデータ149件は、元の相対パスを保って `.local-archive/pre-layout.zip` に退避した。素材画像とフォントは元の場所に残した。ローカルの退避先と評価時の固定ZIPはGit管理から除外した。

[移植台帳](CorePortingLog.md)の001〜020は当時のパスで記録している。
