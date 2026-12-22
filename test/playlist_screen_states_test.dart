import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/screens/playlist_screen.dart';
import 'package:mosix/services/platform_bridge.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/cover_viewer.dart';

const _channel = MethodChannel('com.zuancrisp.mosix/backend');

Future<void> _pumpPlaylist(
  WidgetTester tester, {
  required String playlistId,
  required bool mosix,
  required Future<Object?> Function() metadata,
  String? coverUrl,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        _channel,
        (call) async =>
            call.method == 'getProviderMetadata' ? metadata() : null,
      );
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );
  // Drops the cache load a previous case left waiting.
  await PlatformBridge.clearTrackCache();
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.light) : ThemeData(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PlaylistScreen(
          // The bridge shares a request in flight by id across cases.
          playlistId: playlistId,
          playlistName: 'Example Playlist',
          coverUrl: coverUrl,
          metadataProviderId: 'example-provider',
          tracks: const [],
        ),
      ),
    ),
  );
}

void main() {
  for (final mosix in [false, true]) {
    testWidgets('no song count while the playlist loads (mosix: $mosix)', (
      tester,
    ) async {
      final pending = Completer<Object?>();
      await _pumpPlaylist(
        tester,
        playlistId: 'loading-$mosix',
        mosix: mosix,
        metadata: () => pending.future,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('0 tracks'), findsNothing);
      pending.complete(null);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('no song count after the playlist failed (mosix: $mosix)', (
      tester,
    ) async {
      await _pumpPlaylist(
        tester,
        playlistId: 'failed-$mosix',
        mosix: mosix,
        metadata: () async =>
            throw PlatformException(code: 'failed', message: 'offline'),
      );
      // The bridge reads its lookup cache on real time first.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('0 tracks'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a playlist without songs offers Retry (mosix: $mosix)', (
      tester,
    ) async {
      await _pumpPlaylist(
        tester,
        playlistId: 'empty-$mosix',
        mosix: mosix,
        metadata: () async => jsonEncode({
          'playlist_info': {'name': 'Example Playlist'},
          'track_list': <Object>[],
        }),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('No tracks found'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('0 tracks'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('the header cover opens the cover viewer (mosix: $mosix)', (
      tester,
    ) async {
      final pending = Completer<Object?>();
      await _pumpPlaylist(
        tester,
        playlistId: 'cover-$mosix',
        mosix: mosix,
        coverUrl: 'https://example.com/playlist-cover.jpg',
        metadata: () => pending.future,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byType(CoverViewerTap).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CoverViewer), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(CoverViewer), findsNothing);
      pending.complete(null);
      await tester.pumpWidget(const SizedBox());
      // The header's colour read of the cover gives up after 5 seconds.
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
