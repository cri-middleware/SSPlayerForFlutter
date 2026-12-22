// What instance children and effects do once their player no longer plays,
// against the HOST-built Brain.
//
// A slot advances by whatever elapsed time it is handed and never looks at the
// parent's transport, so holding the independent ones is this player's job.
// These pin when they hold — paused, stopped, finished, finished under a track
// that still moves — and that the tick which ends playback still reaches them.
// The last two groups pin where a move leaves the synced ones meanwhile, and the
// first picture of a `play` that is held before any tick has run.
//
// Requires scripts/build-runtime.sh and scripts/deploy-examples.sh.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart' show TickerProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:ssplayer_flutter/ssplayer_flutter.dart';
import 'package:ssruntime_dart/ssruntime_dart.dart' show SsContext;

const _tick = Duration(milliseconds: 16);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final instance = _read('Instance');
  final source = _read('Instance_SourceAnime');
  final effect = _read('Effect');

  /// A player on Instance.ssab, posed on its first frame.
  Future<SpriteStudioPlayer?> instances({TickerProvider? vsync}) async {
    if (instance == null || source == null) {
      markTestSkipped('Instance.ssab missing — run scripts/deploy-examples.sh');
      return null;
    }
    final player = SpriteStudioPlayer(vsync: vsync);
    addTearDown(player.dispose);
    await player.load(
      instance,
      instancePacks: {'Instance_SourceAnime': source},
      loadTextures: false,
    );
    player.setAnimation(player.animationNames.first);
    return player;
  }

  Future<SpriteStudioPlayer?> effects() async {
    if (effect == null) {
      markTestSkipped('Effect.ssab missing — run scripts/deploy-examples.sh');
      return null;
    }
    final player = SpriteStudioPlayer();
    addTearDown(player.dispose);
    await player.load(effect, loadTextures: false);
    player.setAnimation(player.animationNames.first);
    return player;
  }

  for (final (kind, load, state) in [
    ('instance', () => instances(), _independentFrames),
    ('effect', effects, _particles),
  ]) {
    group('an independent $kind', () {
      test('holds while paused, and carries on from there', () async {
        final player = await load();
        if (player == null) return;
        player.play();
        _advance(player, 20);

        player.pause();
        final held = state(player);
        _advance(player, 10);
        expect(state(player), held);

        player.resume();
        _advance(player, 1);
        expect(state(player), isNot(held));
      });

      test(
        'holds once stopped, through the tick an override asks for',
        () async {
          final player = await load();
          if (player == null) return;
          player.play();
          _advance(player, 20);

          player.stop();
          final held = state(player);
          expect(player.setTrackAlpha(0, 0.5), isTrue);
          expect(player.internal!.isFrameInvalidated, isTrue);
          _advance(player, 10);
          expect(state(player), held);
        },
      );

      test(
        'gets the time of the tick the player finishes on, then holds',
        () async {
          final player = await load();
          if (player == null) return;
          // A second track that loops keeps the clock going after track 0 ends.
          player
            ..loopCount = 1
            ..play()
            ..setTrackAnimation(1, player.animationNames.first);
          var before = state(player);
          for (var i = 0; i < 400 && !player.isFinished; i++) {
            before = state(player);
            player.advance(_tick);
          }
          expect(player.isFinished, isTrue);
          final held = state(player);
          expect(held, isNot(before));

          final overlay = player.trackMainSource(1)!;
          final overlayAt = player.sourceFrame(overlay);
          _advance(player, 10);
          expect(
            player.sourceFrame(overlay),
            isNot(overlayAt),
            reason: 'the other track has to be moving for this to say anything',
          );
          expect(state(player), held);
        },
      );
    });
  }

  group('while paused', () {
    test(
      'a seek and the sub-frame switch still move synced children',
      () async {
        final player = await instances();
        if (player == null) return;
        player.play();
        _advance(player, 20);
        player.pause();
        _advance(player, 1);

        final synced = _syncedFrames(player);
        player.seek(40);
        expect(_syncedFrames(player), isNot(synced));

        final built = player.internal!.debugEvaluations;
        player.subFrameEnabled = false;
        expect(player.internal!.debugEvaluations, greaterThan(built));
      },
    );

    test(
      'a tick builds nothing, until an override asks for one frame',
      () async {
        final player = await instances();
        if (player == null) return;
        player.play();
        _advance(player, 20);
        player.pause();

        var built = player.internal!.debugEvaluations;
        _advance(player, 10);
        expect(player.internal!.debugEvaluations, built);

        expect(player.setTrackAlpha(0, 0.5), isTrue);
        built = player.internal!.debugEvaluations;
        _advance(player, 10);
        expect(player.internal!.debugEvaluations, built + 1);
      },
    );
  });

  test('zero elapsed time reaches the slots inside a child', () async {
    final player = await instances();
    if (player == null) return;
    final internal = player.internal!;
    final children = <_RecordingChild>[];
    final slots = InstanceSlots<_RecordingChild>.build(internal.instanceParts, (
      part,
    ) {
      final child = _RecordingChild(
        internal.instanceSlotFor(part.partIndex)!.child,
      );
      children.add(child);
      return child;
    });

    for (final ms in [16.0, 0.0]) {
      slots.step(
        internal.instanceContext,
        parentFrame: 0,
        deltaMs: ms,
        parentLooped: false,
      );
    }
    expect(children, isNotEmpty);
    for (final child in children) {
      expect(child.deltas, hasLength(2));
      expect(child.deltas.last, 0.0);
    }
    expect(children.any((c) => c.deltas.first > 0), isTrue);
  });

  testWidgets('a track call right before a pause still gets its frame', (
    tester,
  ) async {
    final player = await tester.runAsync(() => instances(vsync: tester));
    if (player == null) return;
    player.play();
    for (var i = 0; i < 20; i++) {
      await tester.pump(_tick);
    }
    expect(player.setTrackAlpha(0, 0.5), isTrue);
    player.pause();
    expect(player.internal!.isFrameInvalidated, isTrue);
    await tester.pump(_tick);
    expect(player.internal!.isFrameInvalidated, isFalse);
  });

  // Every call that moves track 0's playhead, on a player no tick is moving: the
  // synced children have to land where a seek to the same frame puts them.
  group('a move while not playing takes the synced children along', () {
    const target = 5;
    final moves = <String, (int, bool Function(SpriteStudioPlayer))>{
      'seek': (
        target,
        (p) {
          p.seek(target.toDouble());
          return true;
        },
      ),
      'setAnimationSection': (
        target,
        (p) => p.setAnimationSection(target, p.endFrame),
      ),
      'setAnimationSectionByLabel': (
        target,
        (p) =>
            p.setAnimationSectionByLabel('_start', '_end', startOffset: target),
      ),
      'setTrackFrame': (target, (p) => p.setTrackFrame(0, target.toDouble())),
      'setSourceFrame': (
        target,
        (p) => p.setSourceFrame(p.trackMainSource(0)!, target.toDouble()),
      ),
      'setTrackAnimation': (
        0,
        (p) => p.setTrackAnimation(0, p.animationNames.first),
      ),
      'crossfade': (
        0,
        (p) => p.crossfade(
          0,
          p.animationNames.first,
          const Duration(milliseconds: 100),
        ),
      ),
    };

    for (final ticker in [true, false]) {
      for (final MapEntry(key: name, value: (frame, move)) in moves.entries) {
        testWidgets('$name, ${ticker ? 'on a ticker' : 'on a host clock'}', (
          tester,
        ) async {
          Future<SpriteStudioPlayer?> load() =>
              tester.runAsync<SpriteStudioPlayer?>(
                () => instances(vsync: ticker ? tester : null),
              );
          Future<void> run(SpriteStudioPlayer player, int ticks) async {
            for (var i = 0; i < ticks; i++) {
              ticker ? await tester.pump(_tick) : player.advance(_tick);
            }
          }

          final reference = await load();
          if (reference == null) return;
          List<double> at(double frame, List<int> slots) {
            reference.seek(frame);
            final all = _slots(reference).toList();
            return [for (final i in slots) all[i].childFrame];
          }

          final holds = <String, Future<void> Function(SpriteStudioPlayer)>{
            'paused': (p) async {
              p.play();
              await run(p, 20);
              p.pause();
            },
            'stopped': (p) async {
              p.play();
              await run(p, 20);
              p.stop();
            },
            'finished': (p) async {
              p
                ..loopCount = 1
                ..play();
              for (var i = 0; i < 400 && !p.isFinished; i++) {
                await run(p, 1);
              }
              expect(p.isFinished, isTrue);
            },
          };
          for (final MapEntry(key: state, value: hold) in holds.entries) {
            final player = (await load())!;
            await hold(player);
            await run(player, 2);
            // Once it has gone independent, a child stays so through the key
            // every part has on its first frame, and follows no move.
            final synced = [
              for (final (i, s) in _slots(player).indexed)
                if (!s.isIndependent) i,
            ];
            expect(synced, isNotEmpty, reason: state);
            expect(
              _syncedFrames(player),
              isNot(at(frame.toDouble(), synced)),
              reason: state,
            );

            expect(move(player), isTrue, reason: state);
            await run(player, 2);
            // Track 0 running out leaves the clock running, so an animation laid
            // on it then plays on from there.
            if (!player.isPlaying || player.isPausing) {
              expect(player.frameNo, frame, reason: state);
            }
            expect(
              _syncedFrames(player),
              at(player.frameNo, synced),
              reason: state,
            );
            player.stop();
          }
        });
      }
    }
  });

  group('play() held before its first tick draws the first picture', () {
    final holds = <String, void Function(SpriteStudioPlayer)>{
      'pause': (p) => p.pause(),
      'stop': (p) => p.stop(),
    };
    for (final MapEntry(key: name, value: hold) in holds.entries) {
      for (final midway in [false, true]) {
        final where = midway ? 'partway through' : 'on the start frame';

        void expectFirstPicture(
          SpriteStudioPlayer player,
          List<bool> posed,
          double head,
        ) {
          expect(player.frameNo, head);
          expect(_visible(player), posed);
          // A built frame is what the part reads report; a paint would
          // otherwise be the first to build it.
          final built = player.internal!.debugEvaluations;
          player.internal!.getFrameData(player.frameNo);
          expect(player.internal!.debugEvaluations, built);
        }

        testWidgets('$name(), $where, on a ticker', (tester) async {
          final player = await tester.runAsync(() => instances(vsync: tester));
          if (player == null) return;
          final posed = _visible(player);
          final head = player.frameNo;
          expect(posed, contains(true));
          if (midway) {
            player.play();
            for (var i = 0; i < 20; i++) {
              await tester.pump(_tick);
            }
            expect(player.frameNo, greaterThan(head));
          }

          player.play();
          hold(player);
          await tester.pump(_tick);
          expectFirstPicture(player, posed, head);
          await tester.pump(_tick);
          expect(
            tester.binding.hasScheduledFrame,
            isFalse,
            reason: 'one tick, not a ticker left running',
          );
        });

        test('$name(), $where, on a host clock', () async {
          final player = await instances();
          if (player == null) return;
          final posed = _visible(player);
          final head = player.frameNo;
          if (midway) {
            player.play();
            _advance(player, 20);
          }

          player.play();
          hold(player);
          player.advance(_tick);
          expectFirstPicture(player, posed, head);
        });
      }
    }
  });
}

