# NOVELICA（非Core版）

NOVELICAは、会話や演出を組み立てて再生するノベルゲーム制作フレームワークです。Godotのシーンツリーで作品を編集し、台詞や演出指定をテキストエディタでも書き換えられます。

この版は「ハロースウ」の制作に使ったGodot 4・GDScript版です。再生進行や演出の計算もGodot側で行います。[評価記録](docs/CorePortingLog.md)には、制作中の修正と、評価後の配置変更をまとめています。

## デモを再生する

1. Godot 4.6.1でルートの [project.godot](project.godot) をインポートし、素材の読み込みが終わるまで待ちます。
2. [SectionDemo.tscn](Examples/SectionDemo.tscn) を開き、**F6** で現在のシーンを実行します。エーコとスウの会話が5つのSegmentにわたって進みます。
3. 編集を試すにはシーンツリーで `Segment1` の `Block1` を選び、下部の **Block Timeline** で **Play** を押します。パネルが表示されない場合は、プロジェクト設定のプラグインで **NOVELICA Block** が有効か確認してください。

**F5** で [SuKawaii.tscn](Books/SuKawaii.tscn) の「ハロースウ」を再生できます。別の作品を試すときは、対象のBookシーンを開いて **F6** を使います。

3つのSectionをつなぐ「プリン争奪戦」は [BookDemo.tscn](Examples/BookDemo.tscn) を開いて **F6** で試せます。

## プロジェクトの構成

| 場所 | 役割 |
| --- | --- |
| [Runtime/Godot](Runtime/Godot/) | 再生進行、演出の計算、描画、UI、キャラクター、保存処理 |
| [addons](addons/novelica_block/) | Inspector、Timelineなどのエディタ機能 |
| [Books](Books/) | 制作中の作品とBookごとの保存一式 |
| [Examples](Examples/)・[Templates](Templates/) | デモと新規作品のひな形 |
| [Resources](Resources/) | 共有素材、フォント、既定のキャラクター設定 |

## 作品を作る

- [Book.tscn](Templates/Book.tscn) を別名で保存し、Section、Segment、Blockを追加します。Bookで開始Sectionと各Sectionの遷移先を指定できます。
- Blockには本文・話者・背景・キャラクター・画像などを配置し、レイヤーや開始時刻、フェード、移動、揺れ、末尾の待ち時間を設定できます。再生中はシークバーでSegmentの先頭に移動できます。
- **Save TXT** はBook全体を保存します。外部で編集した台詞は **Reload TXT** で読み戻します。**Open TXT…** では `Book.json` のあるフォルダを指定します。

保存先の初期値は `res://Books/<Book Name>/` です。通常のシーン保存でもTXTが同期される設定があります。サンプルを編集する前にInspectorの **Save Path** を確認してください。保存一式には `Scenario/*.txt`、演出・既定値のJSON、`UI.tscn` が含まれます。

[Bookの再生と編集](docs/BookPlayback.md) · [TXT保存と同期](docs/BookTextSync.md) · [Blockの演出](docs/Block.md) · [アーキテクチャ](docs/ARCHITECTURE.md)

現在の保存一式はGodot用の編集データです。再生には共有素材とRuntimeも必要です。[移行時の注意点](docs/ProjectLayout.md) を参照してください。

## コントリビューション

不具合の報告、機能提案、Pull Requestを歓迎します。[貢献ガイド](CONTRIBUTING.md) に確認手順と素材の扱いをまとめています。

## ライセンス

NOVELICAのソースコードは[MIT License](LICENSE)で公開されています。

[`Fg` ディレクトリ](Resources/Assets/Fg/)内の対象イラストには、独自の[NOVELICA Fg Asset License](LICENSE-FG.md)が適用されます。対象はChloroが指定したイラストに限ります。

その他の素材には別の利用条件が適用される場合があります。詳細は各ライセンス文書をご確認ください。フォント、背景、UI画像、シナリオなどの利用条件をソースコードのライセンスから判断しないでください。

Copyright (c) 2026 Chloro  
[https://chloro.space](https://chloro.space)
