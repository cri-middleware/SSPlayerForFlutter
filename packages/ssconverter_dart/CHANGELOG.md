# Changelog

All notable changes to `ssconverter_dart` are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and the package adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [7.0.0] - 2026-12-24

### Changed
- **SpriteStudio-SDK 7.0.0**: the build hook fetches `libssconverter` from that release.
- **Two kinds of data no longer convert**, and the error names the parts: a part using SpriteStudio's
  deprecated per-part Inheritance Settings, and a text part set as a mask. Both used to convert and
  then draw differently from SpriteStudio. For the first, run "Convert Deprecated Features To Ver.6
  Compatible." in SpriteStudio; for the second, use a shape or Mask part as the mask.

## [7.0.0-beta.2] - 2026-12-02

### Added
- pub.dev shows an example on the Example tab, and links the documentation from the sidebar.

### Fixed
- On macOS, `dart run ssconverter_dart:ssconvert` no longer prints `File modified during build.
  Build must be rerun.` on every run: the build hook runs again only when the library it reads
  changes.

## [7.0.0-beta.1] - 2026-11-18

### Added
- **First release.** `dart:ffi` bindings for `libssconverter` (host-only): the `ssconvert` CLI
  and the `SsConverter` library, which turn `.sspj` / `.ssae` projects into the `.ssab` pack the
  player loads. Desktop only.

[7.0.0]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssconverter_dart-v7.0.0
[7.0.0-beta.2]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssconverter_dart-v7.0.0-beta.2
[7.0.0-beta.1]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssconverter_dart-v7.0.0-beta.1
