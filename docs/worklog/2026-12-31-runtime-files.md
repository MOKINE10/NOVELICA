# UIデータの書き出し

[仕様](../Game.md#書き出す)・[互換性](../CorePortingLog.md#uiデータの書き出し)

モバイルで編集用データと一緒に作品別スタイルが除外され、共通スタイルに戻っていた。NOVELICA BlockにRuntimeFilesを登録し、プリセットの除外対象でも実行用JSONを追加する。プラグインを無効にした場合はこの追加処理は動かない。

Godot 4.6.1の検証コピーでmacOS、Android、iOSそれぞれを --export-pack し、別フォルダで次のテストを実行。3環境で9ファイルの内容一致と編集用4ファイルの除外を確認。非公開作品のコピーでもiOS用パックで専用フォント、つまみ画像、ボタン寸法を確認。実機での再生は未確認。

```sh
godot --headless --main-pack "$PACK" --script "$SOURCE/tests/test_export_files.gd" -- "$SOURCE"
```

PACKは出力したPCK、SOURCEはサンプルプロジェクトの絶対パス。検証用の実行環境にホスト向けの拡張を配置しておく。
