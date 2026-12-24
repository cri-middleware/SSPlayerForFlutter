# Changelog

All notable changes to `ssgen_flutter` are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and the package adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [7.0.0] - 2026-12-24

### Changed
- **SpriteStudio-SDK 7.0.0**, through `ssgen_dart`.
- **Two kinds of data no longer convert**, and the error names the parts: a part using SpriteStudio's
  deprecated per-part Inheritance Settings, and a text part set as a mask. Both used to convert and
  then draw differently from SpriteStudio. For the first, run "Convert Deprecated Features To Ver.6
  Compatible." in SpriteStudio; for the second, use a shape or Mask part as the mask.

## [7.0.0-beta.2] - 2026-12-02

### Added
- pub.dev shows an example on the Example tab, and links the documentation from the sidebar.

## [7.0.0-beta.1] - 2026-11-18

### Added
- **First release.** Live reload for a running app: save a `.sspj` and see it update. The
  `sswatch` runner watches `SpriteStudio_Source/`, reconverts what went stale and pushes the fresh
  pack into the running app over the Dart VM Service.

[7.0.0]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssgen_flutter-v7.0.0
[7.0.0-beta.2]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssgen_flutter-v7.0.0-beta.2
[7.0.0-beta.1]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssgen_flutter-v7.0.0-beta.1
