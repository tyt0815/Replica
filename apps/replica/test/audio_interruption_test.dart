import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/playback/replica_audio_handler.dart';

class _AudioSession implements AudioSession {
  final interruptions = StreamController<AudioInterruptionEvent>.broadcast();
  final noisy = StreamController<void>.broadcast();

  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream =>
      interruptions.stream;

  @override
  Stream<void> get becomingNoisyEventStream => noisy.stream;

  @override
  Future<void> configure(AudioSessionConfiguration configuration) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #setActive) return Future<bool>.value(true);
    return super.noSuchMethod(invocation);
  }

  Future<void> dispose() async {
    await interruptions.close();
    await noisy.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('io.replicamedia.replica/player');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _AudioSession session;
  late YMusicPlayerBackend backend;
  late List<String> commands;

  Future<void> playing(bool value) async {
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('playing', value),
      ),
      (_) {},
    );
  }

  Future<void> interruption(bool begin, AudioInterruptionType type) async {
    session.interruptions.add(AudioInterruptionEvent(begin, type));
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() async {
    session = _AudioSession();
    commands = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      commands.add(call.method);
      if (call.method == 'pause' || call.method == 'stop') {
        await playing(false);
      } else if (call.method == 'play') {
        await playing(true);
      }
      return true;
    });
    backend = YMusicPlayerBackend(getAudioSession: () async => session);
    await backend.initialize();
    await backend.play();
    commands.clear();
  });

  tearDown(() async {
    await backend.dispose();
    await session.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('Temporary focus loss resumes after focus returns', () async {
    await interruption(true, AudioInterruptionType.pause);
    expect(commands, ['pause']);
    await interruption(false, AudioInterruptionType.pause);
    expect(commands, ['pause', 'play']);
  });

  for (final command in ['pause', 'stop', 'noisy']) {
    test('$command cancels resumption after temporary focus loss', () async {
      await interruption(true, AudioInterruptionType.pause);
      switch (command) {
        case 'pause':
          await backend.pause();
        case 'stop':
          await backend.stop();
        case 'noisy':
          session.noisy.add(null);
          await Future<void>.delayed(Duration.zero);
      }
      commands.clear();
      await interruption(false, AudioInterruptionType.pause);
      expect(commands, isEmpty);
    });
  }

  test('Permanent focus loss does not resume automatically', () async {
    await interruption(true, AudioInterruptionType.unknown);
    await interruption(false, AudioInterruptionType.unknown);
    expect(commands, ['pause']);
  });

  test('An interruption does not resume a previously paused track', () async {
    await backend.pause();
    commands.clear();
    await interruption(true, AudioInterruptionType.pause);
    await interruption(false, AudioInterruptionType.pause);
    expect(commands, isEmpty);
  });

  test(
    'play throws StateError when native player has no loaded media',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        commands.add(call.method);
        if (call.method == 'play') return false;
        return true;
      });
      await expectLater(backend.play(), throwsStateError);
    },
  );

  test('reset message clears playing state and notifies resetStream', () async {
    final playingEvents = <bool>[];
    var resetCount = 0;
    final sub1 = backend.playingStream.listen(playingEvents.add);
    final sub2 = backend.resetStream.listen((_) => resetCount++);
    try {
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(const MethodCall('reset')),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);
      expect(playingEvents, contains(false));
      expect(resetCount, 1);
    } finally {
      await sub1.cancel();
      await sub2.cancel();
    }
  });
}
