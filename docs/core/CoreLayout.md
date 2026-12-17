# レイアウトと描画寸法

## 境界

| 実装 | 担当 |
| --- | --- |
| `Core/Layout/ObjectLayout.gd` | 各レイヤーを収める寸法、描画領域、中心点、相対座標の換算、拡大・回転・反転・Quake の適用値 |
| `Core/Layout/TextLayout.gd` | 固定 Window 内の本文・話者の領域、話者のフォントサイズ、計測済みの先頭行を使った横位置、Seek Bar の矩形 |
| `Runtime/Godot/Display/LayoutData.gd` | Vector2 と数値配列の相互変換、BlockEntry または NodeObj から変形値を取得 |
| `Runtime/Godot/Obj/NodeObj.gd`、`Runtime/Godot/Block/MainTextObj.gd` | SubViewport と表示先の設定、再生中の値を使った再配置。Block の演出フレームは全プロパティを受け取った後に一度だけ配置する |
| `Runtime/Godot/Display/`、`Runtime/Godot/Obj/NodeObjFg.gd` | 画像・ラベルの実寸、テーマ余白、本文の折り返しと行幅の計測、Control への反映 |
| `Runtime/Godot/UI/UILayer.gd` | 追従対象の Window を選び、キャンバス上の矩形を Core に渡して Seek Bar に反映 |

Core の入出力に Node、Resource、Vector2、Transform2D、Font は含めない。寸法は `[幅, 高さ]`、位置は `[X, Y]` で、座標の単位は論理ピクセル。配置用の状態は [ObjectEffects](CoreBlock.md) と同じ項目名を使う。

## 描画寸法

- 立ち絵の base / ex / ac は左上が共通。各レイヤーの幅と高さの最大値をそれぞれ採用する。表情がベースより大きいときや、ベースが透明なときも表示範囲を維持する。
- 画像は実寸、サブテキストは計測した最小寸法、General は指定の Capture Size を使う。General 内の表示ノードからの寸法通知で指定値は変えない。
- `render_size()` は自然寸法を切り上げて論理領域を各辺1以上、描画バッファを各辺2以上とする。回転・拡大の中心は丸める前の寸法の半分。1ピクセルの画像を反転しても余白は増えない。
- Main Text は Block 全体を描画領域にして、本文が Window の外に移動しても Window の境界で切り取らない。

## 座標と話者名

`placement()` は X と Y の各軸について次の式を使う。

```text
相対移動量 = (対象寸法 × 拡大率 + Block寸法) × 位置パラメータ / 1000
基準位置 = 原点 + 相対移動量
表示位置 = 基準位置 + Quake変位
```

通常の obj は自然寸法を中央に置いた左上が原点。合成後の画像を反転する。本文の原点は固定 Window の左上で、対象寸法は Window のサイズ。本文だけに符号付きの拡大率と回転を適用する。

本文領域は左右28、上68、下20の余白を取る。話者の固定位置は Window 内の (28, 14)。話者の文字サイズは本文の80%を四捨五入し、最小16とする。

`Align to Text Start` が有効な場合、Godot は折り返し後の1行目の幅、本文の実際の位置・幅、テーマの左余白と左右余白の合計を渡す。Core は余り幅と左右揃えから先頭位置を求め、保存された倍率・反転・回転を Window 中心まわりに適用する。最後に Speaker Offset X を加え、話者名と画像の両方に同じ横位置を適用する。Slide / Quake の途中値は使わない。Block のリサイズ時は新しい寸法を渡して再計算する。

フォント選択、字形の整形、改行や自動折り返し、最終描画はホスト側が担当する。他の描画環境で同じ位置を得るには同じ計測値が必要になる。

[Coreの目次](README.md) · [実装](../../Core/Layout/)
