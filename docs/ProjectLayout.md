# プロジェクト構成

## 作品と素材

| 場所 | 内容 |
| --- | --- |
| [Assets](../Assets/) | 作品の要素すべて。台本と演出、背景、立ち絵、画像、動画、音声、フォント |
| [Assets/Books](../Assets/Books/) | 作品ごとの台本、演出、キャラクター設定（TXT・JSON・YAML） |
| [NovelicaProject.tscn](../NovelicaProject.tscn) | F5と書き出したアプリで最初に開く[ゲーム](Game.md#最初に開くゲーム) |
| [Books](../Books/) | Godotで編集するシーンと、作品ごとのUIのシーン |
| [Templates](../Templates/) | UIを備えた空のBookと、画面一式を備えた[ゲーム](Game.md) |
| [Examples](../Examples/) | 作品全体の再生を試す [BookDemo](../Examples/BookDemo.tscn)、演出を試す [BlockDemo](../Examples/BlockDemo.tscn)、音声・動画・分岐を試す [InteractionDemo](../Examples/InteractionDemo.tscn)、入力部品を試す [InputKitDemo](../Examples/InputKitDemo.tscn)、窓・地図・フォームを試す [UiPartsDemo](../Examples/UiPartsDemo.tscn)、再生速度と一時停止を試す [PlaybackDemo](../Examples/PlaybackDemo.tscn)、タイトルから保存と再開まで試す [BookmarkDemo](../Examples/BookmarkDemo.tscn)、同じ内容を画面のデータから作る [GameDemo](../Examples/GameDemo.tscn) |

### Assetsに入れるもの

`Assets` だけを持ち出せば、他のランタイムでも作品を再生できる形を目指しています。どのランタイムでも読めるものは `Assets` に、Godotのシーンやリソースのように取り出せないものは外に置きます。`Assets` の中のファイルは、素材を `Bg/genkan.png` のように `Assets` から見た場所で書き、`res://` を使いません。

`Assets` の下では、作品の中で見せる絵を `Bg`（背景）、`Fg`（立ち絵）、`Img`（その他の画像。単色と透明の画像も含む）に分けます。音と動画は `Audio` と `Video`、フォントは `Font`、残りの画像は `Others` に入れます。画像の横の `.import` はGodotの取り込み設定で、他のランタイムでは要りません。`UI` には、標準の見た目と並べ方を書いた `Style.json`、[ゲームの画面](Game.md#用意された画面から選ぶ)を書いた `Screens.json`、ボタンやウィンドウなどUI用の画像を置きます。

UIの部品、位置、見た目は[UIの仕様](UiSpec.md)の形で `Assets` に入ります。描画と入力は各ランタイムが実装します。`UI.tscn` はGodotの画面そのものなので外に残ります。`Designs/` には、[デザインを編集する](UI.md#デザインを編集する)シーンと、ゲームの画面を選ぶ `Screens.tscn` を置きます。値は `Assets/UI` の `Style.json` と `Screens.json` に保存されます。見本のGameDemoの画面は `GameDemo.tscn` で選び、`Assets/UI/GameDemo` に保存します。`Designs/` のシーンは編集用で、ゲームでは使いません。

### シーンと保存フォルダ

たとえば [SuKawaii.tscn](../Books/SuKawaii.tscn) の同期先は [Assets/Books/SuKawaii/](../Assets/Books/SuKawaii/)、UIは [Books/SuKawaii/](../Books/SuKawaii/) です。**Rename Book…** は保存フォルダを移動します。シーンの改名は別に行えます。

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
