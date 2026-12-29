# 曲を止めるFunction（BGM Stop、Ambient Stop）の仕様

- 日付・担当：2026-12-30・設計はClaude Code。実装は別の担当に引き継ぐ
- 状態：**未実装**。利用者は「Fadeに入れず、別のFunctionにする」ことを決めた。細部はこの文書での提案
- 基準：`main` の `v3.0.0-alpha.12`（`b9d0cad`）

## 目的

クリックと同時に、曲をフェードアウトさせ始める。今は、Segmentの前後のFunctionから音を操作できない。そのため、A01のアイキャッチは次の順になる。

`Wait Input` → `Fade`（画面、0.2秒）→ `Call Segment` → `EyeCatch` の先頭の **BGM Stop**（1.0秒）

曲は、画面のFadeが終わってから消え始める。`EyeCatch` は8か所で共用なので、長さも場所ごとに変えられない。

## 使い方

On StartとOn Endの **+ Add Function** に、2つを加える。

| Function | 設定 | 初期値 |
| --- | --- | --- |
| **BGM Stop** | **Fade Duration**、**Fade Curve** | 0秒（即時）、`Linear` |
| **Ambient Stop** | 同じ | 同じ |

- 名前、設定、カーブの種類、入力欄の並びは、[Segmentの音声操作](../Audio.md#操作とフェード)と同じにする。Fade Curveは、Fade Durationが0より大きいときに出す。
- **待たずに次のFunctionへ進む。** フェードは、後に続くFunction、呼び出したSegment、次のSegmentの間も続く。
- 鳴っていなければ何もしない。すでにフェード中なら、その時点の音量から新しい指示に切り替える。音声操作のStopと同じ規則にする。
- Play、Volume、Voice、SEは、今回は加えない。

保存の形（案）：

```json
{"action": "BGM Stop", "fade_duration": 1.0, "fade_curve": "Log 1"}
```

`fade_duration` は0以上の有限の数。`fade_curve` は[FadeCurve](../../Core/Audio/FadeCurve.gd)にあるもの。知らない値はエラーにする。

## 再生のきまり

- 通して再生したとき、シーク、前後への移動、ブックマークからの再開で、その後に鳴る曲を同じにする。シークで通り過ぎたStopは、その先で曲が止まった状態として扱う。
- 通らなかったRouteのStopは効かせない。
- 入力待ちの前に置いたStopは待つ前に、後に置いたStopは答えた後に始める。先のStopを、待っている間に始めない。
- 一時停止、再生速度の変更中のフェードは、今の音声操作のフェードと同じ扱いにする。
- Stopの後に同じ曲をPlayしたときも、音声操作のStopとPlayの関係に合わせる。
- 使っていない作品の再生、保存されるファイル、ブックマークは変えない。使った作品は、以前の版では読めない。

## コードの手がかり

読んで確かめた範囲で、動かしてはいない。より良い方法があれば変えてよい。

- **定義と検査**　[Functions.gd](../../Core/Interaction/Functions.gd)の `DEFAULTS` と `validate`。待たないFunctionなので、`Send Message` のように、指示を返してすぐ次へ進む形が近い。
- **実行**　[Segment.gd](../../Runtime/Godot/Book/Segment.gd)が、Coreの指示（`fade`、`call` など）を受ける所から、`audio_session` に渡す。
- **音の時計**　[AudioState.gd](../../Core/Audio/AudioState.gd)の `_apply` が、Stopの規則を持つ。同じ規則を使い、別に書かない。予定にない操作なので、`_drifted` を立てないと、次の `start` で予定の状態（`plan.initial`）に戻り、止めた曲がまた鳴るおそれがある。
- **シーク時の計算**　[AudioSchedule.gd](../../Runtime/Godot/Audio/AudioSchedule.gd)の `_steps` が、On StartとOn EndのFadeと呼び出しを順にたどる。ここで同じ `state` にStopを当て、`at.initial` を更新する。On Startに置いた場合は、そのSegmentの最初の状態に入るようにする。
- **音のない作品**　`audio_session` は `null` のことがある。
- **エディタ**　[Functions.gd](../../addons/novelica_block/Functions.gd)が入力欄を作る。`DEFAULTS` の順にメニューへ出る。Undo、TXTとの同期、Segmentの複製も確かめる。

## A01での使い方

エンジンの実装とは分けて、A01側の作業として行う。A01の編集は、利用者の指示を受けてから、控えを取って始める。

1. `Functional/EyeCatch` の中の **BGM Stop** を外す。残すと、呼び出した時点で新しい長さに切り替わってしまう。
2. 呼び出し元8か所のOn Endを、次の順にする。

`Wait Input` → `BGM Stop`（1.0秒、`Log 1`）→ `Fade` → `Call Segment`

長さは今の値で始め、必要な所だけ利用者が変える。呼び出し元のタイムラインにもともとあるBGM Stopは、変えない。

## 完了の条件

- 次のテストを加え、これまでのテストもすべて通る。
  - クリックの直後に音量が下がり始め、`Fade` と `Call Segment` の間も続き、指定の秒数で止まる
  - On StartとOn End、0秒、各カーブ、フェード中の上書き、鳴っていないとき
  - シーク、前後への移動、ブックマークからの再開で、通して再生したときと同じ曲の状態になる
  - 一時停止、再生速度の変更
  - 保存と読み戻し、間違った値のエラー、エディタでの追加とUndo
- [FunctionalDemo](../../Examples/FunctionalDemo.tscn)か短い自作のサンプルで、クリックと同時に消え始めることを、利用者が耳で確かめられる。A01の素材は入れない。
- 更新する文書：[Functionの一覧](../Interaction.md)、[Segmentの音声操作](../Audio.md)、[互換性の記録](../CorePortingLog.md)、[作業記録](README.md)。

コミットとプッシュは、利用者の指示を受けてから行う。
