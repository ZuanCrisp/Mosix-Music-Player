import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/app_action_button.dart';
import 'package:mosix/widgets/expressive_button.dart';
import 'package:mosix/widgets/mosix_player_queue.dart';
import 'package:mosix/widgets/player_queue_sheet.dart';

import 'support/tooltip_finder.dart';

class _Settings extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings();
}

class _Collections extends LibraryCollectionsNotifier {
  final added = <(String, List<String>)>[];

  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);

  @override
  Future<PlaylistAddBatchResult> addTracksToPlaylist(
    String playlistId,
    Iterable<Track> tracks, {
    bool preserveOccurrences = false,
  }) async {
    added.add((playlistId, [for (final track in tracks) track.name]));
    return PlaylistAddBatchResult(
      addedCount: tracks.length,
      alreadyInPlaylistCount: 0,
    );
  }
}

const _playlist = PlaylistPickerSummary(
  id: 'evening',
  name: 'Evening',
  trackCount: 4,
  containsAllRequestedTracks: false,
);

Future<_Collections> _pump(
  WidgetTester tester, {
  required bool mosix,
  required List<MediaItem> queue,
}) async {
  final collections = _Collections();
  final theme = mosix ? MosixTheme.build(Brightness.dark) : AppTheme.light();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(_Settings.new),
        libraryCollectionsProvider.overrideWith(() => collections),
        libraryPlaylistPickerSummariesProvider.overrideWith(
          (ref, request) async => [_playlist],
        ),
        currentMediaItemProvider.overrideWithBuild(
          (ref, notifier) => Stream.value(queue.firstOrNull),
        ),
        playQueueProvider.overrideWith((ref) => Stream.value(queue)),
        playbackStateProvider.overrideWith(
          (ref) => Stream.value(PlaybackState(queueIndex: 0)),
        ),
        playerCollectionTrackProvider.overrideWith(
          (ref, item) async => Track(
            id: item.id,
            name: item.title,
            artistName: 'Artist',
            albumName: 'Album',
            duration: 180,
          ),
        ),
      ],
      child: MaterialApp(
        theme: theme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: mosix
              ? MosixPlayerQueue(colorScheme: theme.colorScheme)
              : PlayerQueueSheet(
                  colorScheme: theme.colorScheme,
                  scrollController: ScrollController(),
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return collections;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final mosix in [false, true]) {
    testWidgets('the queue saves as a playlist in its order ($mosix)', (
      tester,
    ) async {
      final collections = await _pump(
        tester,
        mosix: mosix,
        queue: [
          for (final name in ['Current', 'Next', 'Last'])
            MediaItem(id: name, title: name, artist: 'Artist'),
        ],
      );
      await tester.tap(findByTooltip('Save queue as playlist'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Evening'));
      await tester.pump();
      // The picker's Done is the last action; the queue has its own below.
      final done = mosix
          ? tester
                .widget<AppActionButton>(find.byType(AppActionButton).last)
                .onPressed
          : tester
                .widget<ExpressiveButton>(find.byType(ExpressiveButton).last)
                .onPressed;
      done!();
      await tester.pumpAndSettle();
      expect(collections.added, hasLength(1));
      expect(collections.added.single.$1, 'evening');
      expect(collections.added.single.$2, ['Current', 'Next', 'Last']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the header fits a narrow phone ($mosix)', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(
        tester,
        mosix: mosix,
        queue: [MediaItem(id: 'one', title: 'One', artist: 'Artist')],
      );
      expect(findByTooltip('Save queue as playlist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty queue has nothing to save ($mosix)', (tester) async {
      await _pump(tester, mosix: mosix, queue: const []);
      final save = findByTooltip('Save queue as playlist');
      if (save.evaluate().isNotEmpty) {
        await tester.tap(save, warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(find.text('Evening'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
