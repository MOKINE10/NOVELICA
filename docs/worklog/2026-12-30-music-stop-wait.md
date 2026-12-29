# 曲の停止完了を待つ

[音声操作](../Audio.md#入力に合わせて曲を止める)・[互換性](../CorePortingLog.md#曲を止めるfunction)

BGM StopとAmbient Stopに既存のAudio Controlと同じWait for Completionを追加。初期値はオフ。オンのときは音声時計の残り時間を使い、画面Fadeなどを直列に実行する。再生していない曲は待たない。

Godot 4.6.1のコピーでtest_functional、test_core_audio、test_interaction、test_bookmarkが通過。1秒のStopの後に0.2秒の画面Fadeを置き、1.1秒時点で画面Fadeが半分になること、シークと無音時の動作を確認。エディタの実画面でチェック欄を確認。実際の聴感は未確認。
