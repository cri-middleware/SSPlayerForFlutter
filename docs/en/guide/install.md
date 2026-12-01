# 📥 Installation

How to add SpriteStudio Player for Flutter to your app. The native runtime (`libssruntime`) is
delivered automatically through Dart **native assets** — there is no CocoaPods, framework, or
`DynamicLibrary` path to configure, and no Rust toolchain to install.

## Supported environment

| Item | Details |
|---|---|
| Flutter / Dart | **Flutter 3.47+ / Dart 3.13+** (native assets is default-on from 3.38; the flutter_gpu backend sets the 3.47 floor). `ssplayer_flutter`'s `environment:` enforces it, so `flutter pub get` tells you if yours is older |
| Platforms | [The table below](#supported-platforms) |
| SpriteStudio | Projects made in SpriteStudio 7.6 or later |
| Native toolchain | None — the native runtime is downloaded prebuilt by the `ssruntime_dart` build hook |

### Supported platforms

| Platform | CPU |
|---|---|
| Android | arm64-v8a / armeabi-v7a / x86_64 |
| iOS | arm64 (simulator: arm64 / x86_64) |
| macOS | arm64 / x86_64 |
| Windows | x64 / ARM64 |
| Linux | x86_64 / aarch64 |
| Web | WebAssembly (developer preview) |

## Add the dependency

Add `ssplayer_flutter` from [pub.dev](https://pub.dev/packages/ssplayer_flutter), and the converter as a
dev dependency:

```bash
flutter pub add ssplayer_flutter
flutter pub add --dev ssconverter_dart
```

`ssruntime_dart`, the runtime bindings underneath, comes with it.

What else to add depends on what you use:

| For | Add |
|---|---|
| [Flame Integration](flame.md) | `flutter pub add flame ssplayer_flame` |
| [Live Reload](live-reload.md) | `flutter pub add --dev ssgen_flutter` |

> [!NOTE] The web target
> The web runtime ships inside `ssplayer_flutter`. Call `await loadSsRuntime()` once before
> `runApp`; on the other platforms it does nothing.

> [!TIP] Developing the core?
> Building `libssruntime` from Rust source, or hacking on the Player itself, is covered separately
> in the [Build Guide](../development/build.md) — app users never need it.

## Verify

Import `ssplayer_flutter` in your app (`import 'package:ssplayer_flutter/ssplayer_flutter.dart';`) and
confirm `flutter pub get` resolves and the app builds. The native library is fetched and embedded on the first build; no extra
setup.

## Next steps

- [Quick Start](quickstart.md) converts your SpriteStudio project (or the Ringo sample) and plays it in a
  widget. With an `.ssab` already in hand, start at its step 2.
- Every way to convert is on [Preparing Assets (`.sspj` → `.ssab`)](conversion.md).
