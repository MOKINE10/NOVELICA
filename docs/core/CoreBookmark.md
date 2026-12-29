# ブックマーク

[Bookmark.gd](../../Core/Book/Bookmark.gd) は、途中から再開するための状態を定めます。使い方は[ゲームの画面とブックマーク](../Game.md#ブックマーク)を参照してください。

## 控える時点

Segmentの開始直前、On Startを実行する前に、変数と回答を控えます。以前の版は、クリックで読み進めるSegmentの途中のBlockでも控えていました。そのブックマークは、今も途中のBlockから再開します。保存するときは、最後に控えた値を使います。

再開すると、控えた時点から同じ手順を実行します。On Startの計算もそこで行われるため、二重には数えません。例外はSystemの変数です。過去の値に戻らないので、控えた後に済んだ計算を `merge_done` で回答に加え、再開後に繰り返さないようにします。

## 状態

| 項目 | 内容 |
| --- | --- |
| `book_id`、`section_id`、`segment_id` | 場面 |
| `block_id`、`block_index` | Blockの途中から始める場合だけ。先頭なら空欄と0 |
| `path` | Sectionの先頭から現在までに通ったSegmentのID。分岐の復元に使う |
| `variables`、`answers` | 控えた値。Systemの変数は含まない |
| `entry` | Sectionに入った時点の状態。直前のBlockのID、継続中のBGMとAmbient、音の通し番号 |
| `ui` | Sectionに入った時点で、作品が変えていたUIの表示と色 |

Section内の背景、立ち絵の姿勢、曲の位置、UIは保存しません。`entry` と `ui` を起点に、シークと同じ計算で求めます。Blockの途中から始めるときは、`BookModel.seek_commands(section, segment, block)` で先行BlockのUIを、`AudioState.enter(plan, time)` で音を復元します。先行Blockの声とSEは鳴らしませんが、始めるBlockに先行して鳴る声は残します。

JSONの数値には整数と小数の区別がないため、`encode` は整数と等しい小数を `{"$float": 10}` と書きます。変数の整数除算の結果を変えないためです。

## 作品を更新した後

`locate` は次の順に場面を探します。

1. 同じSectionのSegment。なければ、ほかのSectionへ移した同じIDのSegment
2. SegmentがなければSectionの先頭
3. BlockがなければSegment内の同じ番号のBlock
4. Sectionもなければ失敗

型が合わなくなった変数と、壊れた個別の値は捨て、初期値を使います。別のBookの状態、新しい版の状態、必要な項目が欠けた状態は `problem` が拒みます。

[Coreの技術資料](README.md) · [テスト](../../tests/test_core_bookmark.gd)
