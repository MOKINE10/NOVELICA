# Coreの技術資料

Coreは作品の設定と経過時間を受け取り、次に進む場所と、その時点で必要な表示状態を返します。Godotとの境界については[アーキテクチャ](../ARCHITECTURE.md)を参照してください。

## 作品の読み込み

| 仕様 | 処理 |
| --- | --- |
| [BookManifest](CoreBookManifest.md) | Book.jsonの経路と、TXT・JSONのIDを照合する |
| [Scenario](CoreScenario.md) | 台本の構文を解析し、既定値と個別設定を合成する |
| [Assets](CoreAssets.md) | 素材参照とキャラクターのパーツを決める |

## 再生の流れ

| 仕様 | 処理 |
| --- | --- |
| [Book](CoreBook.md) | Sectionの経路、循環検出、シーク時の復元順を管理する |
| [Section](CoreSection.md) | Segmentを進め、頭出し時の背景を選ぶ |
| [Segment](CoreSegment.md) | Blockの開始時に尺を受け取り、各Blockに時間を配分する |
| [Block](CoreBlock.md) | 演出を時刻ごとに評価し、開始イベントと状態を返す |
| [Layout](CoreLayout.md) | 素材の実寸と文字の計測結果から表示位置を計算する |
| [Bookmark](CoreBookmark.md) | 途中から再開するための状態を定め、作品の更新後も場面を探す |
| [UI](CoreUI.md) | 対象別の表示状態とフェードを管理し、シーク時に復元する |

Book、Section、Segmentは一度に一つの命令を返します。Adapterは子を進め、実際に使った時間や完了状態を返します。通知中に再生を止めたり、別の位置からやり直したりした場合は、以前の命令を無効にします。

[実装](../../Core/) · [テスト](../../tests/) · [テストの実行方法](../../CONTRIBUTING.md#変更を確認する)
