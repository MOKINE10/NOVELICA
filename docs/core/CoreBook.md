# Bookの経路と再生制御

## 境界

| 実装 | 担当 |
| --- | --- |
| `Runtime/Godot/Book/BookCoreData.gd` | Book ID、First Section、Section ID / 名前 / Next、子階層の検証用データを値へ変換。Seek 時は対象 ID と動作を含む UI 命令の値を取り出す |
| `Core/Book/BookModel.gd` | Section ID・経路・子階層の検証、プレビュー位置、Seek で復元する命令の順序 |
| `Core/Book/BookPlayback.gd` | 経路のスナップショット、現在位置・時計・時間配分、自動/手動遷移、循環検出、Section 開始・更新・Seek・完了の指示、古い指示の無効化 |
| `Runtime/Godot/Book/Book.gd` | Node の表示と処理権、背景 Texture の引き継ぎ、Section への接続、UI 状態の取得・適用、シグナル、保存ガード、TXT 同期、Character Database |

CoreとAdapterの間ではID、数値、真偽値、配列、辞書を使う。

[UIの状態](CoreUI.md)は、対象IDごとの可視状態とRGBA配列で表す。Section 開始時の状態は UiState に保持し、先行命令は対象 ID と動作を含む値として再適用する。

## データと進行手順

入力の基本形は次のとおり。完全なコンテンツモデルではなく、進行・検証用の値データである。

```text
{
  book_id: String,
  first_section_id: String,
  auto_advance: bool,
  sections: [
    { section_id: String, name: String, next_section_id: String,
      auto_advance: bool, segments: [...] },
    ...
  ]
}
```

1. `start(data)` が入力を検証・複製し、ID と Section 添字の対応を作る。
2. `next_command()` が First Section または前 Section の Next を使って `start_section` を返す。Adapter が背景を引き継いで子を開始し、`acknowledge_start()` を返す。
3. `advance_section` の delta で子を進め、Adapter が実際に増えた `section.elapsed` と子の再生・完了状態を `acknowledge_advance()` に返す。
4. Core が消費時間を加算し、余剰 delta と自動/手動設定から次の指示を決める。終端で `finished`、子の中断で `stopped`、循環等のエラーで `failed` を返す。
5. 通常フレームは `begin_frame(delta)` で開始し、指示がなくなるまで処理する。

Section の総時間を事前に合算しない。下位の Block / Segment / Section が決める実際の背景・UI 待ち時間を反映し、Book 終了後の余剰時間は時計へ加えない。Section の名前とツリー順は経路を決めず、安定 ID を使う。First / Next の欠落はエラーにし、別の Section へ自動補正しない。

経路は Play / Seek 開始時のスナップショット。再生中の `auto_advance` 変更は反映する。手動モードでは Section が完了しても Book は再生中のまま待ち、待機時間を加算しない。Next で次の Section を時間0から開始し、終端でも Next で Book を完了する。最終 Section の表示を残す。

## Seek と UI 復元

`start_seek(data, section_index, segment_index)` は範囲と経路を検証する。無効な Seek は現在の再生を変えない。有効な場合は古い再生を無効化し、`seek_segment` に対象位置と先行 UI 命令の値と座標を含めて返す。

Seek 入力には、各 Block の UI 命令に対象 ID、動作、開始時刻、継続時間を含める。時刻と継続時間は Block Core の `UiTiming` で評価する。Core は対象より前の Segment / Block を再生順に巡り、各 Block 内では開始時刻順に命令を並べる。同時刻は宣言順を維持し、null と開始時刻が負の無効な同期命令を除外する。

UiState が UI をリセットして Section 開始時の状態を戻し、Book が選んだ命令を最終時刻まで適用する。Adapter は対象 ID を Control に対応付け、表示状態を反映する。先行 Section から引き継いだ UI 状態を保持し、Seek ごとに同じ Section 開始状態から復元する。背景参照元はSection Core が選択する。

子の Seek 中のイベントでは、Book は停止状態と以前の時計を保つ。`acknowledge_seek()` 後に Book の時計を0へ戻して再生を開始する。0秒で子が完了しても、Book の経路は次フレームまで進めない。Seek で `section_started` を追加通知しない。Seek Bar のドラッグ中は Adapter が Book へのフレーム入力を止め、選択範囲を維持する。

## 循環とイベント中の制御

1回の進行処理で同じ Section を同じ残り delta で再訪した場合、`Section cycle without elapsed time.` で停止する。時間を消費する循環は許可する。空 Book は1回の完了通知で終了する。

指示は1件ずつ確認し、Stop / Play / Seek / Preview の generation と token で古い処理を無効化する。開始中の停止後に古い `section_started` を通知せず、再開始や Seek 後に以前の delta を繰り越さない。

子の完了通知中の Next は、現在の消費時間を確定してから1回だけ実行する。Section 開始通知中の Next も同じ進行処理内で保留する。この経路で循環検出の履歴を消さないため、0秒 Section の開始・完了通知から Next を呼び続けても再帰や無限ループにならない。

[Coreの目次](README.md) · [実装](../../Core/Book/)
