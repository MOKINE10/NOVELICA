# Inspectorの区切り線

長い設定一覧で項目の境界を見分けやすくした。[Function](../Interaction.md#segmentのfunction)、Audio Controls、Arguments、Eventsの項目と、[Block](../Block.md)などの設定のまとまりを区切る。線の濃さと余白は InspectorDivider.gd で調整する。オブジェクト一覧は子の順序を使うので線はカードの内側に置く。[互換性の記録](../CorePortingLog.md#inspectorの区切り線)

Godot 4.6.1のコピーでFunctionalDemoのFunctionとBlockDemoのMain Textの境界を画面で確認。連続でシーンを切り替えると検証コードがBookを参照したため、BlockDemoを直接開き直して editor_inspector_order_review.gd がPASS。起動時の空ノード名エラーと終了時のRID・ObjectDB警告は以前から出ている。その他の一覧の全パターン、別テーマ、A01は未確認。
