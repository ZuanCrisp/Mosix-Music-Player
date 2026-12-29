import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/album_track_time.dart';
import 'package:mosix/providers/album_gap_fill_provider.dart';
import 'package:mosix/providers/download_history_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/downloaded_album_screen.dart';
import 'package:mosix/services/downloaded_embedded_cover_resolver.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/album_track_tile.dart';
import 'package:mosix/widgets/desktop/desktop_selection.dart';
import 'package:mosix/widgets/desktop/track_table.dart';
import 'package:mosix/widgets/header_toolbar_actions.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/now_playing_indicator.dart';
import 'package:mosix/widgets/song_row_tap.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_icon_finder.dart';
import 'support/re_enrich_settings.dart';
import 'support/tooltip_finder.dart';
import 'support/pump_frames.dart';

class _History extends DownloadHistoryNotifier {
  @override
  DownloadHistoryState build() => DownloadHistoryState();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mosix in [false, true]) {
    testWidgets(
      'desktop album format and duration follow Library preferences ($mosix)',
      (tester) => _rowsFollowPlayback(
        tester,
        mosix: mosix,
        tapPlays: false,
        desktop: true,
      ),
    );
    for (final tapPlays in [false, true]) {
      testWidgets(
        'downloaded album rows follow playback '
        '(mosix: $mosix, tapPlays: $tapPlays)',
        (tester) =>
            _rowsFollowPlayback(tester, mosix: mosix, tapPlays: tapPlays),
      );
    }
  }
}

