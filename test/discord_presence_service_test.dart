import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/services/discord_presence_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/discord');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  MediaItem track(String title, {String? artwork}) => MediaItem(
    id: '/private/music/$title.flac',
    title: title,
    artist: 'Artist',
    album: 'Album',
    duration: const Duration(minutes: 4),
    artUri: artwork == null ? null : Uri.parse(artwork),
    extras: const {'source': 'content://private/tree/music'},
  );

  PlaybackState playing(DateTime now, {int position = 20, double speed = 1}) =>
      PlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        updatePosition: Duration(seconds: position),
        updateTime: now,
        speed: speed,
      );

  test('old settings default to private and opt-in survives round trip', () {
    expect(AppSettings.fromJson({}).discordRichPresenceEnabled, isFalse);
    final settings = const AppSettings().copyWith(
      discordRichPresenceEnabled: true,
    );
    expect(
      AppSettings.fromJson(settings.toJson()).discordRichPresenceEnabled,
      isTrue,
    );
  });

  test('payload uses seconds, extrapolates progress and omits local data', () {
    final now = DateTime.utc(2026, 10, 2, 12);
    final payload = discordPresencePayload(
      track('Title', artwork: 'file:///private/cover.jpg'),
      playing(now.subtract(const Duration(seconds: 5))),
      now,
    )!;
    expect(payload['start'], now.millisecondsSinceEpoch ~/ 1000 - 25);
    expect(payload['end'], now.millisecondsSinceEpoch ~/ 1000 + 215);
    expect(payload['state'], 'Artist');
    expect(payload.containsKey('album'), isFalse);
    expect(payload['artwork'], '');
    expect(payload.toString(), isNot(contains('/private')));
    expect(payload.toString(), isNot(contains('content://')));
    final fast = discordPresencePayload(
      track('Title'),
      playing(now, speed: 2),
      now,
    )!;
    expect(fast['end'], now.millisecondsSinceEpoch ~/ 1000 + 110);
  });

  test('only public HTTPS artwork is eligible; metadata handles Unicode', () {
    final now = DateTime.utc(2026);
    for (final uri in [
      'content://media/1',
      'http://example.com/cover.jpg',
      'https://user:secret@example.com/cover.jpg',
      'https://example.com/cover.jpg?token=private',
    ]) {
      expect(
        discordPresencePayload(
          track('Title', artwork: uri),
          playing(now),
          now,
        )!['artwork'],
        '',
      );
    }
    final payload = discordPresencePayload(
      track('🎵' * 150, artwork: 'https://example.com/cover.jpg'),
      playing(now),
      now,
    )!;
    expect((payload['title']! as String).runes.length, 128);
    expect(payload['artwork'], 'https://example.com/cover.jpg');
    expect(
      discordPresencePayload(track('Title'), PlaybackState(), now),
      isNull,
    );
  });

  testWidgets(
    'off makes no SDK calls; updates coalesce and pause cancels pending track',
    (tester) async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      final service = DiscordPresenceService(
        channel: channel,
        requiresLink: false,
        resolveArtwork: (_) async => null,
        now: tester.binding.clock.now,
      );
      final player = BaseAudioHandler();
      service.bind(player);
      player.mediaItem.add(track('First'));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await tester.pump();
      expect(calls, isEmpty);
      await service.setEnabled(true);
      await tester.pump();
      expect(calls.where((c) => c.method == 'update'), hasLength(1));
      player.mediaItem.add(track('Second'));
      await tester.pump(const Duration(seconds: 3));
      player.mediaItem.add(track('Latest'));
      await tester.pump(const Duration(seconds: 12));
      final updates = calls.where((c) => c.method == 'update').toList();
      expect(updates, hasLength(2));
      expect((updates.last.arguments as Map)['title'], 'Latest');
      player.mediaItem.add(track('Must not send'));
      player.playbackState.add(PlaybackState());
      await tester.pump();
      expect(calls.last.method, 'clear');
      await tester.pump(const Duration(seconds: 30));
      expect(calls.where((c) => c.method == 'update'), hasLength(2));
      await tester.runAsync(service.dispose);
      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  testWidgets('position ticks do not publish, but a seek updates timestamps', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'initialize' ? true : null;
    });
    final service = DiscordPresenceService(
      channel: channel,
      requiresLink: false,
      resolveArtwork: (_) async => null,
      now: tester.binding.clock.now,
    );
    final player = BaseAudioHandler();
    service.bind(player);
    player.mediaItem.add(track('First'));
    player.playbackState.add(playing(tester.binding.clock.now()));
    await service.setEnabled(true);
    await tester.pump();
    for (var i = 1; i <= 20; i++) {
      await tester.pump(const Duration(seconds: 1));
      player.playbackState.add(
        playing(tester.binding.clock.now(), position: 20 + i),
      );
      await tester.pump();
    }
    expect(calls.where((c) => c.method == 'update'), hasLength(1));
    player.playbackState.add(
      playing(tester.binding.clock.now(), position: 120),
    );
    await tester.pump();
    expect(calls.where((c) => c.method == 'update'), hasLength(2));
    await tester.runAsync(service.dispose);
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'late artwork follows the current track and stops when disabled',
    (tester) async {
      final calls = <MethodCall>[];
      final requests = <String, Completer<String?>>{};
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      final service = DiscordPresenceService(
        channel: channel,
        requiresLink: false,
        now: tester.binding.clock.now,
        resolveArtwork: (item) =>
            (requests[item.title] = Completer<String?>()).future,
      );
      final player = BaseAudioHandler();
      service.bind(player);
      player.mediaItem.add(track('First'));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await tester.pump();
      expect(requests, isEmpty);
      await service.setEnabled(true);
      await tester.pump();
      player.mediaItem.add(track('Second'));
      await tester.pump();
      requests['First']!.complete('https://example.com/first.jpg');
      requests['Second']!.complete('https://example.com/second.jpg');
      await tester.pump(const Duration(seconds: 15));
      final updates = calls.where((call) => call.method == 'update').toList();
      // The first song never showed without its cover: it was replaced while
      // its lookup ran, so the card went straight to the second with its own.
      expect(updates, hasLength(1));
      expect((updates.last.arguments as Map)['title'], 'Second');
      expect(
        (updates.last.arguments as Map)['artwork'],
        'https://example.com/second.jpg',
      );
      expect(
        updates.any(
          (call) =>
              (call.arguments as Map)['artwork'] ==
              'https://example.com/first.jpg',
        ),
        isFalse,
      );

      player.mediaItem.add(track('Third'));
      await tester.pump();
      await service.setEnabled(false);
      requests['Third']!.complete('https://example.com/third.jpg');
      await tester.pump(const Duration(seconds: 30));
      expect(calls.where((call) => call.method == 'update'), hasLength(1));
      await tester.runAsync(service.dispose);
      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  testWidgets(
    'a new song waits briefly for its cover and keeps it across a pause',
    (tester) async {
      final calls = <MethodCall>[];
      final requests = <String, Completer<String?>>{};
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      final service = DiscordPresenceService(
        channel: channel,
        requiresLink: false,
        now: tester.binding.clock.now,
        resolveArtwork: (item) =>
            (requests[item.title] = Completer<String?>()).future,
      );
      List<Map<Object?, Object?>> updates() => [
        for (final call in calls)
          if (call.method == 'update') call.arguments as Map<Object?, Object?>,
      ];
      final player = BaseAudioHandler();
      service.bind(player);
      player.mediaItem.add(track('Found'));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await service.setEnabled(true);
      await tester.pump(const Duration(seconds: 1));
      expect(updates(), isEmpty);
      requests['Found']!.complete('https://example.com/found.jpg');
      await tester.pump();
      expect(updates(), hasLength(1));
      expect(updates().last['artwork'], 'https://example.com/found.jpg');

      // Paused and played again: the same cover, no second lookup.
      player.playbackState.add(PlaybackState());
      await tester.pump();
      player.playbackState.add(playing(tester.binding.clock.now()));
      await tester.pump(const Duration(seconds: 15));
      expect(requests, hasLength(1));
      expect(updates().last['artwork'], 'https://example.com/found.jpg');

      // A cover that takes too long: shown without it after the wait, and
      // with it as soon as it arrives, without the 15 second spacing.
      final shown = updates().length;
      player.mediaItem.add(track('Slow'));
      await tester.pump(const Duration(seconds: 2));
      expect(updates(), hasLength(shown));
      await tester.pump(const Duration(seconds: 16));
      expect(updates(), hasLength(shown + 1));
      expect(updates().last['artwork'], '');
      requests['Slow']!.complete('https://example.com/slow.jpg');
      await tester.pump();
      expect(updates(), hasLength(shown + 2));
      expect(updates().last['artwork'], 'https://example.com/slow.jpg');
      await tester.runAsync(service.dispose);
      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  testWidgets(
    'iOS never opens authorization automatically; disabling ignores a late login',
    (tester) async {
      final calls = <MethodCall>[];
      final login = Completer<Map<String, Object>>();
      final stored = <String?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'initialize') return true;
        if (call.method == 'authorize') return login.future;
        return null;
      });
      final service = DiscordPresenceService(
        channel: channel,
        requiresLink: true,
        resolveArtwork: (_) async => null,
        readRefreshToken: () async => null,
        writeRefreshToken: (token) async => stored.add(token),
      );
      await service.setEnabled(true);
      expect(service.status.value, DiscordPresenceStatus.linkRequired);
      expect(calls.map((c) => c.method), ['initialize']);
      final linking = service.link();
      await tester.pump();
      await service.setEnabled(false);
      login.complete({
        'access': 'test-access',
        'refresh': 'test-refresh',
        'expiresIn': 3600,
      });
      await linking;
      expect(stored, isEmpty);
      expect(calls.where((c) => c.method == 'connect'), isEmpty);
      expect(service.status.value, DiscordPresenceStatus.disabled);
      await tester.runAsync(service.dispose);
      messenger.setMockMethodCallHandler(channel, null);
    },
  );

  group('a playing song', () {
    late List<MethodCall> calls;
    late DiscordPresenceService service;
    late BaseAudioHandler player;

    Future<void> start(WidgetTester tester) async {
      calls = [];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      service = DiscordPresenceService(
        channel: channel,
        requiresLink: false,
        resolveArtwork: (_) async => null,
        now: tester.binding.clock.now,
      );
      player = BaseAudioHandler();
      service.bind(player);
      player.mediaItem.add(track('First'));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await service.setEnabled(true);
      await tester.pump();
    }

    Future<void> stop(WidgetTester tester) async {
      await tester.runAsync(service.dispose);
      messenger.setMockMethodCallHandler(channel, null);
    }

    int count(String method) => calls.where((c) => c.method == method).length;
    PlaybackState loading(WidgetTester tester) => PlaybackState(
      playing: true,
      processingState: AudioProcessingState.loading,
      updateTime: tester.binding.clock.now(),
    );

    testWidgets('keeps its card while a skip loads the next one', (
      tester,
    ) async {
      await start(tester);
      expect(count('update'), 1);
      await tester.pump(const Duration(seconds: 1));
      player.mediaItem.add(track('Second'));
      player.playbackState.add(loading(tester));
      await tester.pump(const Duration(seconds: 1));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await tester.pump(const Duration(seconds: 4));
      expect(count('clear'), 0);
      expect(count('update'), 2);
      expect((calls.last.arguments as Map)['title'], 'Second');
      await stop(tester);
    });

    testWidgets('leaves at once on pause, also while loading', (tester) async {
      await start(tester);
      player.playbackState.add(loading(tester));
      await tester.pump();
      expect(count('clear'), 0);
      player.playbackState.add(PlaybackState());
      await tester.pump();
      expect(count('clear'), 1);
      await tester.pump(const Duration(seconds: 60));
      expect(count('clear'), 1);
      expect(count('update'), 1);
      await stop(tester);
    });

    testWidgets('leaves when the next one never loads', (tester) async {
      await start(tester);
      player.playbackState.add(loading(tester));
      await tester.pump(const Duration(seconds: 9));
      expect(count('clear'), 0);
      await tester.pump(const Duration(seconds: 2));
      expect(count('clear'), 1);
      await stop(tester);
    });

    testWidgets('is sent again for a Discord that restarted', (tester) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 61));
      expect(count('update'), greaterThan(1));
      expect((calls.last.arguments as Map)['title'], 'First');
      await stop(tester);
    });

    testWidgets('gets a cover that was not found at first', (tester) async {
      var lookups = 0;
      calls = [];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      service = DiscordPresenceService(
        channel: channel,
        requiresLink: false,
        resolveArtwork: (_) async =>
            ++lookups == 1 ? null : 'https://example.com/late.jpg',
        now: tester.binding.clock.now,
      );
      player = BaseAudioHandler();
      service.bind(player);
      player.mediaItem.add(track('First'));
      player.playbackState.add(playing(tester.binding.clock.now()));
      await service.setEnabled(true);
      await tester.pump();
      expect((calls.last.arguments as Map)['artwork'], '');
      await tester.pump(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 6));
      expect(
        (calls.last.arguments as Map)['artwork'],
        'https://example.com/late.jpg',
      );
      await tester.pump(const Duration(seconds: 200));
      expect(lookups, 2);
      await stop(tester);
    });

    testWidgets('is still updated after the switch went off and on', (
      tester,
    ) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 1));
      player.mediaItem.add(track('Second'));
      await tester.pump();
      await service.setEnabled(false);
      await service.setEnabled(true);
      await tester.pump(const Duration(seconds: 1));
      player.mediaItem.add(track('Third'));
      await tester.pump(const Duration(seconds: 6));
      expect((calls.last.arguments as Map)['title'], 'Third');
      await stop(tester);
    });
  });

  testWidgets('SDK failure stays isolated from playback', (tester) async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'sdk_unavailable'),
    );
    final service = DiscordPresenceService(
      channel: channel,
      requiresLink: false,
      resolveArtwork: (_) async => null,
    );
    final player = BaseAudioHandler();
    service.bind(player);
    player.mediaItem.add(track('First'));
    player.playbackState.add(playing(DateTime.now()));
    await service.setEnabled(true);
    expect(service.status.value, DiscordPresenceStatus.sdkUnavailable);
    expect(player.playbackState.value.playing, isTrue);
    await tester.runAsync(service.dispose);
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('saved iOS account rotates refresh token and waits for ready', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final stored = <String?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize') return true;
      if (call.method == 'refresh') {
        expect((call.arguments as Map)['refresh'], 'previous-refresh');
        return {
          'access': 'temporary-access',
          'refresh': 'rotated-refresh',
          'expiresIn': 3600,
        };
      }
      return null;
    });
    final service = DiscordPresenceService(
      channel: channel,
      requiresLink: true,
      resolveArtwork: (_) async => null,
      readRefreshToken: () async => 'previous-refresh',
      writeRefreshToken: (token) async => stored.add(token),
      now: tester.binding.clock.now,
    );
    final player = BaseAudioHandler();
    service.bind(player);
    player.mediaItem.add(track('First'));
    player.playbackState.add(playing(tester.binding.clock.now()));
    await service.setEnabled(true);
    await tester.pump();
    expect(stored, ['rotated-refresh']);
    expect(calls.where((c) => c.method == 'authorize'), isEmpty);
    expect(calls.where((c) => c.method == 'update'), isEmpty);
    final handled = Completer<void>();
    messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('status', 'ready')),
      (_) => handled.complete(),
    );
    await tester.pump();
    await handled.future;
    expect(calls.where((c) => c.method == 'update'), hasLength(1));
    await service.forgetAccount();
    expect(stored, ['rotated-refresh', null]);
    expect(service.status.value, DiscordPresenceStatus.disabled);
    await tester.runAsync(service.dispose);
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('a start that found no activity is repeated when one appears', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    var hasActivity = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize') return hasActivity;
      return null;
    });
    final service = DiscordPresenceService(
      channel: channel,
      requiresLink: false,
      resolveArtwork: (_) async => null,
      now: tester.binding.clock.now,
    );
    final player = BaseAudioHandler();
    service.bind(player);
    player.mediaItem.add(track('First'));
    player.playbackState.add(playing(tester.binding.clock.now()));
    await service.setEnabled(true);
    expect(service.status.value, DiscordPresenceStatus.sdkUnavailable);
    hasActivity = true;
    final handled = Completer<void>();
    messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('status', 'available')),
      (_) => handled.complete(),
    );
    await tester.pump();
    await handled.future;
    await tester.pump();
    expect(calls.where((c) => c.method == 'initialize'), hasLength(2));
    expect(calls.where((c) => c.method == 'update'), hasLength(1));
    await tester.runAsync(service.dispose);
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('an offline refresh keeps the account and is repeated', (
    tester,
  ) async {
    final stored = <String?>[];
    var online = false;
    var rejected = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'initialize') return true;
      if (call.method == 'refresh') {
        if (rejected) throw PlatformException(code: 'authorization_failed');
        if (!online) throw PlatformException(code: 'network');
        return {
          'access': 'temporary-access',
          'refresh': 'rotated-refresh',
          'expiresIn': 3600,
        };
      }
      return null;
    });
    final service = DiscordPresenceService(
      channel: channel,
      requiresLink: true,
      resolveArtwork: (_) async => null,
      readRefreshToken: () async => 'previous-refresh',
      writeRefreshToken: (token) async => stored.add(token),
    );
    await service.setEnabled(true);
    expect(service.status.value, DiscordPresenceStatus.unavailable);
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(service.status.value, DiscordPresenceStatus.unavailable);
    expect(stored, isEmpty);
    online = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(stored, ['rotated-refresh']);
    expect(service.status.value, DiscordPresenceStatus.connecting);

    // A token Discord rejects still asks for the link again.
    rejected = true;
    await service.setEnabled(false);
    await service.setEnabled(true);
    expect(service.status.value, DiscordPresenceStatus.linkRequired);
    await tester.runAsync(service.dispose);
    messenger.setMockMethodCallHandler(channel, null);
  });
}
