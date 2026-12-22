import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/providers/album_track_sort_provider.dart';
import 'package:mosix/providers/collection_suggestions_provider.dart';
import 'package:mosix/providers/download_history_provider.dart';
import 'package:mosix/providers/library_browse_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/screens/downloaded_album_screen.dart';
import 'package:mosix/screens/local_album_screen.dart';
import 'package:mosix/services/collection_suggestions.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/album_track_tile.dart';
import 'package:mosix/widgets/disc_separator_chip.dart';
import 'package:mosix/widgets/queue_swipe.dart';
import 'package:mosix/widgets/track_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends MusicPlayerController {
  final queued = <UnifiedLibraryItem>[];

  @override
  Future<void> enqueueLibraryItems(
    List<UnifiedLibraryItem> items, {
    bool playNext = false,
  }) async {
    expect(playNext, isTrue);
    queued.addAll(items);
  }
}

void main() {
  for (final mosix in [false, true]) {
    for (final downloaded in [false, true]) {
      testWidgets('long album builds discs and related songs near the viewport '
          '(downloaded=$downloaded, Mosix=$mosix)', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(430, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final tracks = [
          for (var disc = 32; disc >= 1; disc--)
            for (final number in [2, 1])
              LocalLibraryItem(
                id: '$disc-$number',
                trackName: 'Song $disc-$number',
                artistName: 'Artist',
                albumName: 'Album',
                filePath: '/missing/$disc-$number.flac',
                scannedAt: DateTime(2026),
                discNumber: disc,
                trackNumber: number,
              ),
        ];
        var suggestions = 0;
        var related = 0;
        final player = _Player();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              musicPlayerControllerProvider.overrideWithValue(player),
              queueSwipeEnabledProvider.overrideWithValue(true),
              downloadedAlbumTracksProvider.overrideWith(
                (_, _) async => [
                  for (final item in tracks)
                    DownloadHistoryItem(
                      id: item.id,
                      trackName: item.trackName,
                      artistName: item.artistName,
                      albumName: item.albumName,
                      filePath: item.filePath,
                      service: 'example',
                      downloadedAt: item.scannedAt,
                      discNumber: item.discNumber,
                      trackNumber: item.trackNumber,
                    ),
                ],
              ),
              libraryBrowsePageLoaderProvider.overrideWithValue((_) async {
                related++;
                return const LibraryBrowsePage([]);
              }),
              collectionSuggestionsProvider.overrideWith((_, _) async {
                suggestions++;
                return CollectionSuggestions.empty;
              }),
            ],
            child: MaterialApp(
              theme: mosix
                  ? MosixTheme.build(Brightness.light)
                  : AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: downloaded
                  ? const DownloadedAlbumScreen(
                      albumName: 'Album',
                      artistName: 'Artist',
                    )
                  : LocalAlbumScreen(
                      albumName: 'Album',
                      artistName: 'Artist',
                      tracks: tracks,
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final labels = find.byType(DiscSeparatorChip, skipOffstage: false);
        final tiles = find.byType(AlbumTrackTile, skipOffstage: false);
        expect(labels.evaluate().length, lessThan(10));
        expect(tiles.evaluate().length, lessThan(20));
        expect((suggestions, related), (0, 0));
        expect(find.text('Song 1-1'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('Song 32-2'), 500);
        await tester.pumpAndSettle();
        expect(
          tester.widgetList<DiscSeparatorChip>(labels).last.discNumber,
          32,
        );
        for (final number in [1, 2]) {
          final segment = tester.widget<TrackCardSegment>(
            find.byKey(ValueKey('32-$number')),
          );
          expect(segment.first, number == 1);
          expect(segment.last, number == 2);
        }
        expect((suggestions, related), (1, 1));
        await tester.scrollUntilVisible(find.text('Song 1-1'), -500);
        await tester.pumpAndSettle();
        expect(find.text('Song 1-1'), findsOneWidget);
        // A custom order crosses discs and drops the separators.
        final container = ProviderScope.containerOf(
          tester.element(tiles.first),
        );
        container
            .read(albumTrackChoicesProvider.notifier)
            .setCustom((album: 'Album', artist: 'Artist'), ['Song 32-2']);
        await tester.pumpAndSettle();
        expect(labels, findsNothing);
        final first = tester.widget<AlbumTrackTile>(tiles.first);
        expect(first.trackName, 'Song 32-2');
        await first.queueSwipe!.enqueue(playNext: true);
        final queued = player.queued.single;
        expect(
          downloaded ? queued.historyItem?.id : queued.localItem?.id,
          '32-2',
        );
        await tester.scrollUntilVisible(find.text('Song 32-1'), 500);
        await tester.pumpAndSettle();
        expect((suggestions, related), (1, 1));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
