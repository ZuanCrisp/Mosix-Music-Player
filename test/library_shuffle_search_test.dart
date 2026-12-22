import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/download_item.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/library_search_provider.dart';
import 'package:mosix/providers/local_library_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/queue_tab.dart';
import 'package:mosix/services/history_database.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/services/playable_media.dart' show PlayableMedia;
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:material_3_expressive/material_3_expressive.dart'
    show M3EButton;
import 'package:mosix/widgets/app_search_field.dart';
import 'package:mosix/widgets/tool_button_group.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'support/tooltip_finder.dart';

class _Settings extends SettingsNotifier {
  _Settings(this.viewMode);

  final String viewMode;

  @override
  AppSettings build() => AppSettings(
    defaultLibraryView: 'all',
    historyViewMode: viewMode,
    listeningStatisticsEnabled: false,
  );
}

/// Three downloaded songs. A [totalCount] above three says the database
/// holds more than the page loaded.
class _History extends DownloadHistoryNotifier {
  _History(this.count, this.totalCount);

  final int count;
  final int totalCount;

  @override
  DownloadHistoryState build() => DownloadHistoryState(
    items: [
      for (var index = 0; index < count; index++)
        DownloadHistoryItem(
          id: 'song-$index',
          trackName: 'Song $index',
          artistName: 'Artist',
          albumName: 'Album $index',
          filePath: '/music/song-$index.flac',
          service: 'example-provider',
          downloadedAt: DateTime(2026, 1, 10 - index),
        ),
    ],
    totalCount: totalCount,
  );
}

class _Local extends LocalLibraryNotifier {
  @override
  LocalLibraryState build() => LocalLibraryState();
}

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);
}

class _Queue extends DownloadQueueNotifier {
  @override
  DownloadQueueState build() => DownloadQueueState();
}

class _Playback extends PlaybackController {
  final queues = <List<String>>[];
  final starts = <int>[];

  @override
  Future<void> playMediaQueue(
    Iterable<PlayableMedia> queue, {
    required int startIndex,
    required String externalPath,
  }) async {
    queues.add([for (final media in queue) media.source]);
    starts.add(startIndex);
  }
}

class _Player extends MusicPlayerController {
  final shuffles = <bool>[];

