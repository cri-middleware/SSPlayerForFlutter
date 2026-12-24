# Changelog

All notable changes to `ssplayer_flame` are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/), and the package adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [7.0.0] - 2026-12-24

### Changed
- **Independently played instance and effect parts move only while the component's player plays**, as
  in `ssplayer_flutter` 7.0.0. They used to keep running under `pause()`.
- **The start frame's events wait until playback moves.** After `pause()` right after `play()`, the
  game loop still brought the start frame's user data, signals and audio. Now they come once, on the
  first tick after `resume()`.

### Fixed
- Instance and effect parts show on the start frame when `pause()` or `stop()` comes right after
  `play()`.

## [7.0.0-beta.2] - 2026-12-02

### Added
- pub.dev shows an example on the Example tab, and links the documentation from the sidebar.
- The README opens with a link to the live Web demo.

### Fixed
- pub.dev lists Android, iOS, Linux, macOS, Web and Windows; it had detected Web alone.
- The README's example shows Ringo's whole body; `position: size / 2` had put its head above the
  top edge.

## [7.0.0-beta.1] - 2026-11-18

### Added
- **First release.** The Flame adapter for `ssplayer_flutter`: `SpriteStudioComponent`, a Flame
  `PositionComponent` driven by the Flame game loop (external clock) rather than its own ticker.
- **Buttons** (`SpriteStudioButtonComponent`): a `SpriteStudioComponent` whose states — hover, pressed,
  disabled, and a focus the game sets — play the sections `ssplayer_flutter`'s UI state rule calls for,
  and that can take taps and hovers on named parts only.

[7.0.0]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssplayer_flame-v7.0.0
[7.0.0-beta.2]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssplayer_flame-v7.0.0-beta.2
[7.0.0-beta.1]: https://github.com/cri-middleware/SSPlayerForFlutter/releases/tag/ssplayer_flame-v7.0.0-beta.1
