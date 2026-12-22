import 'dart:typed_data';
import 'dart:ui' as ui;

import 'event.dart';
import 'render/part_override.dart' show PartNameTable;
import 'ssab/ssab.g.dart' as ssab;

/// The UserData / Signal / Audio events crossed on one `advance`, decoded from
/// the pack. Returned by [SsAnimeInfo.decodePassedEvents] and
/// dispatched per-event by [SpriteStudioPlayer].
typedef SsPassedEvents = ({
  List<SsUserData> userData,
  List<SsSignal> signals,
  List<SsAudioEvent> audios,
});

/// A label of one animation: its name and the frame it marks.
typedef SsLabel = ({String name, int frame});

/// The labels of one animation in frame order, and the frame range it was
/// authored with — what a section named by labels resolves against.
///
/// Not exported: the player and the UI adapter read it.
class SsLabelTable {
  SsLabelTable._(this.labels, this.startFrame, this.endFrame);

  /// In frame order. The pack keeps them sorted by name hash instead.
  final List<SsLabel> labels;

  /// The animation's own first and last frame — never a section's.
  final int startFrame;
  final int endFrame;

  /// The frame [label] marks, or null when the animation has no such label.
  ///
  /// `_start` and `_end` are the animation's first and last frame, as they are
  /// in SpriteStudio, where they are never in the label table.
  int? frameOf(String label) {
    for (final l in labels) {
      if (l.name == label) return l.frame;
    }
    return switch (label) {
      '_start' => startFrame,
      '_end' => endFrame,
      _ => null,
    };
  }
}

/// The label table of animation [name] in [info], or null when the pack has no
/// such animation.
///
/// Not exported, like [SsLabelTable].
SsLabelTable? labelTableOf(SsAnimeInfo info, String name) =>
    info._labelTable(name);

/// Read-only metadata about a `.ssab` animation pack, parsed directly from the
/// bytes via the Dart FlatBuffers accessors.
///
/// Useful before/after loading: enumerate the animation names to feed
/// [SpriteStudioPlayer.setAnimation], or list cellmaps to prepare textures.
/// (The Brain returns only computed local attributes; structural metadata like
/// names lives in the `.ssab`.)
class SsAnimeInfo {
  SsAnimeInfo(Uint8List bytes) : _root = ssab.SsAnimeBinary(bytes);

  final ssab.SsAnimeBinary _root;

  /// The animation-pack name.
  String? get packName => _root.name;

  /// Names of the animations in this pack (feed to `setAnimation`).
  List<String> get animationNames =>
      _root.animations
          ?.map((a) => a.name)
          .whereType<String>()
          .toList(growable: false) ??
      const <String>[];

  /// The authored design-canvas size (SpriteStudio `<canvasSize>`) of animation
  /// [name], in player-local pixels, or null when the animation is unknown or
  /// carries no canvas.
  ui.Size? canvasSize(String name) {
    final c = _animationByName(name)?.canvasSize;
    if (c == null) return null;
    return ui.Size(c.v1, c.v2);
  }

  /// The authored canvas of animation [name] placed around its origin, in
  /// player-local (Y-Down) pixels, or null when the animation is unknown or
  /// carries no canvas.
  ///
  /// The origin need not be the canvas centre: the pivot says where in the canvas
  /// it sits, normalized from the centre in editor space (Y-Up). A character
  /// standing on the ground is authored with pivot `(0, -0.5)`, the canvas's
  /// bottom edge, which puts this rect entirely above the origin. The runtime
  /// does not apply the pivot and its metadata does not carry it, so it is read
  /// here.
  ui.Rect? canvasRect(String name) {
    final anim = _animationByName(name);
    final c = anim?.canvasSize;
    if (c == null) return null;
    final w = c.v1, h = c.v2;
    final px = anim?.pivot?.v1 ?? 0.0, py = anim?.pivot?.v2 ?? 0.0;
    return ui.Rect.fromLTWH(-px * w - w / 2, py * h - h / 2, w, h);
  }

  /// Names of the cellmaps referenced by this pack.
  List<String> get cellmapNames =>
      _root.cellmaps
          ?.map((c) => c.name)
          .whereType<String>()
          .toList(growable: false) ??
      const <String>[];

  /// Names of the cells inside [cellmapName] (empty when the pack has no such
  /// cellmap). Together with [cellmapNames] this is the discovery pair a cell
  /// override needs — both names go to `setPartCellOverride` verbatim, and the
  /// cellmap name carries no `.ssce` extension here either.
  List<String> cellNames(String cellmapName) {
    for (final c in _root.cellmaps ?? const <ssab.CellMap>[]) {
      if (c.name != cellmapName) continue;
      return c.cells
              ?.map((cell) => cell.name)
              .whereType<String>()
              .toList(growable: false) ??
          const <String>[];
    }
    return const <String>[];
  }

