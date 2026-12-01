# 📖 API リファレンス

クラスレベルの API リファレンスは、Dart のドキュメントコメントから
[`dart doc`](https://dart.dev/tools/dart-doc) が生成します。pub.dev が各パッケージのものを公開しているので、パッケージのページ（例: [`ssplayer_flutter`](https://pub.dev/packages/ssplayer_flutter)）の **API reference** から開けます。

## ローカルで生成する

```bash
# このリポジトリの clone の packages/ssplayer_flutter/（または任意のパッケージ）で
dart doc --output build/api
# 出力: build/api/index.html
```

## 主なエントリポイント

- **`SpriteStudioAnimation`** —— アセットキーから、プレイヤーを自分で持たずに置けるウィジェット。[クイックスタート](guide/quickstart.md) を参照。
- **`SpriteStudioPlayer`** —— トランスポート / イベント。[再生とイベント](guide/playback.md) を参照。
- **`SpriteStudioView`** —— 自分で持つプレイヤーを描く `RenderBox` ウィジェット。[再生とイベント](guide/playback.md#プレイヤーを自分で持つ場合) を参照。
- **`SpriteStudioComponent` / `SpriteStudioButtonComponent`**（`ssplayer_flame`）—— Flame アダプタと、それで作るボタン。[Flame 連携](guide/flame.md) を参照。
- **`SpriteStudioPartAnchor` / `SpriteStudioAnchorHidden` / `SpriteStudioAnchorMirror`** —— パーツにウィジェットを追従させる。[パーツトラッキング](guide/part-following.md) を参照。
- **`SsPartQuad`** —— 描かれているとおりのパーツの輪郭（`SpriteStudioPlayer.partQuad` / `hitTestPart`）。[パーツトラッキング](guide/part-following.md#パーツの輪郭) を参照。
- **`SsRootTransform`** —— プレイヤー単位の反転 / オフセット / スケール（`flipX` / `flipY` / `offset` / `scale`）。[再生とイベント](guide/playback.md) を参照。
- **`SpriteStudioStateView` / `SpriteStudioHitRegion` / `SsUiState`**（`package:ssplayer_flutter/ui.dart`）—— ボタンの中のアニメ。[ボタンと UI の状態](guide/buttons.md) を参照。
- **`SsBlendOp` / `SsOverridePriority` / `PartNameTable`** —— パーツオーバーライド。
  [パーツオーバーライド](guide/part-overrides.md) を参照。
- **テクスチャ差し替え** —— `SpriteStudioPlayer.setCellmapTexture` / `cellmapTextureOverride` /
  `replaceableTextureNames`。低レベルの **`TextureRegistry`** が土台。
  [テクスチャ差し替え](guide/textures.md) を参照。
- **`SsAnimeInfo`** —— `.ssab` バイト列からアニメーション / セルマップ / セル / 外部テクスチャ名を列挙。
- **`SsConverter` / `ssconvert`**（`ssconverter_dart`）—— [アセット準備](guide/conversion.md) を参照。