Future<void> _rowsFollowPlayback(
  WidgetTester tester, {
  required bool mosix,
  required bool tapPlays,
  bool desktop = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  debugDesktopPlatformOverride = desktop;
  addTearDown(() => debugDesktopPlatformOverride = null);
  // Upright Material phones and tablets turn the current row into the player:
  // row_player_test.dart. A phone on its side does not.
  tester.view.physicalSize = desktop
      ? const Size(1200, 1200)
      : mosix
      ? const Size(430, 1200)
      : const Size(900, 430);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final cache = Directory.systemTemp.createTempSync('album_now_playing_');
  DownloadedEmbeddedCoverResolver.setPersistentCacheDirectoryForTesting(cache);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await DownloadedEmbeddedCoverResolver.resetMemoryStateForTesting();
      DownloadedEmbeddedCoverResolver.setPersistentCacheDirectoryForTesting(
        null,
      );
      await cache.delete(recursive: true);
    });
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(ReEnrichTestSettings.new),
        librarySongTapPlaysProvider.overrideWithValue(tapPlays),
        downloadHistoryProvider.overrideWith(_History.new),
        libraryAlbumGapProvider.overrideWith((_, _) async => null),
        libraryCollectionsProvider.overrideWithBuild(
          (_, _) => LibraryCollectionsState(isLoaded: true),
        ),
        downloadedAlbumTracksProvider(
          const DownloadedAlbumTracksRequest(
            albumName: 'Album',
            artistName: 'Artist',
          ),
        ).overrideWith(
          (ref) async => [
            for (final (index, id) in ['first', 'second'].indexed)
              DownloadHistoryItem(
                id: id,
                trackName: id == 'first' ? 'First' : 'Second',
                artistName: 'Artist',
                albumName: 'Album',
                filePath: '/music/$id.flac',
                service: 'example-provider',
                downloadedAt: DateTime(2026),
                trackNumber: index + 1,
                duration: 180,
              ),
          ],
        ),
        currentMediaItemProvider.overrideWithBuild(
          // A computer's current row is the player too, without these columns.
          (ref, notifier) => Stream.value(
            desktop ? null : const MediaItem(id: 'second', title: 'Second'),
          ),
        ),
        playbackPlayingProvider.overrideWith((ref) => true),
        playbackLoadingProvider.overrideWith((ref) => false),
      ],
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const DownloadedAlbumScreen(
          albumName: 'Album',
          artistName: 'Artist',
        ),
      ),
    ),
  );
  // The current row's glyph loops, so pump in bounded steps. Real file
  // IO from the cover lookups needs real time between the frames, or the
  // teardown waits for it forever.
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  if (desktop) {
    final table = find.byType(SliverTrackTable);
    final notifier = ProviderScope.containerOf(
      tester.element(table),
    ).read(settingsProvider.notifier);
    Finder text(String label) =>
        find.descendant(of: table, matching: find.text(label));
    expect(text('3:00'), findsNWidgets(2));
    final toolbar = find.byType(HeaderToolbarActions);
    final originalToolbar = tester.widget<HeaderToolbarActions>(toolbar);
    final original = tester.widget<SliverTrackTable>(table);
    const ids = ['first', 'second'];
    original.onSelect('first', DesktopClick.replace, ids);
    await tester.pump();
    final selected = tester.widget<SliverTrackTable>(table);
    expect(selected.selectedIds, {'first'});
    expect(selected.rows, same(original.rows));
    expect(tester.widget<HeaderToolbarActions>(toolbar), same(originalToolbar));
    selected.onSelect('first', DesktopClick.toggle, ids);
    await tester.pump();
    expect(tester.widget<SliverTrackTable>(table).rows, same(original.rows));
    notifier.setAlbumTrackTime(AlbumTrackTime.padded);
    notifier.setShowAlbumTrackFormat(true);
    await tester.pump();
    expect(
      tester.widget<SliverTrackTable>(table).rows,
      isNot(same(original.rows)),
    );
    expect(text('03:00'), findsNWidgets(2));
    expect(text('Artist • FLAC'), findsNWidgets(2));
    notifier.setAlbumTrackTime(AlbumTrackTime.hidden);
    await tester.pump();
    expect(text('03:00'), findsNothing);
    expect(
      tester.widget<SliverTrackTable>(table).columns,
      isNot(contains(TrackTableColumn.duration)),
    );
    return;
  }
  Finder row(String title) => find.byWidgetPredicate(
    (widget) => widget is AlbumTrackTile && widget.trackName == title,
  );
  expect(row('Second'), findsOneWidget);
  Finder rowText(String value) =>
      find.descendant(of: row('Second'), matching: find.text(value));
  // A phone row leaves out the album's own artist.
  const credit = 'FLAC';
  expect(rowText('Artist'), findsNothing);
  expect(rowText('3:00'), findsOneWidget);
  final settings = ProviderScope.containerOf(
    tester.element(row('Second')),
  ).read(settingsProvider.notifier);
  settings.setShowAlbumTrackFormat(true);
  settings.setAlbumTrackTime(AlbumTrackTime.padded);
  await tester.pump();
  expect(rowText(credit), findsOneWidget);
  expect(rowText('03:00'), findsOneWidget);
  settings.setAlbumTrackTime(AlbumTrackTime.hidden);
  await tester.pump();
  expect(rowText('03:00'), findsNothing);
  expect(rowText(credit), findsOneWidget);
  expect(tester.widget<AlbumTrackTile>(row('Second')).isCurrent, isTrue);
  expect(tester.widget<AlbumTrackTile>(row('First')).isCurrent, isFalse);
  // A Mosix phone row shows a More glyph in place of the play button.
  final rowGlyph = tapPlays || mosix ? findsNothing : findsOneWidget;
  expect(
    find.descendant(of: row('Second'), matching: findByTooltip('Pause')),
    rowGlyph,
  );
  expect(
    find.descendant(of: row('First'), matching: findByTooltip('Play')),
    rowGlyph,
  );
  // A tap plays, so each row's button opens the details instead.
  expect(
    findByTooltip('Show details'),
    tapPlays && !mosix ? findsNWidgets(2) : findsNothing,
  );
  expect(
    find.descendant(
      of: row('Second'),
      matching: find.byType(NowPlayingIndicator),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: row('Second'),
      matching: findAppIcon(mosix ? CupertinoIcons.pause_fill : Icons.pause),
    ),
    rowGlyph,
  );
  if (!mosix) return;
  // Its menu offers Pause for the playing row.
  await tester.tap(
    find.descendant(of: row('Second'), matching: findByTooltip('Show menu')),
  );
  await pumpFrames(tester);
  final menu = find.byType(MosixContextMenu);
  expect(find.descendant(of: menu, matching: find.text('Pause')), findsOne);
  expect(find.descendant(of: menu, matching: find.text('Play')), findsNothing);
}
