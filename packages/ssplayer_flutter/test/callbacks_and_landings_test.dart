// What a callback may do to the player that called it, and what a player at rest
// reports of a move, against the HOST-built Brain.
//
// Requires scripts/build-runtime.sh and scripts/deploy-examples.sh.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart' show TickerProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:ssplayer_flutter/ssplayer_flutter.dart';
import 'package:ssplayer_flutter/src/ui/ui_state.dart';

const _tick = Duration(milliseconds: 16);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a run a finish callback starts reports its own finish', (
    tester,
  ) async {
    final rig = await _rig(tester, 'Signal', ticker: false);
    if (rig == null) return;
    var finishes = 0;
    rig.player
      ..loopCount = 1
      ..onAnimationFinished = () {
        if (++finishes < 3) rig.player.play();
      }
      ..play();
    // Each run ends within one advance.
    for (var i = 0; i < 6; i++) {
      rig.player.advance(const Duration(seconds: 60));
    }
    expect(finishes, 3);
    expect(rig.player.isFinished, isTrue);
  });

  // The Ticker stops right after the finish callback, and takes with it the tick
  // a call made there was waiting for.
  testWidgets('what the finish callback asks for shows at the end', (
    tester,
  ) async {
    final rig = await _rig(tester, 'Signal', ticker: true);
    if (rig == null) return;
    final player = rig.player;
    void end(void Function() onFinish) {
      player
        ..loopCount = 1
        ..onAnimationFinished = () {
          rig.fired.clear();
          onFinish();
        }
        ..play(player.endFrame - 2.0);
    }

    end(() => player.seek(10));
    await rig.run(60);
    expect(player.isFinished, isTrue);
    expect(rig.fired.toSet(), {10}, reason: 'seek');

    end(() => player.setAnimationSection(10, player.endFrame));
    await rig.run(60);
    expect(rig.fired.toSet(), {10}, reason: 'setAnimationSection');

    expect(player.isPartHiddenByIndex(1), isFalse);
    end(() => player.setPartVisibilityOverrideByIndex(1, true));
    await rig.run(60);
    expect(player.isPartHiddenByIndex(1), isTrue);
  });

  for (final hold in ['pause', 'stop']) {
    testWidgets('a seek is reported though a $hold() follows at once', (
      tester,
    ) async {
      final rig = await _rig(tester, 'Signal', ticker: true);
      if (rig == null) return;
      final player = rig.player..play();
      await rig.run(3);
      rig.fired.clear();
      player.seek(10);
      hold == 'pause' ? player.pause() : player.stop();
      await rig.run(5);
      expect(rig.fired.toSet(), {10});
      expect(player.frameNo, 10);

      rig.fired.clear();
      player.setPartVisibilityOverrideByIndex(1, true);
      await rig.run(5);
      expect(rig.fired, isEmpty, reason: 'nothing is left of the seek');
      player.stop();
    });
  }

  testWidgets('a play() from a callback is drawn with its children', (
    tester,
  ) async {
    final rig = await _rig(tester, 'Instance', ticker: false);
    if (rig == null) return;
    final internal = rig.player.internal!;
    int visible() => internal.instanceParts
        .where((p) => internal.instanceSlotFor(p.partIndex)!.visible)
        .length;
    rig.player.play();
    rig.player.advance(Duration.zero);
    final onStart = visible();
    expect(onStart, isPositive);

    var restarts = 0;
    rig.player
      ..loopCount = 1
      ..onAnimationFinished = () {
        restarts++;
        rig.player.play();
      }
      ..play()
      ..advance(const Duration(seconds: 60));
    expect(restarts, 1);
    expect(visible(), onStart);
  });

  for (final ticker in [true, false]) {
    group(ticker ? 'on a ticker' : 'on a host clock', () {
      final rests = <String, Future<void> Function(_Rig)>{
        'paused': (r) async => r.player.pause(),
        'stopped': (r) async => r.player.stop(),
        'finished': (r) async {
          r.player.loopCount = 1;
          r.player.play(r.player.endFrame.toDouble());
          await r.run(10);
          expect(r.player.isFinished, isTrue);
        },
        'never played': (r) async =>
            r.player.setAnimation(r.player.animationNames.first),
      };
      final moves = <String, void Function(SpriteStudioPlayer)>{
        'a seek': (p) => p.seek(10),
        'a section': (p) =>
            expect(p.setAnimationSection(10, p.endFrame), isTrue),
        'setTrackFrame': (p) => expect(p.setTrackFrame(0, 10), isTrue),
      };
      for (final MapEntry(key: rest, value: settle) in rests.entries) {
        for (final MapEntry(key: what, value: move) in moves.entries) {
          testWidgets('$what is reported once while $rest', (tester) async {
            final rig = await _rig(tester, 'Signal', ticker: ticker);
            if (rig == null) return;
            if (rest != 'never played') {
              rig.player.play();
              await rig.run(3);
            }
            await settle(rig);
            await rig.run(2);
            rig.fired.clear();
            move(rig.player);
            expect(rig.fired, isEmpty, reason: 'not from inside the call');
            await rig.run(5);
            expect(rig.fired, [10, 10]); // two signals are keyed there
            expect(rig.player.frameNo, 10);
            rig.player.stop();
          });
        }
      }

      testWidgets('a held UI state never reports the frame it holds', (
        tester,
      ) async {
        final rig = await _rig(tester, 'UserData', ticker: ticker);
        if (rig == null) return;
        final driver = SsUiStateDriver(rig.player);
        for (final before in [null, SsUiState.hover]) {
          if (before != null) {
            driver.show(before);
            await rig.run(3);
          }
          rig.fired.clear();
          driver.show(SsUiState.normal, reducedMotion: true);
          await rig.run(5);
          rig.player.setPartVisibilityOverrideByIndex(0, before != null);
          await rig.run(5);
          expect(rig.fired, isEmpty);
          expect(rig.player.isPlaying, isFalse);
        }
      });

      testWidgets('justLooped is true only for the tick that crossed', (
        tester,
      ) async {
        for (final how in ['nothing', 'stop', 'pause']) {
          final rig = await _rig(tester, 'Signal', ticker: ticker);
          if (rig == null) return;
          final p = rig.player;
          final seen = <(bool, bool)>[];
          var loops = 0;
          p.onAnimationLooped = () {
            loops++;
            if (how == 'stop') p.stop();
            if (how == 'pause') p.pause();
          };
          p.play(p.endFrame.toDouble());
          void listen() => seen.add((p.justLooped, p.trackJustLooped(0)));
          for (var i = 0; i < 20 && loops == 0; i++) {
            p.addListener(listen);
            await rig.run(1);
            p.removeListener(listen);
          }
          expect(loops, 1, reason: how);
          expect(seen.last, (true, true), reason: '$how: in that tick');
          await rig.run(1);
          expect(
            (p.justLooped, p.trackJustLooped(0)),
            (false, false),
            reason: '$how: a tick later',
          );
          p.stop();
        }
      });
    });
  }
}

/// A player on a pack's first animation, and the frames its decoded events were
/// authored on, as they fire.
class _Rig {
  _Rig(this.tester, this.player, {required this.ticker});

  final WidgetTester tester;
  final SpriteStudioPlayer player;
  final bool ticker;
  final fired = <int>[];

  Future<void> run(int ticks) async {
    for (var i = 0; i < ticks; i++) {
      ticker ? await tester.pump(_tick) : player.advance(_tick);
    }
  }
}

Future<_Rig?> _rig(
  WidgetTester tester,
  String pack, {
  required bool ticker,
}) async {
  final bytes = _read(pack);
  if (bytes == null) {
    markTestSkipped('$pack.ssab missing — run scripts/deploy-examples.sh');
    return null;
  }
  final child = _read('Instance_SourceAnime');
  final TickerProvider? vsync = ticker ? tester : null;
  final player = SpriteStudioPlayer(vsync: vsync);
  addTearDown(player.dispose);
  await tester.runAsync(
    () => player.load(
      bytes,
      instancePacks: {'Instance_SourceAnime': ?child},
      loadTextures: false,
    ),
  );
  player.setAnimation(player.animationNames.first);
  final rig = _Rig(tester, player, ticker: ticker);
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
