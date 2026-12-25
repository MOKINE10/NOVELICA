# プロジェクト構成

## 作品と素材

| 場所 | 内容 |
| --- | --- |
| [Books](../Books/) | 作品ごとのシーンと編集用の保存フォルダ |
| [Templates](../Templates/) | UIを備えた空のBookと、画面一式を備えた[ゲーム](Game.md) |
| [Examples](../Examples/) | 作品全体の再生を試す [BookDemo](../Examples/BookDemo.tscn)、演出を試す [BlockDemo](../Examples/BlockDemo.tscn)、音声・動画・分岐を試す [InteractionDemo](../Examples/InteractionDemo.tscn)、入力部品を試す [InputKitDemo](../Examples/InputKitDemo.tscn)、再生速度と一時停止を試す [PlaybackDemo](../Examples/PlaybackDemo.tscn)、タイトルから保存と再開まで試す [BookmarkDemo](../Examples/BookmarkDemo.tscn) |
| [Resources](../Resources/) | 背景、立ち絵、画像、動画、音声、フォント、共通のキャラクター設定 |

シーンと保存フォルダは隣に置きます。たとえば [SuKawaii.tscn](../Books/SuKawaii.tscn) の同期先は [SuKawaii/](../Books/SuKawaii/) です。**Rename Book…** は保存フォルダを移動します。シーンをその外に置くと、保存先の変更とシーンの改名を個別に行えます。

## 実装

| 場所 | 内容 |
| --- | --- |
| [Core](../Core/) | [再生規則、演出計算、台本の解析](core/README.md) |
| [Runtime/Godot/Book](../Runtime/Godot/Book/) | Book、Section、SegmentのノードとCoreへのデータ変換 |
| [Block](../Runtime/Godot/Block/) | Block、オブジェクトの設定、背景、本文とウィンドウの合成 |
| [Obj](../Runtime/Godot/Obj/)・[Display](../Runtime/Godot/Display/) | SubViewport、立ち絵、テキスト、画像、動画の表示 |
| [Native Video](../addons/native_video/) | MP4再生用GDExtensionの[公式配布版 v0.4.1](https://github.com/claytercek/godot-native-video/releases/tag/v0.4.1) と[ライセンス](../addons/native_video/LICENSE) |
| [Character](../Runtime/Godot/Character/)・[UI](../Runtime/Godot/UI/) | キャラクター設定、UIツリー、[入力部品](../Runtime/Godot/UI/Kit/) |
| [Game](../Runtime/Godot/Game/)・[Settings](../Runtime/Godot/Settings/) | ゲームの画面とブックマークのファイル、プレイヤーの設定 |
| [Text](../Runtime/Godot/Text/) | 作品の読み書き、素材と型の解決、競合検出 |
| [addons/novelica_block](../addons/novelica_block/) | Inspector、Timeline、プレビュー、保存操作 |
| [tests](../tests/) | Core単体、互換性、Godotでの描画と編集のテスト |

[アーキテクチャ](ARCHITECTURE.md) · [保存形式](BookTextSync.md#保存一式) · [互換性](CorePortingLog.md)