void _advance(SpriteStudioPlayer player, int ticks) {
  for (var i = 0; i < ticks; i++) {
    player.advance(_tick);
  }
}

Iterable<InstanceSlot<SpriteStudioInternalPlayer>> _slots(
  SpriteStudioPlayer player,
) => player.internal!.instanceParts.map(
  (p) => player.internal!.instanceSlotFor(p.partIndex)!,
);

List<bool> _visible(SpriteStudioPlayer player) => [
  for (final s in _slots(player)) s.visible,
];

List<double> _independentFrames(SpriteStudioPlayer player) => [
  for (final s in _slots(player))
    if (s.isIndependent) s.childFrame,
];

List<double> _syncedFrames(SpriteStudioPlayer player) => [
  for (final s in _slots(player))
    if (!s.isIndependent) s.childFrame,
];

/// Every particle vertex the effects draw, copied out: the plans alias memory
/// the next step rewrites.
List<double> _particles(SpriteStudioPlayer player) => [
  for (final p in player.internal!.effectParts)
    ...?player.internal!.effectPlanFor(p.partIndex)?.verts,
];

/// Passes a real child's Context to the slot, and records the elapsed time the
/// slots inside that child would be stepped with.
class _RecordingChild implements InstanceChild {
  _RecordingChild(this._child);

  final SpriteStudioInternalPlayer _child;
  final List<double> deltas = [];

  @override
  SsContext get instanceContext => _child.instanceContext;

  @override
  void instancePlay() => _child.instancePlay();

  @override
  void instanceResetSlots() {}

  @override
  void instanceStop() {}

  @override
  void instanceStepSlots(double childFrame, double deltaMs, bool childLooped) =>
      deltas.add(deltaMs);

  @override
  void instanceDispose() {}
}

Uint8List? _read(String pack) {
  for (final root in ['', '../../']) {
    final file = File(
      '${root}examples/overall/assets/spritestudio/overall/$pack.ssab',
    );
    if (file.existsSync()) return file.readAsBytesSync();
  }
  return null;
}
