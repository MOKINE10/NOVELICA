# Sectionの進行と頭出し

## 境界

| 実装 | 担当 |
| --- | --- |
| `Runtime/Godot/Book/SectionCoreData.gd` | Section ID、自動進行設定、順序付き Segment / Block ID、obj ラベルと Layer を値データへ変換 |
| `Core/Section/SectionModel.gd` | Segment 間の ID 重複と各 Segment の検証、Seek の背景参照元を Segment / Block の添字で選択 |
| `Core/Section/SectionPlayback.gd` | 現在位置・時計・時間配分、自動/手動遷移、Segment 開始・更新・Section 完了の指示、古い指示の無効化 |
| `Runtime/Godot/Book/Section.gd` | Node の表示と処理権の切り替え、Texture の解決・引き継ぎ、Segment への接続、シグナル、編集・保存ガード |

CoreとAdapterの間ではID、数値、真偽値、配列、辞書を使う。

Sectionの名前と並び順は編集用。Section IDとNext Sectionの参照先は[Book](CoreBook.md)が検証する。

## データと進行手順

進行と検証に使う入力の構造を示す。

```text
{
  section_id: String,
  auto_advance: bool,
  segments: [
    { segment_id: String, blocks: [
      { block_id: String, objects: [{ label: String, layer: int }, ...] },
      ...
    ] },
    ...
  ]
}
```

1. `start(data, index)` が入力を検証・複製し、開始位置と時計を初期化する。
2. `next_command()` が `start_segment` を1件返す。Adapter が背景を解決し、Segment の表示・開始を行って `acknowledge_start(token)` を返す。
3. `advance_segment` には渡す delta を含む。Adapter は Segment を進め、実際に増えた `segment.elapsed` と子の再生・完了状態を `acknowledge_advance()` に返す。
4. Core が消費時間を Section の時計へ加算し、余剰 delta と子の状態から次の指示を決める。全 Segment の終了で `finished`、子が完了せず止まった場合は `stopped` を返す。
5. 通常フレームは `begin_frame(delta)` で渡し、指示がなくなるまで処理する。

開始時にも時間0の更新を行う。Section は Segment の総時間を事前に固定せず、実際の消費時間を受け取る。これにより、同一背景による待ち時間の省略や UI の有無を下位の Block / Segment が反映できる。全体終了後の余剰時間を Section の経過時間に加えない。空 Section、空 Segment、連続する0秒 Segment も有限回で処理する。

## 自動進行・手動進行・Seek

- `auto_advance=true` なら完了した Segment から次へ進み、余剰 delta を繰り越す。再生中の設定変更も反映する。
- `auto_advance=false` なら子が完了しても Section は再生中のまま待つ。待機時間は `elapsed` に加算しない。Next は次の Segment を時間0から開始する。空 Segment でも1回の Next で1段階進み、最後の Segment の後も Next で Section を完了する。
- Seek は選択位置から時計を0にして再生する。背景参照元は、それ以前の最後の Block。空 Segment は飛ばし、その Block の `bg_image=null` は背景を消す指定として扱う。先行 Block がなければホストから受け取った初期背景を使う。
- Core は背景の参照元の添字だけを返し、Texture は Adapter が取り出す。Book 全体の経路と Seek の復元順は、[Book](CoreBook.md) が決める。UI 状態の取得・適用は Adapter に残る。
- 下位 Segment の単独再生への切り替えは Section の時計を保持して停止する。プレビューへの切り替えは時計を0へ戻す。

## イベント中の制御

Segment と同様、指示を1件ずつ実行・確認する。停止・再開始・Seek・プレビューは generation / token を更新し、以前の再生から戻ってきた処理を無効にする。子の初期化中に停止した場合は、古い `segment_started` を後から通知しない。イベントから再開始しても古い delta を新しい再生へ適用しない。

子の完了 signal 内で Next が呼ばれる場合、子の更新結果がまだ Section に返っていない。その Next は1件だけ保留し、現在の指示の消費時間を確定してから次の Segment を開始する。この場合も古い余剰 delta は新しい Segment へ渡さない。処理途中の再入 `begin_frame()` は受け付けない。

`playing`、`completed`、`current_index`、`elapsed` はSectionノードからも参照できる。再生操作には`play()` / `stop()` / `advance()` / `next_segment()` / `seek_segment()` / `preview_segment()` を使う。

[Coreの目次](README.md) · [実装](../../Core/Section/)
