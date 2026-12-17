# NodeObjと画面合成

[NodeObj](../Runtime/Godot/Obj/NodeObj.tscn) は表示内容を一枚の画像に合成し、位置や不透明度を適用するGodotのControlです。立ち絵をフェードするときも、顔や服のパーツ同士が透けるのを防げます。Blockでの編集は[演出とTimeline](Block.md)を参照してください。

## 構造

```text
NodeObj (Runtime/Godot/Obj/NodeObj.tscn, Runtime/Godot/Obj/NodeObj.gd)
├─ Output (TextureRect)
└─ VP (SubViewport)
   └─ DrawRoot (Control)
      └─ TextureDisplay / LabelDisplay / Fg
```

VP は透明背景で表示内容を合成する。内部の表示ノードは原点・等倍・回転なしとし、
Fade / Slide / Quake / flip は Output に適用する。
NodeObj 自身の size は相対位置計算の基準となる。

VP は表示内容の自然サイズで描画する。キャラクターは base / Ex / Ac の最大サイズを使うため、
base が [clear] でも表情やアクセサリを切り取らない。
1px 画像は VP の最小寸法 2px に合わせて描画し、Output では元の寸法を維持する。

透明な合成画像の縁とフェードの色を保つため、NodeObjOutput.gdshader で
premultiplied alpha を扱い、Output の modulate.a を RGB と alpha の両方へ適用する。
参考資料は[Godot の CanvasItem シェーダー仕様](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html)、
[透明 SubViewport の alpha に関する公式リポジトリの報告](https://github.com/godotengine/godot/issues/99715)です。

## Inspector での操作

1. [単体テスト用シーン](../tests/fixtures/NodeObj.tscn) を開き、`Bg/NodeObj` を選択する。設定を変更して保存する場合は、テストの初期値を保つため別名で保存する。
2. obj_pos_x / obj_pos_y / obj_scale / obj_rotation / flip_h / flip_v を設定する。
3. fade_trigger / slide_trigger / quake_trigger をオンにすると演出が始まり、トリガーは自動でオフになる。
4. キャラクター設定は Bg/NodeObj/VP/DrawRoot/Fg で編集する。
5. 新規作成時は Runtime/Godot/Obj/NodeObj.tscn をインスタンス化し、obj_type を選ぶ。
   texture は TextureDisplay.texture、label は LabelDisplay.text やフォント設定を編集する。

同じ obj_type の再読み込みでは保存済みの表示ノードを保持する。
obj_type を別の種類に切り替えると表示ノードを作り直すため、切り替え前の種類の設定は保持しない。
エディタで生成したノードはシーンに保存する。内部の表示設定を保存できるよう、
インスタンスの編集可能な子を有効にしている。

Slide 中も現在の位置計算に Quake の offset を加算する。
Quake 終了時には offset をゼロにし、現在の Slide 位置へ戻す。
NodeObj 自身の position は演出で変更しない。各軸はそれぞれの終了時刻で停止する。
Fade / Slide の再トリガーではその演出だけを再開する。Slide の移動先には再トリガー時点の位置・倍率・回転が使われる。

`Q Decay Enabled`（`q_decay_enabled`）は初期値オン。オンでは指数減衰を使い、
各軸のDurationで停止する。オフではGainを保ったサイン波で揺れ、各軸のDurationに
最も近いゼロ交差時刻 `round(Duration × 2 × Frequency) / (2 × Frequency)` で止める。
中間値は後ろへ丸める。短いDurationが0秒へ丸められた軸は揺れない。
Frequencyが0なら変位は0のまま、指定Durationを保持する。
減衰なしではJitterをオフにし、Jitterの設定欄は編集不可とする。
共通の計算は `Core/Effects/QuakeMotion.gd` にまとめ、Blockのタイムラインにも使用する。

## 単独再生と Block の共通化

`Core/Effects/ObjectEffects.gd` の `alpha()`、`apply_slide()`、`apply_quake()` を [Block](core/CoreBlock.md) と単独再生で共用する。表示位置と寸法は [CoreLayout](core/CoreLayout.md) を通して反映する。

- 単独再生では `Core/Effects/StandaloneEffects.gd` が Fade、Window Fade、Slide、Quake の経過時間を個別に保持する。各更新で進行中の演出が担当する値だけを返す。Main Text の通常 Fade は本文と話者、Window Fade は合成後の Output に適用する。
- Fade と Slide は開始時の値を保持する。Quake は再生中の設定変更も反映する。Jitter は乱数を使い、再現性を保証しない。
- 開始時刻0の Slide は移動先の姿勢を保持する。最初の正の経過時間から補間し、終了時刻ちょうどで移動先に到達する。 `_is_sliding` が消えるのは終端を越えた更新時。0秒の Fade は開始時の不透明度を設定し、最初の正の更新で完了する。
- 単独 NodeObj は `_process(delta)` で進む。`set_process(false)` で全演出の自動進行が止まる。手動再生には `begin_effects()` と `advance_effects(delta)` を使う。自動更新と手動更新は重ねない。
- `stop_effects()` は現在の Slide 位置を保ち、不透明度を1、揺れを0に戻して各演出の進行を破棄する。
- Block 配下の NodeObj は `_process()` で演出を進めない。通常の Block 再生は `BlockPlayback` が一括で計算した状態を `apply_effect_state()` で受け取る。

## 描画ノードの寿命

Blockの設定はシーンツリーに保持し、描画用のノードは選択中または再生中のBlockにだけ生成します。初回表示と再表示ではSubViewportを一度更新し、その後は表示中だけ更新します。停止と完了では最後の画面を保ちます。

次のBlockへ進むときは、背景とキャラクターの情報を引き継いでから前の表示を解放します。表情の切り替えに必要な直前の姿勢は新しいBlockで一時的に合成します。非表示のBlockで設定を参照するときは、描画ノードの代わりに `objects` を使ってください。
