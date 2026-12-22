// When the events of the frame a `play` starts on are reported, against the
// HOST-built Brain.
//
// The Brain holds them until the clock runs, so a `play` paused at once waits in
// silence and `resume` brings them, once. These pin that nothing on this side —
// the tick that draws the held frame, one an override or a track call asks for,
// `reload` — lets them out early, loses them or sends them twice, on a Ticker
// and on a host clock (Flame) alike.
//
// Requires scripts/build-runtime.sh and scripts/deploy-examples.sh.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart' show TickerProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:ssplayer_flutter/ssplayer_flutter.dart';
import 'package:ssplayer_flutter/src/player.dart' show tickKeptPose;

const _tick = Duration(milliseconds: 16);

/// A pack, a keyed frame of its first animation, and how many keys it has there.
const _packs = [('UserData', 0, 1), ('Sound', 0, 1), ('Signal', 10, 2)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // What a game may do to a player that waits. None of it moves track 0.
  final meanwhile = <String, void Function(_Rig)>{
    'nothing else': (_) {},
    'a part override': (r) =>
        expect(r.player.setPartVisibilityOverrideByIndex(0, true), isTrue),
    'a track alpha': (r) => expect(r.player.setTrackAlpha(0, 0.5), isTrue),
    'an overlay': (r) => expect(
      r.player.setTrackAnimation(1, r.player.animationNames.first),
      isTrue,
    ),
  };

  for (final ticker in [true, false]) {
    group(ticker ? 'on a ticker' : 'on a host clock', () {
      for (final (pack, frame, count) in _packs) {
        final once = List.filled(count, frame);
        for (final MapEntry(key: what, value: act) in meanwhile.entries) {
          testWidgets('$pack: a held start fires once, on resume, with $what', (
            tester,
          ) async {
            final rig = await _rig(tester, pack, ticker: ticker);
            if (rig == null) return;
            final start = frame.toDouble();

            // Before the first tick of the hold, and after it.
            for (final early in [true, false]) {
              rig.fired.clear();
              rig.player
                ..play(start)
                ..pause();
              if (!early) await rig.run(2);
              act(rig);
              await rig.run(3);
              expect(rig.fired, isEmpty, reason: 'paused');
              expect(rig.player.frameNo, start);

              rig.player.resume();
              await rig.run(3);
              expect(rig.fired, once, reason: 'resumed');

              rig.fired.clear();
              rig.player
                ..play(start)
                ..stop();
              if (!early) await rig.run(2);
              act(rig);
              await rig.run(3);
              rig.player.resume(); // a no-op on a stopped player
              await rig.run(3);
              expect(rig.fired, isEmpty, reason: 'stopped');

              rig.player.play(start);
              await rig.run(3);
              expect(rig.fired, once, reason: 'the next play has its own');
            }
            rig.player.stop();
          });
        }

        testWidgets('$pack: a held start survives a reload', (tester) async {
          final rig = await _rig(tester, pack, ticker: ticker);
          if (rig == null) return;
          final start = frame.toDouble();
          for (final ticksBefore in [0, 2]) {
            rig.fired.clear();
            rig.player
              ..play(start)
              ..pause();
            await rig.run(ticksBefore);
            // Twice: what the first leaves has to be a held start again.
            await rig.reload();
            await rig.reload();
            await rig.run(3);
            expect(rig.player.isPausing, isTrue);
            expect(rig.player.frameNo, start);
            expect(rig.fired, isEmpty, reason: 'paused');

            rig.player.resume();
            await rig.run(3);
            expect(rig.fired, once, reason: 'resumed');
          }

          rig.fired.clear();
          rig.player.play(start);
          await rig.reload();
          await rig.run(3);
          expect(rig.fired, once, reason: 'reloaded before the first tick');
          rig.player.stop();
        });
      }

      // A move made while the start waits takes its place, and the reload after
      // it reports where the playhead landed, not the start.
      final moves = <String, void Function(SpriteStudioPlayer)>{
        'a seek': (p) => p.seek(10),
        'a section': (p) =>
            expect(p.setAnimationSection(10, p.endFrame), isTrue),
        'setTrackFrame': (p) => expect(p.setTrackFrame(0, 10), isTrue),
        'setSourceFrame': (p) =>
            expect(p.setSourceFrame(p.trackMainSource(0)!, 10), isTrue),
      };
      for (final MapEntry(key: name, value: move) in moves.entries) {
        testWidgets('$name outranks the held start through a reload', (
          tester,
        ) async {
          final rig = await _rig(tester, 'Sound', ticker: ticker);
          if (rig == null) return;
          rig.player
            ..play()
            ..pause();
          move(rig.player);
          await rig.reload();
          // The next update reports it, paused or not, where a start would wait.
          // A paused Ticker need not run one.
          await rig.run(3);
          if (!ticker) expect(rig.fired, [10]);
          rig.player.resume();
          await rig.run(3);
          expect(rig.fired, [10]);
          rig.player.stop();
        });
      }

      testWidgets('an animation laid on track 0 while paused waits too', (
        tester,
      ) async {
        final rig = await _rig(tester, 'Sound', ticker: ticker);
        if (rig == null) return;
        final name = rig.player.animationNames.first;
        final lays = <bool Function()>[
          () => rig.player.setTrackAnimation(0, name),
          () => rig.player.crossfade(0, name, const Duration(seconds: 1)),
        ];
        for (final lay in lays) {
          for (final reload in [false, true]) {
            rig.player.play(50);
            await rig.run(3);
            rig.player.pause();
            rig.fired.clear();
            expect(lay(), isTrue);
            if (reload) await rig.reload();
            await rig.run(3);
            expect(rig.fired, isEmpty);
            rig.player.resume();
            await rig.run(3);
            expect(rig.fired, [0]);
          }
        }
        rig.player.stop();
      });
    });
  }

  group('drawing a held start', () {
    for (final (name, hold) in <(String, void Function(SpriteStudioPlayer))>[
      ('pause', (p) => p.pause()),
      ('stop', (p) => p.stop()),
    ]) {
      testWidgets('$name() costs one frame, and one notice of it', (
        tester,
      ) async {
        final rig = await _rig(tester, 'UserData', ticker: false);
        if (rig == null) return;
        rig.player.play();
        hold(rig.player);
        final internal = rig.player.internal!;
        var repaints = 0;
        rig.player.addListener(() {
          if (!tickKeptPose(rig.player)) repaints++;
        });
        final built = internal.debugEvaluations;
        await rig.run(5);
        expect(internal.debugEvaluations, built + 1);
        expect(repaints, 1);
      });
    }

    testWidgets('a reload shows the children without waiting for a tick', (
      tester,
    ) async {
      final child = _read('Instance_SourceAnime');
      final rig = await _rig(
        tester,
        'Instance',
        ticker: false,
        packs: {'Instance_SourceAnime': ?child},
      );
      if (rig == null) return;
      List<bool> visible() => [
        for (final p in rig.player.internal!.instanceParts)
          rig.player.internal!.instanceSlotFor(p.partIndex)!.visible,
      ];
      final posed = visible();
      expect(posed, contains(true));
      rig.player
        ..play()
        ..pause();
      await rig.reload();
      expect(visible(), posed);
    });

    // Apple's cell is keyed on frame 0, the frame the start waits on.
    testWidgets('an overwrite-on-next-keyframe override outlives the wait', (
      tester,
    ) async {
      for (final ticker in [true, false]) {
        for (final early in [true, false]) {
          final rig = await _rig(tester, '../Ringo/Ringo', ticker: ticker);
          if (rig == null) return;
          final apple = rig.player.findPartIndex('apple');
          List<double> uvs() => rig.player.internal!
              .localUvs()
              .sublist(apple * 10, apple * 10 + 10)
              .toList();
          final animation = uvs();

          rig.player
            ..play()
            ..pause();
          if (!early) await rig.run(2);
          expect(
            rig.player.setPartCellOverride(
              'apple',
              'Ringo',
              'effect3',
              priority: SsOverridePriority.overwriteOnNextKeyframe,
            ),
            isTrue,
          );
          await rig.run(3);
          final overridden = uvs();
          expect(overridden, isNot(animation));
          rig.player.resume();
          await rig.run(1);
          expect(uvs(), overridden, reason: 'ticker $ticker, early $early');
          rig.player.stop();
        }
      }
    });
  });
}