  /// The texture-registry key for the cellmap named [cellmapName], or null when
  /// the pack has no such cellmap. This is the cellmap's pre-baked name hash —
  /// equal to `DrawBatch.texture_hash` — so a runtime whole-cellmap texture swap
  /// (`player.setCellmapTextureByHash(hash, image)`) targets the same key the
  /// loader registered under, without any Dart-side re-hashing (which would risk
  /// diverging from the Brain's FNV-1a).
  int? cellmapTextureHash(String cellmapName) {
    for (final c in _root.cellmaps ?? const <ssab.CellMap>[]) {
      if (c.name == cellmapName) return c.nameHash;
    }
    return null;
  }

  /// Names of the **external textures** — the texture *file* names (WITH
  /// extension, e.g. `common.png`) a TextureChange (`TCHG`) can bind. The
  /// converter fills this with every name a `TCHG` points at, including each
  /// cellmap's own image, so it is a superset. A distinct hash space from
  /// [cellmapNames] (see [textureHashForName]).
  List<String> get externalTextureNames =>
      _root.externalTextures
          ?.map((t) => t.name)
          .whereType<String>()
          .toList(growable: false) ??
      const <String>[];

  /// Every texture name a runtime replacement can target: [cellmapNames] (no
  /// extension) followed by [externalTextureNames] (with extension). Mirrors
  /// ForGodot's `get_cellmap_names`; all are legitimately replaceable via
  /// [SpriteStudioPlayer.setCellmapTexture].
  List<String> get replaceableTextureNames => <String>[
    ...cellmapNames,
    ...externalTextureNames,
  ];

  /// The [SpriteStudioPlayer.textures] registry key for [name], resolving a
  /// cellmap name FIRST (`common`) then an external-texture file name
  /// (`common.png`) — the two hash spaces `texture_hash` spans — or null when
  /// neither has it. Generalises [cellmapTextureHash] across both spaces
  /// (ForGodot's `get_cellmap_hash`); the pre-baked `name_hash` is returned
  /// verbatim (never re-hash on the Dart side).
  int? textureHashForName(String name) {
    for (final c in _root.cellmaps ?? const <ssab.CellMap>[]) {
      if (c.name == name) return c.nameHash;
    }
    for (final t in _root.externalTextures ?? const <ssab.ExternalTexture>[]) {
      if (t.name == name) return t.nameHash;
    }
    return null;
  }

  /// Image paths (for reference-mode textures), one per cellmap.
  List<String> get imagePaths =>
      _root.cellmaps
          ?.map((c) => c.imagePath)
          .whereType<String>()
          .toList(growable: false) ??
      const <String>[];

  /// The name of the animation at [index] in pack order — the index the Brain
  /// reports a source's animation by — or null when out of range.
  String? animationNameAt(int index) {
    final anims = _root.animations;
    if (anims == null || index < 0 || index >= anims.length) return null;
    return anims[index].name;
  }

  // --- Labels --------------------------------------------------------------

  SsLabelTable? _labelTable(String name) {
    final anim = _animationByName(name);
    if (anim == null) return null;
    final labels = <SsLabel>[
      for (final l in anim.labels ?? const <ssab.Label>[])
        if (l.name case final n?) (name: n, frame: l.time),
    ]..sort((a, b) => a.frame.compareTo(b.frame));
    return SsLabelTable._(labels, anim.startFrame, anim.endFrame);
  }

  // --- Events --------------------------------------------------------------

  // The passed-event indices the Brain reports are relative to the `events()`
  // list of the animation that fired them, so resolution is per animation.
  // Cache the last lookup: events are polled every frame that carries one,
  // almost always for the same animation until it is switched.
  String? _lastAnimName;
  ssab.AnimationData? _lastAnim;

  ssab.AnimationData? _animationByName(String name) {
    if (name == _lastAnimName) return _lastAnim;
    ssab.AnimationData? found;
    final anims = _root.animations;
    if (anims != null) {
      for (final a in anims) {
        if (a.name == name) {
          found = a;
          break;
        }
      }
    }
    _lastAnimName = name;
    _lastAnim = found;
    return found;
  }