  @override
  Future<void> setShuffle(bool enabled) async => shuffles.add(enabled);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final previousFactory = databaseFactoryOrNull;
    databaseFactory = databaseFactorySqflitePlugin;
    addTearDown(() => databaseFactory = previousFactory);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(paths, (_) async => '/test/documents');
    addTearDown(() => messenger.setMockMethodCallHandler(paths, null));
    // An empty database: the Library shows the in-memory History snapshot.
    const sqlite = MethodChannel('com.tekartik.sqflite');
    final versions = <int, int>{};
    messenger.setMockMethodCallHandler(sqlite, (call) async {
      final args = (call.arguments as Map?) ?? {};
      if (call.method == 'openDatabase') {
        final id = versions.length + 1;
        versions[id] = (args['path'] as String).endsWith('history.db')
            ? HistoryDatabase.schemaVersion
            : LibraryDatabase.schemaVersion;
        return {'id': id};
      }
      final sql = args['sql'] as String? ?? '';
      if (call.method == 'execute' && sql.contains('CREATE VIRTUAL TABLE')) {
        throw PlatformException(code: 'sqlite_error', message: 'no fts5');
      }
      if (call.method != 'query') return null;
      if (sql.toLowerCase().contains('pragma user_version')) {
        return {
          'columns': ['user_version'],
          'rows': [
            [versions[args['id']]],
          ],
        };
      }
      return {'columns': <String>[], 'rows': <List<Object?>>[]};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(sqlite, null));
  });
  tearDown(() => debugDesktopPlatformOverride = null);

  Future<void> settle(WidgetTester tester, [int frames = 20]) async {
    // A loading indicator spins while the database page is pending, so the
    // page never settles; pump for a bounded time instead.
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpLibrary(
    WidgetTester tester, {
    bool desktop = false,
    bool mosix = false,
    bool reduceMotion = false,
    String viewMode = 'list',
    int songCount = 3,
    int? totalCount,
    String? librarySection,
    List<Override> overrides = const [],
  }) async {
    debugDesktopPlatformOverride = desktop;
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final queue = DownloadQueueLookup.fromItems([
      if (songCount > 0)
        DownloadItem(
          id: 'completed',
          track: const Track(
            id: 'song',
            name: 'Song',
            artistName: 'Artist',
            albumName: 'Album',
            duration: 1000,
          ),
          service: 'example-provider',
          status: DownloadStatus.completed,
          createdAt: DateTime(2026),
        ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _Settings(viewMode)),
          downloadHistoryProvider.overrideWith(
            () => _History(songCount, totalCount ?? songCount),
          ),
          localLibraryProvider.overrideWith(_Local.new),
          libraryCollectionsProvider.overrideWith(_Collections.new),
          downloadQueueProvider.overrideWith(_Queue.new),
          downloadQueueLookupProvider.overrideWithValue(queue),
          ...overrides,
        ],
        child: MaterialApp(
          theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          // Mosix opens Songs as a section page from its Library root.
          home: Scaffold(
            body: QueueTab(
              librarySection: librarySection ?? (mosix ? 'all' : null),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(QueueTab)));

  Finder shuffleButton(WidgetTester tester, {required bool mosix}) {
    final l10n = l10nOf(tester);
    // Material's Shuffle is a segment of the tool group.
    return (mosix
            ? find.text(l10n.actionShuffle)
            : find.byWidgetPredicate(
                (widget) =>
                    widget is M3EButton && widget.tooltip == l10n.actionShuffle,
              ))
        .hitTestable();
  }

  /// Mosix on a computer keeps Shuffle in the toolbar's More menu.
  Future<Finder> revealShuffle(
    WidgetTester tester, {
    required bool desktop,
    required bool mosix,
  }) async {
    if (desktop && mosix) {
      await tester.tap(
        findByTooltip(const DefaultMaterialLocalizations().moreButtonTooltip),
      );
      await settle(tester, 10);
    }
    return shuffleButton(tester, mosix: mosix);
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text(label)),
    );
    await settle(tester, 40);
  }

  for (final desktop in [false, true]) {
    for (final mosix in [false, true]) {
      final views = mosix ? ['list'] : ['list', 'grid'];
      for (final viewMode in views) {
        testWidgets('Songs offers Shuffle (desktop: $desktop, '
            'Mosix: $mosix, view: $viewMode)', (tester) async {
          await pumpLibrary(
            tester,
            desktop: desktop,
            mosix: mosix,
            viewMode: viewMode,
          );
          final shuffle = await revealShuffle(
            tester,
            desktop: desktop,
            mosix: mosix,
          );
          expect(shuffle, findsOneWidget);
          if (!mosix) {
            // The first of the page's tools, in their group and its colours,
            // with the group's 48dp target.
            final group = find.ancestor(
              of: shuffle,
              matching: find.byType(ToolButtonGroup),
            );
            expect(group, findsOneWidget);
            expect(tester.getSize(group).height, greaterThanOrEqualTo(48));
            final filter = find.descendant(
              of: group,
              matching: find.text(l10nOf(tester).libraryFilterTitle),
            );
            expect(
              tester.getTopLeft(shuffle).dx,
              lessThan(tester.getTopLeft(filter.first).dx),
            );
          }
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('Shuffle queues the listed songs with shuffle on '
          '(desktop: $desktop, Mosix: $mosix)', (tester) async {
        final lists = <LibrarySongListRequest>[];
        final playback = _Playback();
        final player = _Player();
        await pumpLibrary(
          tester,
          desktop: desktop,
          mosix: mosix,
          overrides: [
            playbackProvider.overrideWith(() => playback),
            musicPlayerControllerProvider.overrideWithValue(player),
            librarySongListProvider.overrideWith((ref, request) async {
              lists.add(request);
              return const [];
            }),
          ],
        );
        await tester.tap(
          await revealShuffle(tester, desktop: desktop, mosix: mosix),
        );
        await settle(tester, 10);

        // The page loaded every song, so nothing is read again.
        expect(lists, isEmpty);
        expect(player.shuffles, [true]);
        expect(playback.queues, [
          ['/music/song-0.flac', '/music/song-1.flac', '/music/song-2.flac'],
        ]);
        expect(playback.starts.single, inInclusiveRange(0, 2));
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final mosix in [false, true]) {
    testWidgets('Shuffle reads the whole filtered list the page shows in '
        'part (Mosix: $mosix)', (tester) async {
      UnifiedLibraryItem song(String id) =>
          UnifiedLibraryItem.fromDownloadHistory(
            DownloadHistoryItem(
              id: id,
              trackName: 'Track $id',
              artistName: 'Artist',
              albumName: 'Album',
              filePath: '/music/$id.flac',
              service: 'example-provider',
              downloadedAt: DateTime(2026),
            ),
          );
      final lists = <LibrarySongListRequest>[];
      final playback = _Playback();
      final player = _Player();
      await pumpLibrary(
        tester,
        mosix: mosix,
        totalCount: 10,
        overrides: [
          playbackProvider.overrideWith(() => playback),
          musicPlayerControllerProvider.overrideWithValue(player),
          librarySongListProvider.overrideWith((ref, request) async {
            lists.add(request);
            return [
              for (final id in ['a', 'b', 'c', 'd'])
                libraryPlaybackSong(song(id)),
            ];
          }),
        ],
      );
      final l10n = l10nOf(tester);
      await tester.tap(find.text(l10n.libraryFilterTitle).hitTestable());
      await settle(tester, 10);
      await tester.tap(find.text(l10n.libraryFilterDownloaded).last);
      await tester.ensureVisible(find.text(l10n.libraryFilterApply));
      await tester.tap(find.text(l10n.libraryFilterApply));
      await settle(tester, 10);

      await tester.tap(shuffleButton(tester, mosix: mosix));
      await settle(tester, 10);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(QueueTab)),
      );
      expect(lists, [
        (
          filterMode: 'all',
          sortMode: 'latest',
          source: 'downloaded',
          quality: null,
          format: null,
          metadata: null,
          includeLocal: container.read(settingsProvider).localLibraryEnabled,
        ),
      ]);
      expect(player.shuffles, [true]);
      expect(playback.queues, [
        ['/music/a.flac', '/music/b.flac', '/music/c.flac', '/music/d.flac'],
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Material shows Shuffle on Songs only', (tester) async {
    await pumpLibrary(tester);
    final l10n = l10nOf(tester);
    expect(shuffleButton(tester, mosix: false), findsOneWidget);

    for (final tab in [
      l10n.historyFilterAlbums,
      l10n.searchArtists,
      l10n.searchPlaylists,
      l10n.libraryFolders,
    ]) {
      await openTab(tester, tab);
      expect(shuffleButton(tester, mosix: false), findsNothing, reason: tab);
    }
    await openTab(tester, l10n.searchSongs);
    expect(shuffleButton(tester, mosix: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final mosix in [false, true]) {
    testWidgets('selecting songs hides Shuffle with the tools '
        '(Mosix: $mosix)', (tester) async {
      await pumpLibrary(tester, mosix: mosix);
      expect(shuffleButton(tester, mosix: mosix), findsOneWidget);

      await tester.longPress(find.text('Song 1').hitTestable());
      await settle(tester, 10);
      expect(shuffleButton(tester, mosix: mosix), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Material leaves song selection on another Library page', (
    tester,
  ) async {
    await pumpLibrary(tester);
    final l10n = l10nOf(tester);

    await tester.longPress(find.text('Song 1').hitTestable());
    await settle(tester, 10);
    expect(find.text(l10n.selectionSelected(1)), findsOneWidget);

    await openTab(tester, l10n.historyFilterAlbums);
    expect(find.text(l10n.selectionSelected(1)), findsNothing);
    await openTab(tester, l10n.searchSongs);
    expect(find.text(l10n.selectionSelected(1)), findsNothing);
    expect(shuffleButton(tester, mosix: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final section in ['albums', 'playlists']) {
    testWidgets('Mosix shows no Shuffle on the $section section', (
      tester,
    ) async {
      await pumpLibrary(tester, mosix: true, librarySection: section);
      expect(shuffleButton(tester, mosix: true), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final mosix in [false, true]) {
    testWidgets('an empty Library shows no Shuffle (Mosix: $mosix)', (
      tester,
    ) async {
      await pumpLibrary(tester, mosix: mosix, songCount: 0);
      expect(shuffleButton(tester, mosix: mosix), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final desktop in [false, true]) {
    for (final mosix in [false, true]) {
      for (final reduceMotion in [false, true]) {
        testWidgets('a hidden search field comes back from the header '
            '(desktop: $desktop, Mosix: $mosix, '
            'reduced motion: $reduceMotion)', (tester) async {
          await pumpLibrary(
            tester,
            desktop: desktop,
            mosix: mosix,
            reduceMotion: reduceMotion,
          );
          final l10n = l10nOf(tester);
          final action = findByTooltip(l10n.mosixSearch).hitTestable();
          final outer = tester
              .widget<NestedScrollView>(find.byType(NestedScrollView))
              .controller!;
          final focus = tester
              .widget<EditableText>(
                find.descendant(
                  of: find.byType(AppSearchField),
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode;

          // The field shows at the top, so the header repeats nothing.
          expect(action, findsNothing);

          // Mosix on a computer keeps the field in the toolbar.
          if (desktop && mosix) {
            outer.jumpTo(outer.position.maxScrollExtent);
            await settle(tester, 10);
            expect(action, findsNothing);
            expect(find.byType(AppSearchField).hitTestable(), findsOneWidget);
            expect(focus.hasFocus, isFalse);
            return;
          }

          outer.jumpTo(outer.position.maxScrollExtent);
          await settle(tester, 10);
          expect(action, findsOneWidget);
          expect(focus.hasFocus, isFalse);

          await tester.tap(action);
          await settle(tester, 30);
          expect(outer.offset, 0);
          expect(focus.hasFocus, isTrue);
          expect(action, findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
