# 読者の設定

音量、文字速度、再生速度、言語などは、読む人が選ぶ設定です。作品全体で一つだけあり、Bookではなく `NovelicaSettings` が持ちます。どのBookにも同じ設定が効き、Bookのないタイトル画面や設定画面からも変えられます。

| 設定 | 値 | 効く範囲 |
| --- | --- | --- |
| `text_speed` | 1秒あたりの文字数。0は一度に表示 | [クリックで読み進める](Segment.md#クリックで読み進める)Segmentの最後のBlock |
| `speed_level` | −3〜3の[7段階](BookPlayback.md#再生速度と一時停止) | 自動で進むSegment |
| `language` | [言語コード](Translation.md)。空欄は元の言語。[端末に合わせる](Translation.md)こともできる | 台詞、UI、画像、動画 |
| `set_volume(種類, 値)` | 0〜100%。種類は `Master`、`BGM`、`Ambient`、`Voice`、`SE`、`Video` | 作者が決めた音量に掛ける。Masterはゲームの音すべて |
| `fullscreen` | true、false | ゲームの窓 |
| `ui_scale` | 80〜130% | 物語に重ねる本文のウィンドウとUIの大きさ。作者が決めた[UI Scale](Game.md#画面の大きさに合わせる)に掛ける |
| `set_override(…)` | [演出の上書き](#演出の上書き) | 選んだ種類のオブジェクト |

```gdscript
var settings := NovelicaSettings.shared()
settings.text_speed = 40.0
settings.text_speed_changed.connect(func(characters): print(characters))
```

シグナルは `text_speed_changed`、`speed_changed`、`language_changed`、`volume_changed`、`fullscreen_changed`、`ui_scale_changed`、`overrides_changed` です。どれが変わっても `changed` が届きます。[画面の部品](Game.md#画面の部品)を置けば、スクリプトなしで変えられます。

音の種類ごとに、`NOVELICA_BGM` のようなオーディオバスを再生時に作ります。エディタでは音量の設定を使いません。Generalのシーンが自分で鳴らす音には、Masterだけが効きます。

## 初期値

**Project Settings → Novelica → Settings** で決めます。文字速度の初期値は25文字/秒、音量は100%です。

自動で進むSegmentで文字を一文字ずつ出すときは、読む人の設定ではなく、この初期値を使います。読む人によって場面の長さが変わらないようにするためです。

## 演出の上書き

作品を書き換えずに、ある種類のオブジェクトの見え方をまとめて変えられます。たとえば、すべてのMain Textの揺れを一つのボタンで切れます。

```gdscript
book.set_override("main_text", "quake_enabled", false)   # 揺れを切る
book.clear_override("main_text", "quake_enabled")        # 作者の設定に戻す
```

種類は `main_text`、`sub_text`、`character`、`image`、`video`、`general` です。`all` はすべてに効き、種類ごとの指定があればそちらを優先します。`NovelicaSettings` にも同じ関数があり、Bookのない画面から使えます。

| 対象 | 項目 |
| --- | --- |
| すべて | `fade_enabled`、`slide_enabled`、`quake_enabled`、`q_gain_x`、`q_gain_y`、`q_jitter`、`q_jitter_amount` |
| Main TextとSub Text | `font_size`、`font_color`、`bold`、`italic`、`line_spacing`、`letter_spacing`、`ruby_size`、`edge`、`edge_color`、`edge_size`、`shadow`、`shadow_color` |
| Main Text | `speaker_text_visible`、`window_rect_visible`、`window_color`、`window_fade_enabled` |

- 再生中に変えると、次のBlockから反映します。再生は止まりません。
- Blockの長さは作者の設定のままなので、声やBGMとの間隔は変わりません。
- 本文、開始時刻、素材、演出の長さのように、内容や進行に関わる項目は変えられません。
- Fadeを切っても、消えていくFade Outは残します。消えるはずの絵や文字が残らないようにするためです。
- 文字を大きくすると、長い台詞がウィンドウからはみ出すことがあります。

`NovelicaSettingToggle` の **Setting** を `Override` にすると、上書きのオン／オフのボタンになります。**Value** は上書きする値、**Apply When** はその値を使う側です。

## 保存

[NovelicaPlayer](Game.md)を使うと、選んだ設定を自動で保存します。Bookだけのゲームでは、最初に一度 `keep()` を呼びます。

```gdscript
NovelicaSettings.shared().keep()   # 前回の設定を読み、以後の変更を保存する
```

初期値と違う項目だけを書くので、作品の更新で初期値を変えると、選んでいない人には新しい初期値が使われます。`reset()` ですべて初期値に戻ります。
