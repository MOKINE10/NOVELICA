# 曲を止めるFunctionの実装

[設計](2026-12-30-music-stop-function-design.md)・[Function一覧](../Interaction.md)・[音声操作と試し方](../Audio.md#入力に合わせて曲を止める)・[互換性](../CorePortingLog.md#曲を止めるfunction)

クリック直後から画面と並行して音量を下げるため、BGM StopとAmbient Stopを追加した。既存の音声操作と同じ補間を使う。Segmentの最初のBlockより前に入力待ちがある場合は、On Startを実行する前の曲を用意する。呼び出し先の経過時間は呼び出し先だけで数える。

## 確認

Godot 4.6.1で作業ツリーのコピーを使用。tests/test_*.gd 全84本が終了コード0。追加後のtest_core_audio、test_functional、test_interactionも個別に再実行した。

- Wait Input回答から0.05秒後のAudioStreamPlayerの音量、画面FadeとCall Segmentをまたぐ1秒の停止、9カーブ、上書き、同曲Play、無音、速度と一時停止を確認。
- 1秒のStopから画面Fade 0.2秒とWait Timer 0.1秒を経た時点で、通し再生、シーク、ブックマーク再開のいずれも残り0.7秒、音量0.7。前後移動、未選択Route、即停止、入力値検査、Bookの往復も確認。
- コピーでeditor_functional_reviewを一時プラグインとして実行。両方の追加、編集、複製、Undo、シーン保存とBook再読込が成功。実画面のキャプチャで両方の1.0 sとLog 1の並びを確認。
- ヘッドレス実行時に証明書取得と一部のMP4読込、エディタで空のノード名と終了時のリソースに関するログあり。映像の実再生、全エディタレビュー、実機の聴感は未確認。

## 次の確認

FunctionalDemoの最初のクリックで、見出しに入る前からBGMが消え始めることを耳で確認する。シーク先の計算に利用者が実際に入力を待った秒数は含めない。A01側の変更は別作業。