/// A player on a pack's first animation, and the frames its decoded events were
/// authored on, as they fire.
class _Rig {
  _Rig(
    this.tester,
    this.player,
    this.bytes,
    this.packs, {
    required this.ticker,
  });

  final WidgetTester tester;
  final SpriteStudioPlayer player;
  final Uint8List bytes;
  final Map<String, Uint8List>? packs;
  final bool ticker;
  final fired = <int>[];

  Future<void> run(int ticks) async {
    for (var i = 0; i < ticks; i++) {
      ticker ? await tester.pump(_tick) : player.advance(_tick);
    }
  }

  Future<void> reload() => tester.runAsync(
    () => player.reload(bytes, instancePacks: packs, loadTextures: false),
  );
}

Future<_Rig?> _rig(
  WidgetTester tester,
  String pack, {
  required bool ticker,
  Map<String, Uint8List>? packs,
}) async {
  final bytes = _read(pack);
  if (bytes == null) {
    markTestSkipped('$pack.ssab missing — run scripts/deploy-examples.sh');
    return null;
  }
  final TickerProvider? vsync = ticker ? tester : null;
  final player = SpriteStudioPlayer(vsync: vsync);
  addTearDown(player.dispose);
  await tester.runAsync(
    () => player.load(bytes, instancePacks: packs, loadTextures: false),
  );
  player.setAnimation(player.animationNames.first);
  final rig = _Rig(tester, player, bytes, packs, ticker: ticker);
  player
    ..onUserData = ((e) => rig.fired.add(e.frameNo))
    ..onSignal = ((e) => rig.fired.add(e.frameNo))
    ..onAudio = ((e) => rig.fired.add(e.frameNo));
  return rig;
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