  /// Decodes the events at [indices] — the raw indices the Brain reported for
  /// [animationName] (see [SpriteStudioInternalPlayer.passedEventIndices]) — into
  /// flat, per-event lists. Unknown animations, out-of-range
  /// indices, and inactive signals are dropped. Returns empty lists when there
  /// is nothing to decode.
  ///
  /// [source] is the handle of the source that fired them, stamped on each
  /// decoded event; null when the caller has none to give.
  SsPassedEvents decodePassedEvents(
    String animationName,
    List<int> indices, {
    PartNameTable partNames = PartNameTable.empty,
    int? source,
  }) {
    if (indices.isEmpty) return _emptyEvents;
    final events = _animationByName(animationName)?.events;
    if (events == null) return _emptyEvents;

    final userData = <SsUserData>[];
    final signals = <SsSignal>[];
    final audios = <SsAudioEvent>[];
    for (final idx in indices) {
      if (idx < 0 || idx >= events.length) continue;
      final frame = events[idx];
      final us = frame.users;
      if (us != null) {
        for (final u in us) {
          userData.add(_decodeUser(u, partNames, frame.frameIndex, source));
        }
      }
      final sigs = frame.signals;
      if (sigs != null) {
        for (final s in sigs) {
          final decoded = _decodeSignal(s, partNames, frame.frameIndex, source);
          if (decoded != null) signals.add(decoded);
        }
      }
      final auds = frame.audios;
      if (auds != null) {
        for (final a in auds) {
          final decoded = _decodeAudio(a, partNames, frame.frameIndex, source);
          if (decoded != null) audios.add(decoded);
        }
      }
    }
    return (userData: userData, signals: signals, audios: audios);
  }

  static const SsPassedEvents _emptyEvents = (
    userData: <SsUserData>[],
    signals: <SsSignal>[],
    audios: <SsAudioEvent>[],
  );

  static SsUserData _decodeUser(
    ssab.EventUserData e,
    PartNameTable partNames,
    int frameNo,
    int? source,
  ) {
    final v = e.value;
    final r = v?.rect;
    final p = v?.point;
    return SsUserData(
      partIndex: e.partIndex,
      partName: partNames.nameAt(e.partIndex),
      frameNo: frameNo,
      integer: v?.integer?.value,
      rect: r == null
          ? null
          : ui.Rect.fromLTRB(r.left, r.top, r.right, r.bottom),
      point: p == null ? null : ui.Offset(p.v1, p.v2),
      string: v?.str,
      source: source,
    );
  }

  static SsSignal? _decodeSignal(
    ssab.EventSignal e,
    PartNameTable partNames,
    int frameNo,
    int? source,
  ) {
    final v = e.value;
    // Match the sibling players: an inactive signal is not surfaced.
    if (v == null || !v.active) return null;
    final params = <SsSignalParam>[];
    final ps = v.params;
    if (ps != null) {
      for (final p in ps) {
        final id = p.paramId;
        if (id == null) continue;
        params.add(SsSignalParam(paramId: id, value: _paramValue(p)));
      }
    }
    return SsSignal(
      partIndex: e.partIndex,
      partName: partNames.nameAt(e.partIndex),
      frameNo: frameNo,
      commandId: v.commandId ?? '',
      params: params,
      source: source,
    );
  }

  // `SignalCommandParam.value` returns the union entry chosen by `valueType`.
  static Object? _paramValue(ssab.SignalCommandParam p) {
    final val = p.value;
    if (val is ssab.BoolValueEntry) return val.value;
    if (val is ssab.IntValueEntry) return val.value;
    if (val is ssab.FloatValueEntry) return val.value;
    if (val is ssab.StringValueEntry) return val.value;
    return null; // None / unset
  }

  static SsAudioEvent? _decodeAudio(
    ssab.EventAudio e,
    PartNameTable partNames,
    int frameNo,
    int? source,
  ) {
    final v = e.value;
    if (v == null) return null;
    return SsAudioEvent(
      partIndex: e.partIndex,
      partName: partNames.nameAt(e.partIndex),
      frameNo: frameNo,
      soundName: v.soundName,
      soundNameHash: v.soundNameHash,
      soundListNameHash: v.soundListNameHash,
      loopNum: v.loopNum,
      source: source,
    );
  }

  // --- Sound resolution ----------------------------------------------------

  Map<int, String>? _soundFilePaths;

  /// The pack-relative file path for the sound with [soundNameHash] (i.e.
  /// [SsAudioEvent.soundNameHash]) — e.g. `sound/foo.mp3` — resolved from the
  /// pack's `SoundList`s, or null if unknown. Lets an app turn an `onAudio`
  /// trigger into a playable file without re-parsing the `.ssab`; playback
  /// itself remains the app's responsibility.
  String? soundFilePath(int soundNameHash) =>
      (_soundFilePaths ??= _buildSoundFilePaths())[soundNameHash];

  Map<int, String> _buildSoundFilePaths() {
    final out = <int, String>{};
    for (final list in _root.soundLists ?? const <ssab.SoundList>[]) {
      for (final f in list.tableData ?? const <ssab.SoundFile>[]) {
        final path = f.filePath;
        if (path != null) out[f.nameHash] = path;
      }
    }
    return out;
  }
}
