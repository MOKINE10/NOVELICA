# プレイヤーの設定

言語、再生速度、文字速度は、読む人が選ぶ設定です。作品全体で一つだけあり、Bookではなく `NovelicaSettings` が持ちます。どのBookにも同じ設定が効き、Bookのないタイトル画面や設定画面からも変えられます。

| 設定 | 値 | 効く範囲 |
| --- | --- | --- |
| `text_speed` | 1秒あたりの文字数。0は一度に表示 | [クリックで読み進める](Segment.md#クリックで読み進める)Segment |
| `speed_level` | −3〜3の[7段階](BookPlayback.md#再生速度と一時停止) | 自動で進むSegment |
| `language` | [言語コード](Translation.md)。空欄は元の言語 | 台詞、UI、画像、動画 |

```gdscript
var settings := NovelicaSettings.shared()
settings.text_speed = 40.0
settings.text_speed_changed.connect(func(characters): print(characters))
```

シグナルは `text_speed_changed`、`speed_changed`、`language_changed` です。[文字速度と再生速度のスライダー](UI.md#再生の操作部品)を置けば、スクリプトなしで変えられます。

## 初期値

**Project Settings → Novelica → Settings** で決めます。文字速度の初期値は25文字/秒です。

自動で進むSegmentで文字を一文字ずつ出すときは、読む人の設定ではなく、この初期値を使います。読む人によって場面の長さが変わらないようにするためです。

選んだ設定はまだ保存しません。ゲームを開くたびに初期値へ戻ります。
