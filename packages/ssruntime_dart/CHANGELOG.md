# Changelog

All notable changes to `ssruntime_dart` are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and the package adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [7.0.0] - 2026-12-24

### Changed
- **SpriteStudio-SDK 7.0.0**: the build hook fetches `libssruntime` from that release.
- **The start frame's events wait until playback moves.** `SsRuntime.update` no longer reports them
  while `pause` or `stop` holds a start; the first update after `resume` does, once.

### Fixed
- An effect part keeps going when a crossfade or a track switch changes only its independent
  playback. It used to start over.
- A color or cell override with the `OverwriteOnNextKeyframe` priority, set on a start frame that has
  a key, is kept when a frame is built before the first update.

## [7.0.0-beta.2] - 2026-12-02

### Added
- pub.dev shows an example on the Example tab, and links the documentation from the sidebar.
- Doc comments for every member of `SsRuntime` and for the `framedata` and `effect_draw_plan`
  libraries.

### Fixed
- On the web, a browser with WebAssembly SIMD loads the SIMD build of the runtime; every browser
  had loaded the build without SIMD.
- On macOS, the build hook runs again only when the library it reads changes; it had rerun on every
  build.

## [7.0.0-beta.1] - 2026-11-18

### Added
- **First release.** `dart:ffi` `@Native` bindings for `libssruntime` (the SpriteStudio-SDK Rust
  runtime), plus the flatc `FrameData` / `EffectDrawPlan` accessors and the `dart:js_interop` web
  backend.
- **Native delivery via Dart native assets**: the runtime is bundled automatically, with no
  CocoaPods and no vendored framework.

[7.0.0]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssruntime_dart-v7.0.0
[7.0.0-beta.2]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssruntime_dart-v7.0.0-beta.2
[7.0.0-beta.1]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssruntime_dart-v7.0.0-beta.1
