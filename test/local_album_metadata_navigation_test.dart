import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/album_gap_fill_provider.dart';
import 'package:mosix/providers/download_history_provider.dart';
import 'package:mosix/providers/library_album_artwork_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/providers/player_motion_artwork_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/downloaded_album_screen.dart';
import 'package:mosix/screens/local_album_screen.dart';
import 'package:mosix/screens/track_metadata_screen.dart';
import 'package:mosix/services/library_album_artwork.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/services/motion_artwork_store.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/album_track_tile.dart';
import 'package:mosix/widgets/animation_utils.dart';
import 'package:mosix/widgets/library_album_rows.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';

import 'support/fixed_settings.dart';
import 'support/tooltip_finder.dart';

class _Playback extends PlaybackController {
  final played = <String>[];

  @override
  Future<void> playLocalLibraryQueue(
    List<LocalLibraryItem> items, {
    required LocalLibraryItem startItem,
  }) async {
    played.add(startItem.id);
  }
}

void main() {
  for (final internal in [false, true]) {
    testWidgets(
      'a CUE row plays only in the internal player (internal: $internal)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(430, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final playback = _Playback();
        final song = LocalLibraryItem(
          id: 'part',
          trackName: 'Part two',
          artistName: 'Artist',
          albumName: 'Album',
          filePath: '/missing/disc.cue#track02',
          scannedAt: DateTime(2026),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              libraryAlbumGapProvider.overrideWith((_, _) async => null),
              playbackProvider.overrideWith(() => playback),
              settingsProvider.overrideWith(
                () => FixedSettingsNotifier(
                  AppSettings(
                    playerMode: internal ? 'internal' : 'external',
                    librarySongTap: AppSettings.librarySongTapPlay,
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: LocalAlbumScreen(
                albumName: 'Album',
                artistName: 'Artist',
                tracks: [song],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Part two'));
        await tester.pump();
        expect(playback.played, internal ? ['part'] : isEmpty);
        expect(
          find.textContaining('Split into Tracks'),
          internal ? findsNothing : findsOneWidget,
        );
      },
    );
  }

  for (final mosix in [false, true]) {
    testWidgets('downloaded album order survives empty and reload ($mosix)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final loads = <Completer<List<DownloadHistoryItem>>>[];
      var revision = 0;
      final index = Provider<int>((_) => revision);
      final provider = downloadedAlbumTracksProvider(
        const DownloadedAlbumTracksRequest(
          albumName: 'Album',
          artistName: 'Artist',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryAlbumGapProvider.overrideWith((_, _) async => null),
            provider.overrideWith((ref) {
              ref.watch(index);
              final load = Completer<List<DownloadHistoryItem>>();
              loads.add(load);
              return load.future;
            }),
          ],
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DownloadedAlbumScreen(
              albumName: 'Album',
              artistName: 'Artist',
            ),
          ),
        ),
      );
      // The page itself opens at once, with its name over a skeleton.
      expect(find.byType(AlbumTrackListSkeleton), findsOneWidget);
      expect(find.text('Album'), findsWidgets);
      loads.single.complete([]);
      await tester.pumpAndSettle();
      expect(find.byType(AlbumTrackTile), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DownloadedAlbumScreen)),
      );
      container.invalidate(provider);
      await tester.pump();
      expect(find.byType(AlbumTrackListSkeleton), findsOneWidget);
      loads.last.complete([
        for (final disc in [2, 1])
          DownloadHistoryItem(
            id: '$disc',
            trackName: 'Disc $disc',
            artistName: 'Artist',
            albumName: 'Album',
            filePath: '/missing/song-$disc.flac',
            service: 'example',
            downloadedAt: DateTime.utc(2026),
            discNumber: disc,
            trackNumber: 1,
          ),
      ]);
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<AlbumTrackTile>(find.byType(AlbumTrackTile))
            .map((tile) => tile.trackName),
        ['Disc 1', 'Disc 2'],
      );
      final page = tester
          .state<LibraryAlbumRows<DownloadedAlbumScreen, DownloadHistoryItem>>(
            find.byType(DownloadedAlbumScreen),
          );
      expect(page.albumActions.items, hasLength(2));
      final first = tester.element(find.byType(AlbumTrackTile).first);
      // A new index is a dependency change, not a manual refresh.
      revision++;
      container.invalidate(index);
      await tester.pump();
      expect(loads, hasLength(3));
      expect(find.byType(AlbumTrackListSkeleton), findsNothing);
      expect(tester.element(find.byType(AlbumTrackTile).first), same(first));
      loads.last.complete([]);
      await tester.pumpAndSettle();
      expect(find.byType(AlbumTrackTile), findsNothing);
      expect(page.albumActions.items, isEmpty);
      expect(page.slideSelectIds, isEmpty);
      expect(tester.takeException(), isNull);
    });

    for (final tapPlays in [false, true]) {
      testWidgets(
        'album row opens metadata on ${tapPlays ? 'its info button' : 'a tap'} '
        'and plays on ${tapPlays ? 'a tap' : 'Play'} ($mosix)',
        (tester) => _albumRowTapTest(tester, mosix: mosix, tapPlays: tapPlays),
      );
    }

    testWidgets('artwork lookups that find nothing keep the album rows '
        '($mosix)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const path = '/missing/song-1.flac';
      final found =
          Completer<({String albumKey, AlbumArtworkRecord? record})?>();
      final motion = Completer<MotionArtwork?>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryAlbumArtworkForSongProvider(
              path,
            ).overrideWith((ref) => found.future),
            songMotionArtworkProvider((
              album: 'Album',
              artist: 'Artist',
              source: path,
            )).overrideWith((ref) => motion.future),
          ],
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LocalAlbumScreen(
              albumName: 'Album',
              artistName: 'Artist',
              tracks: [
                LocalLibraryItem(
                  id: '1',
                  trackName: 'Song 1',
                  artistName: 'Artist',
                  albumName: 'Album',
                  filePath: path,
                  trackNumber: 1,
                  scannedAt: DateTime(2026),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = tester.widget(find.byType(AlbumTrackTile));

      found.complete((albumKey: 'album', record: null));
      motion.complete(null);
      await tester.pumpAndSettle();
      expect(tester.widget(find.byType(AlbumTrackTile)), same(row));
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _albumRowTapTest(
  WidgetTester tester, {
  required bool mosix,
  required bool tapPlays,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final playback = _Playback();
  final navigator = GlobalKey<NavigatorState>();
  final tracks = [
    for (final number in [2, 1])
      LocalLibraryItem(
        id: '$number',
        trackName: 'Song $number',
        artistName: 'Artist',
        albumName: 'Album',
        filePath: '/missing/song-$number.flac',
        trackNumber: number,
        scannedAt: DateTime(2026),
      ),
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        libraryAlbumGapProvider.overrideWith((_, _) async => null),
        playbackProvider.overrideWith(() => playback),
        settingsProvider.overrideWith(
          () => FixedSettingsNotifier(
            AppSettings(
              librarySongTap: tapPlays
                  ? AppSettings.librarySongTapPlay
                  : AppSettings.librarySongTapDetails,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigator,
        theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LocalAlbumScreen(
          albumName: 'Album',
          artistName: 'Artist',
          tracks: tracks,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('Song 2'), 150);
  final row = find.byWidgetPredicate(
    (widget) => widget is AlbumTrackTile && widget.trackName == 'Song 2',
  );
  final button = find.descendant(of: row, matching: find.byType(IconButton));
  expect(
    find.descendant(of: row, matching: findByTooltip('Show details')),
    tapPlays && !mosix ? findsOneWidget : findsNothing,
  );
  // A Mosix phone row's More glyph opens a menu with details and Play.
  Future<void> tapButton(String menuLabel) async {
    await tester.tap(button);
    if (!mosix) return;
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(MosixContextMenu),
        matching: find.text(menuLabel),
      ),
    );
  }

  if (tapPlays) {
    await tapButton('Show details');
  } else {
    await tester.tap(find.text('Song 2'));
  }
  // Details wait a moment for the picture inside the file.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
  final metadata = tester.widget<TrackMetadataScreen>(
    find.byType(TrackMetadataScreen),
  );
  expect(metadata.localItem!.id, '2');
  expect(metadata.localNavigationItems!.map((track) => track.id), ['1', '2']);
  expect(metadata.navigationIndex, 1);
  expect(playback.played, isEmpty);
  navigator.currentState!.pop();
  await tester.pumpAndSettle();
  if (tapPlays) {
    await tester.tap(find.text('Song 2'));
  } else {
    await tapButton('Play');
  }
  await tester.pumpAndSettle();
  expect(playback.played, ['2']);
  expect(find.byType(TrackMetadataScreen), findsNothing);

  // Selection keeps the tap, whatever the setting.
  await tester.longPress(find.text('Song 2'));
  await tester.pumpAndSettle();
  expect(find.text('1 selected'), findsOneWidget);
  // The first row stays clear of the selection bar.
  await tester.tap(find.text('Song 1'));
  await tester.pumpAndSettle();
  expect(
    tester
        .widgetList<AlbumTrackTile>(find.byType(AlbumTrackTile))
        .map((tile) => tile.isSelected),
    [true, true],
  );
  expect(playback.played, ['2']);
  expect(find.byType(TrackMetadataScreen), findsNothing);
  expect(tester.takeException(), isNull);
}
