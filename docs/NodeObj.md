# NodeObj の現状と使い方

Blockに組み込む際の配置・再生仕様は [NOVELICA Block仕様](Block.md) を参照。
Blockの初期実装は同仕様書の「実装と編集方法」を参照。以下はNodeObj単体の実装と操作方法を記載している。

## 引き継ぎとの照合

- 実環境は Godot 4.6.1、project.godot の指定は 4.6。プロジェクト設定を維持した。
- 移行前の control.tscn には Fg と未接続の SubViewport / TextureRect があった。
- TextureDisplay / LabelDisplay はパス定義だけだったため、今回最小構成で追加した。
- 既存の su / su / su_moo1、演出パラメータ、相対位置の計算式を維持した。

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
NodeObj 自身の size は従来どおり相対位置計算の基準となる。

VP は表示内容の自然サイズで描画する。キャラクターは base / Ex / Ac の最大サイズを使うため、
base が [clear] でも表情やアクセサリを切り取らない。
1px 画像は VP の最小寸法 2px に合わせて描画し、Output では元の寸法を維持する。

透明な合成画像の縁とフェードの色を保つため、NodeObjOutput.gdshader で
premultiplied alpha を扱い、Output の modulate.a を RGB と alpha の両方へ適用する。
参考: [Godot の CanvasItem シェーダー仕様](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html)、
[透明 SubViewport の alpha に関する公式リポジトリの報告](https://github.com/godotengine/godot/issues/99715)。

## Inspector での操作

1. `tests/fixtures/NodeObj.tscn` を開き、Bg/NodeObj を選択する。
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
Fade / Slide の再トリガーではその演出の古い Tween を停止する。

`Q Decay Enabled`（`q_decay_enabled`）は初期値オン。オンでは従来の指数減衰を使い、
各軸のDurationで停止する。オフではGainを保ったサイン波で揺れ、各軸のDurationに
最も近いゼロ交差時刻 `round(Duration × 2 × Frequency) / (2 × Frequency)` で止める。
中間値は後ろへ丸める。短いDurationが0秒へ丸められた軸は揺れない。
Frequencyが0なら変位は0のまま、指定Durationを保持する。
減衰なしではJitterをオフにし、Jitterの設定欄は編集不可とする。
共通の計算は `Runtime/Godot/Effects/QuakeMotion.gd` にまとめ、Blockのタイムラインにも使用する。

## 検証

Godot 4.6.1 で実行済み。

```sh
godot --headless --path . --script tests/test_node_obj.gd
godot --headless --path . --script tests/test_quake.gd
godot --path . --resolution 1920x1080 --script tests/test_node_obj.gd
```

後者は実描画も検証し、通常表示と半透明表示を /tmp/novelica-nodeobj-full.png と
/tmp/novelica-nodeobj-fade.png に保存する。macOS のこの環境では godot の代わりに
/Applications/Godot.app/Contents/MacOS/Godot を使用。

検証対象は既存姿勢、演出の重ね合わせ、再トリガー、複数インスタンスの独立性、
種類切替、サイズ変更、保存・再読み込み、重なるレイヤーと半透明ピクセルの描画。
エディタモードで同じ回帰検証も実施。隔離コピーでは NodeObj のベースシーン保存後に
control を再読み込みし、既存キャラクター設定が保持されることも確認した。
通常のエディタ起動でも、一時 EditorPlugin から @tool のトリガー処理・演出終了・
新規インスタンスの子の保存設定・シーン保存を検証した。
`--editor --script` を併用したテストでは終了時に RID 解放警告が出たが、
通常エディタ起動では再現しなかった。headless での保存時には、描画を伴う
サムネイル取得の警告が出るが、シーン保存と検証は成功している。

## 継続開発時の留意点

- 既存の quake_ease_type / _get_ease_progress は保持しているが、引き継ぎ時と同様、
  現在の Quake の減衰計算には使っていない。
- VP は通常 `UPDATE_WHEN_VISIBLE` で、合成結果が使われるときに更新する。Block管理下では
  生成時と再表示時に `UPDATE_ONCE` で最初の1フレームを描画し、`frame_post_draw` で通常更新に戻す。
  `replace_content()` で表示物を直接設定し、初期の仮表示は作らない。単体で使う場合は従来どおり
  `obj_type` から表示物を用意する。素材の解像度とobj単位の合成方法は維持している。
- 動作確認は 4.6.1。引き継ぎに記載された 4.5.1 での検証は未実施。
