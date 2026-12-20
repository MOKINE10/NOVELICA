# アーキテクチャ

NOVELICAは、**作品を編集するEditor、進行を決めるCore、画面に反映するRuntime** の三つに役割を分けています。現在はすべて同じGodotプロジェクト内で動作します。

```text
    Godot Editor                         ゲーム実行
    Inspector / Timeline                  入力 / 経過時間
           │                                  │
           └────────── Godot Runtime ─────────┘
                     │              ▲
           設定値・時刻・操作       再生位置・演出値・イベント
                     ▼              │
                     NOVELICA Core
```

| 層 | 責務 | 実装 |
| --- | --- | --- |
| Editor | シーンツリーの編集、プロパティ、タイムライン、Undo／Redo、プレビューの操作 | [addons/novelica_block](../addons/novelica_block/) |
| Core | 作品の構造、台本の解析、経路と時間の計算、素材の選択、レイアウト、UIの状態 | [Core](../Core/) |
| Godot Runtime | 編集データとCoreの値の変換、ファイル操作、素材の取得、描画、入力、シグナル通知 | [Runtime/Godot](../Runtime/Godot/) |

Runtimeのうち、Coreの入出力をGodotの型や操作に変換する部分をAdapterと呼びます。Coreが受け渡すのは文字列、数値、真偽値、配列、辞書などです。GodotのNodeやTextureはRuntimeが管理します。Core自身はGDScriptの `RefCounted` などを使います。

## 作品をどう表すか

Godotのシーンツリーは[Bookの階層](Book.md)を直接編集するための画面です。再生時には各階層が必要な値を取り出し、編集用の設定と再生中の状態を分けます。

| 単位 | 再生時の判断 |
| --- | --- |
| Book | 最初のSectionと、各Sectionの次の行き先をIDから決める |
| Section | Segmentを順に進め、頭出しで必要になる背景の参照元を決める |
| Group・Route | [Interaction](Interaction.md)の条件式を評価し、再生順、合流点、仮の区間数、シーク可能範囲を計算する |
| Segment | 開始と終了のFunctionを順に実行する。[音声操作](Audio.md)を進め、音声待ちを含むBlockの時間を引いて残りを次のBlockへ渡す |
| Block | 背景、各オブジェクト、UI命令を共通の時計で進め、最後にWaitを加える |
| オブジェクト | 表示内容と、指定時刻の位置・拡大率・回転・不透明度・揺れを組み合わせる |

## 一つの演出が画面に届くまで

例として、開始を0.3秒遅らせ、0.4秒かけてキャラクターを線形にフェードインさせます。

1. Inspectorで **Start Offset** を0.3、**Fade Duration** を0.4にします。Timelineのバーは0.3秒から0.7秒までを示します。
2. [CoreData](../Runtime/Godot/Block/CoreData.gd)がBlockの設定を値に変換し、[BlockPlayback](../Core/Block/BlockPlayback.gd)が開始時刻と所要時間を計算します。
3. Block開始から0.5秒の時点で、演出の経過時間は0.2秒です。[ObjectEffects](../Core/Effects/ObjectEffects.gd)が不透明度を0.5と求めます。
4. Godotが立ち絵・表情・追加パーツを[オブジェクトごとに合成](NodeObj.md)し、その結果に不透明度を適用します。パーツの重なりを保ったままキャラクター全体が現れます。

他に演出がなくWaitが1秒なら、次のBlockに進むのは1.7秒後です。フレームが境界を越えたら、超過分を次のBlockに渡します。Timelineの表示精度に合わせて再生時計を丸めることはありません。

## 保存と復元

[台本と設定](BookTextSync.md)を読み込むときは、Runtimeがファイルを開き、CoreがSectionごとのTXTとJSONを照合します。既定値に個別設定を重ね、IDとラベルで対応する演出を特定します。Runtimeが素材やUIを復元してGodotの編集用ノードを組み立てます。

素材は、Coreが参照IDやキャラクターのラベルを扱い、Runtimeが実際の画像やフォントを解決します。たとえば話者名の位置合わせでは、Godotが折り返し後の行幅を測り、Coreがその数値から座標を計算します。

## 再現性の範囲

進行順、演出の時刻、同じ入力に対する補間値、シーク後の背景やUI状態を共通の規則で決めます。Jitterの乱数、フォントの字形、独自シーンの描画は環境や更新間隔で変わる場合があります。Generalの内部処理やシェーダーにはGodotの機能を利用できます。

[Coreの技術資料](core/README.md) · [プロジェクト構成](ProjectLayout.md) · [ロードマップ](ROADMAP.md)
