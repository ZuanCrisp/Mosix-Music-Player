import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/home_unfinished_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/library_mixes_provider.dart';
import 'package:mosix/providers/local_library_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/wishlist_owned_provider.dart';
import 'package:mosix/screens/library_tracks_folder_screen.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';
import 'support/tooltip_finder.dart';

CollectionTrackEntry _entry(int index) => CollectionTrackEntry(
  key: 'key-$index',
  track: Track(
    id: 'song-$index',
    name: 'Song $index',
    artistName: 'Artist',
    albumName: 'Album',
    duration: 180,
  ),
  addedAt: DateTime.utc(2026),
);

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(
    wishlist: [for (var i = 0; i < 3; i++) _entry(i)],
    isLoaded: true,
  );

  @override
  Future<int> removeWishlistTracks(Iterable<String> trackKeys) async {
    final keys = trackKeys.toSet();
    state = state.copyWith(
      wishlist: [
        for (final entry in state.wishlist)
          if (!keys.contains(entry.key)) entry,
      ],
    );
    return keys.length;
  }
}

class _History extends DownloadHistoryNotifier {
  @override
  DownloadHistoryState build() => DownloadHistoryState();

  void change() =>
      state = state.copyWith(loadedIndexVersion: state.loadedIndexVersion + 1);
}

class _Local extends LocalLibraryNotifier {
  @override
  LocalLibraryState build() => LocalLibraryState();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final collections = libraryCollectionsProvider.overrideWith(_Collections.new);
  final settings = settingsProvider.overrideWith(FixedSettingsNotifier.new);
  final local = localLibraryProvider.overrideWith(_Local.new);

  test('the count follows the Library and a failed lookup keeps the '
      'Wishlist\'s own', () async {
    final history = _History();
    final owned = {'song-1'};
    var fail = false;
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        collections,
        settings,
        local,
        downloadHistoryProvider.overrideWith(() => history),
        libraryMixesStartupProvider.overrideWithBuild((ref, _) => true),
        librarySongLookupProvider.overrideWithValue((songs) async {
          if (fail) throw StateError('No database');
          return [for (final song in songs) owned.contains(song.spotifyId)];
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(homeWishlistMissingProvider, (_, _) {});
    expect(await container.read(wishlistOwnedKeysProvider.future), {'key-1'});
    expect(container.read(homeWishlistMissingProvider), 2);

    owned.add('song-0');
    history.change();
    await container.pump();
    await container.read(wishlistOwnedKeysProvider.future);
    expect(container.read(homeWishlistMissingProvider), 1);

    fail = true;
    history.change();
    await container.pump();
    await expectLater(
      container.read(wishlistOwnedKeysProvider.future),
      throwsStateError,
    );
    expect(container.read(homeWishlistMissingProvider), 3);
  });

  for (final mosix in [false, true]) {
    testWidgets('the Wishlist removes the songs in the Library on request '
        '(mosix: $mosix)', (tester) async {
      tester.view.physicalSize = const Size(430, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final owned = {'song-0', 'song-2'};
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            collections,
            settings,
            local,
            downloadHistoryProvider.overrideWith(_History.new),
            librarySongLookupProvider.overrideWithValue(
              (songs) async => [
                for (final song in songs) owned.contains(song.spotifyId),
              ],
            ),
          ],
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LibraryTracksFolderScreen(
              mode: LibraryTracksFolderMode.wishlist,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Song 0'), findsOneWidget);

      Future<void> openMore() async {
        await tester.tap(findByTooltip('Show menu').first);
        await tester.pumpAndSettle();
      }

      final remove = find.text('Remove songs you have (2)');
      await openMore();
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 songs on your Wishlist are already'),
        findsOneWidget,
      );
      // Cancel keeps the list whole.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Song 0'), findsOneWidget);

      // A Material phone asked inside the menu, which is there again.
      if (mosix) await openMore();
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Song 0'), findsNothing);
      expect(find.text('Song 1'), findsOneWidget);
      expect(find.text('Song 2'), findsNothing);
      expect(find.text('Removed 2 songs'), findsOneWidget);

      // Nothing on the list is in the Library now, so More says nothing.
      await openMore();
      expect(find.textContaining('Remove songs you have'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
