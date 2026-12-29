import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/download_history_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/track_metadata_screen.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/services/music_player_service.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/tooltip_finder.dart';

class _Settings extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings(playerMode: 'internal');
}

class _Handler extends Fake implements MusicPlayerHandler {}

class _Player extends MusicPlayerController {
  final played = <PlayableMedia>[];

  @override
  Future<MusicPlayerHandler?> ensureInitialized() async => _Handler();

  @override
  Future<void> playSingle(PlayableMedia item) async => played.add(item);

  final queued = <PlayableMedia>[];

  @override
  Future<void> addToQueue(PlayableMedia item) async => queued.add(item);
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.zuancrisp.mosix/backend');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'safStat' => jsonEncode({'exists': true, 'size': 100}),
        'readAudioMetadata' => jsonEncode({
          'duration': 190,
          if ((call.arguments as Map)['file_path'].toString().endsWith('.opus'))
            'duration_estimated': true,
        }),
        'readFileMetadata' || 'getSafFileModTimes' => '{}',
        'extractCoverToFile' => jsonEncode({'error': 'No cover'}),
        _ => null,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  for (final mosix in [false, true]) {
    final play = mosix ? find.text('Play') : findByTooltip('Play');
    for (final local in [false, true]) {
      for (final format in ['flac', 'opus']) {
        for (final menu in [false, if (mosix) true]) {
          testWidgets('metadata Play carries $format file information '
              '(Mosix=$mosix, local=$local, menu=$menu)', (tester) async {
            _phone(tester);
            final player = _Player();
            final bitDepth = format == 'flac' ? 24 : null;
            final sampleRate = format == 'flac' ? 96000 : 48000;
            final bitrate = format == 'flac' ? 2800 : 192;
            final path = 'content://library/document/song.$format';
            final screen = local
                ? TrackMetadataScreen(
                    localItem: LocalLibraryItem(
                      id: 'local-song',
                      trackName: 'Song',
                      artistName: 'Artist',
                      albumName: 'Album',
                      filePath: path,
                      scannedAt: DateTime(2026),
                      duration: 210,
                      bitDepth: bitDepth,
                      sampleRate: sampleRate,
                      bitrate: bitrate,
                      format: format,
                      explicit: true,
                    ),
                  )
                : TrackMetadataScreen(
                    item: DownloadHistoryItem(
                      id: 'downloaded-song',
                      trackName: 'Song',
                      artistName: 'Artist',
                      albumName: 'Album',
                      filePath: path,
                      service: 'example-provider',
                      downloadedAt: DateTime(2026),
                      duration: 210,
                      bitDepth: bitDepth,
                      sampleRate: sampleRate,
                      bitrate: bitrate,
                      format: format,
                      quality: format == 'flac'
                          ? '24-bit/96kHz'
                          : 'OPUS 192kbps',
                      explicit: true,
                    ),
                  );
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  settingsProvider.overrideWith(_Settings.new),
                  musicPlayerControllerProvider.overrideWithValue(player),
                ],
                child: MaterialApp(
                  theme: mosix
                      ? MosixTheme.build(Brightness.dark)
                      : AppTheme.dark(),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: screen,
                ),
              ),
            );
            await tester.pumpAndSettle();
            // Lyrics a file lacks are asked for once more after a moment.
            await tester.pump(const Duration(seconds: 6));
            await tester.pumpAndSettle();
            if (menu) {
              await tester.tap(findByTooltip('Show menu'));
              await tester.pumpAndSettle();
              await tester.tap(
                find.descendant(
                  of: find.byType(MosixContextMenu),
                  matching: find.text('Play'),
                ),
              );
            } else {
              // Play is in the header, on the first screen.
              await tester.tap(play);
            }
            await tester.pumpAndSettle();

            final media = player.played.single;
            expect(media.source, path);
            expect(media.title, 'Song');
            expect(media.artist, 'Artist');
            expect(media.album, 'Album');
            expect(
              media.duration,
              Duration(seconds: format == 'flac' ? 190 : 210),
            );
            expect(media.bitDepth, bitDepth);
            expect(media.sampleRate, sampleRate);
            expect(media.bitrate, bitrate);
            expect(media.format, format);
            expect(media.explicit, isTrue);

            final reads = <String>[];
            final metadata = PlayerMetadataController(
              readMetadata: (path) async {
                reads.add(path);
                return {};
              },
            );
            addTearDown(metadata.dispose);
            // The player must show the known quality without opening Lyrics
            // or copying the SAF document for a full metadata probe.
            await metadata.load(media.toMediaItem());
            expect(
              metadata.qualityLabel,
              format == 'flac'
                  ? 'FLAC  ·  24-bit  ·  96 kHz'
                  : 'OPUS  ·  48 kHz  ·  192 kbps',
            );
            expect(reads, isEmpty);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    for (final exists in [true, false]) {
      testWidgets('metadata header holds the song actions '
          '(Mosix=$mosix, file exists=$exists)', (tester) async {
        _phone(tester);
        if (!exists) {
          messenger.setMockMethodCallHandler(channel, (call) async {
            return switch (call.method) {
              'safStat' => jsonEncode({'exists': false}),
              _ => null,
            };
          });
        }
        final player = _Player();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(_Settings.new),
              musicPlayerControllerProvider.overrideWithValue(player),
            ],
            child: MaterialApp(
              theme: mosix
                  ? MosixTheme.build(Brightness.dark)
                  : AppTheme.dark(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: TrackMetadataScreen(
                localItem: LocalLibraryItem(
                  id: 'local-song',
                  trackName: 'Song',
                  artistName: 'Artist',
                  albumName: 'Album',
                  filePath: 'content://library/document/song.flac',
                  scannedAt: DateTime(2026),
                  format: 'flac',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Lyrics a file lacks are asked for once more after a moment.
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();

        // The round actions need the file. Without it Mosix keeps Play and
        // Material offers the song again in its place.
        expect(play, mosix || exists ? findsOneWidget : findsNothing);
        final round = exists ? findsOneWidget : findsNothing;
        expect(findByTooltip('Edit Metadata'), round);
        expect(findByTooltip('Add to queue'), round);
        // Delete is kept to the More menu.
        expect(find.text('Delete'), findsNothing);

        if (play.evaluate().isNotEmpty) await tester.tap(play);
        await tester.pumpAndSettle();
        expect(player.played, hasLength(exists ? 1 : 0));
        if (exists) {
          await tester.tap(findByTooltip('Add to queue'));
          await tester.pumpAndSettle();
          expect(player.queued.single.title, 'Song');
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Add to queue takes the song a swipe moved to '
        '(Mosix=$mosix)', (tester) async {
      _phone(tester);
      final player = _Player();
      LocalLibraryItem song(String id, String title) => LocalLibraryItem(
        id: id,
        trackName: title,
        artistName: 'Artist',
        albumName: 'Album',
        filePath: 'content://library/document/$id.flac',
        scannedAt: DateTime(2026),
        format: 'flac',
      );
      final songs = [song('first', 'First'), song('second', 'Second')];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_Settings.new),
            musicPlayerControllerProvider.overrideWithValue(player),
          ],
          child: MaterialApp(
            theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TrackMetadataScreen(
              localItem: songs.first,
              localNavigationItems: songs,
              navigationIndex: 0,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.fling(
        find.byType(TrackMetadataScreen),
        const Offset(-300, 0),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsWidgets);

      await tester.tap(findByTooltip('Add to queue'));
      await tester.pumpAndSettle();
      expect(player.queued.single.title, 'Second');
      expect(player.queued.single.source, songs.last.filePath);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Play on a CUE sheet track plays it (Mosix=$mosix)', (
      tester,
    ) async {
      _phone(tester);
      final player = _Player();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_Settings.new),
            musicPlayerControllerProvider.overrideWithValue(player),
          ],
          child: MaterialApp(
            theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TrackMetadataScreen(
              localItem: LocalLibraryItem(
                id: 'cue-song',
                trackName: 'Song',
                artistName: 'Artist',
                albumName: 'Album',
                filePath: 'content://library/document/album.cue#track01',
                scannedAt: DateTime(2026),
                format: 'cue+flac',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(
        player.played.single.source,
        'content://library/document/album.cue#track01',
      );
      expect(
        find.text(
          'This track is part of a CUE sheet. Use Split into Tracks first.',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
