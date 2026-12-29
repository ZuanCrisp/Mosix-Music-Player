import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/library_search_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/queue_tab.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:material_3_expressive/material_3_expressive.dart'
    show M3EButton;
import 'package:mosix/widgets/app_choice_chip.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_search_field.dart';
import 'package:mosix/widgets/library_view_toggle.dart' show LibraryPill;
import 'package:mosix/widgets/tool_button_group.dart';
import 'package:mosix/widgets/track_card.dart';

import 'support/library_playback_recorder.dart';
import 'support/library_widget.dart';
import 'support/pump_frames.dart';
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

class _Player extends MusicPlayerController {
  final shuffles = <bool>[];

  @override
  Future<void> setShuffle(bool enabled) async => shuffles.add(enabled);
}

void main() {
  setUpLibraryWidget();
  const settle = pumpFrames;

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
      if (songCount > 0) completedLibraryDownload(),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _Settings(viewMode)),
          downloadHistoryProvider.overrideWith(
            () => _History(songCount, totalCount ?? songCount),
          ),
          ...librarySources(),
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

  /// A segment of Material's tool group.
  Finder toolButton(String tooltip) => find.byWidgetPredicate(
    (widget) => widget is M3EButton && widget.tooltip == tooltip,
  );

  Finder shuffleButton(WidgetTester tester, {required bool mosix}) {
    final l10n = l10nOf(tester);
    return (mosix
            ? find.text(l10n.actionShuffle)
            : toolButton(l10n.actionShuffle))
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

  /// Material's Library pages are pills on every size, tablets included.
  Future<void> openTab(WidgetTester tester, String label) async {
    final pill = find.descendant(
      of: find.byKey(const ValueKey('library-page-pills')),
      matching: find.byWidgetPredicate(
        (widget) => widget is LibraryPill && widget.label == label,
      ),
    );
    expect(pill, findsOneWidget, reason: label);
    await tester.ensureVisible(pill);
    await tester.pump();
    await tester.tap(pill);
    await settle(tester, 40);
  }

  for (final desktop in [false, true]) {
    testWidgets('a cover of the Songs grid pauses and plays its song '
        '(desktop: $desktop)', (tester) async {
      final playback = mediaItemPlaybackUiProvider((
        id: 'song-0',
        path: '/music/song-0.flac',
      ));
      var playing = true;
      await pumpLibrary(
        tester,
        desktop: desktop,
        viewMode: 'grid',
        songCount: 1,
        overrides: [
          playback.overrideWith(
            (ref) => (isCurrent: true, isPlaying: playing, isLoading: false),
          ),
        ],
      );
      // On the cover under a pointer, beside the name for a finger.
      final l10n = l10nOf(tester);
      Finder button(String tooltip) => find
          .descendant(
            of: desktop
                ? find.byType(TrackGridPlayButton)
                : find.byType(AppIconButton),
            matching: findByTooltip(tooltip),
          )
          .hitTestable();
      final pause = button(l10n.actionPause);
      final play = button(l10n.a11yPlayTrackByArtist('Song 0', 'Artist'));
      final container = ProviderScope.containerOf(tester.element(pause));
      expect(play, findsNothing);
      playing = false;
      container.invalidate(playback);
      await settle(tester, 5);
      expect(pause, findsNothing);
      expect(play, findsOneWidget);

      container
          .read(settingsProvider.notifier)
          .setLibrarySongTap(AppSettings.librarySongTapPlay);
      await settle(tester, 5);
      expect(play, findsNothing, reason: 'a tap on the cover plays now');
    });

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
            // One of the page's tools before Filter, in their group and its
            // colours, with the group's 48dp target.
            final group = find.ancestor(
              of: shuffle,
              matching: find.byType(ToolButtonGroup),
            );
            expect(group, findsOneWidget);
            expect(tester.getSize(group).height, greaterThanOrEqualTo(48));
            final filter = find.descendant(
              of: group,
              matching: toolButton(l10nOf(tester).libraryFilterTitle),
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
        final playback = LibraryPlaybackRecorder();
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

  testWidgets('Shuffle starts one song before preparing a long Library queue', (
    tester,
  ) async {
    final playback = LibraryPlaybackRecorder();
    final player = _Player();
    await pumpLibrary(
      tester,
      songCount: 1200,
      overrides: [
        playbackProvider.overrideWith(() => playback),
        musicPlayerControllerProvider.overrideWithValue(player),
        librarySongListProvider.overrideWith(
          (ref, request) async => [
            for (final item in ref.read(downloadHistoryProvider).items)
              libraryPlaybackSong(UnifiedLibraryItem.fromDownloadHistory(item)),
          ],
        ),
      ],
    );
    await tester.tap(await revealShuffle(tester, desktop: false, mosix: false));
    await settle(tester, 10);

    expect(player.shuffles, [true]);
    expect(playback.deferredStarts, hasLength(1));
    expect(playback.queues.single, hasLength(1200));
    expect(
      playback.paths.single,
      playback.queues.single[playback.starts.single],
    );
  });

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
      final playback = LibraryPlaybackRecorder();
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
      await tester.tap(
        (mosix
                ? find.text(l10n.libraryFilterTitle)
                : toolButton(l10n.libraryFilterTitle))
            .hitTestable(),
      );
      await settle(tester, 20);
      await tester.tap(find.text(l10n.libraryFilterDownloaded).last);
      await tester.ensureVisible(find.text(l10n.libraryFilterApply));
      await tester.pump();
      await tester.tap(find.text(l10n.libraryFilterApply));
      await settle(tester, 20);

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

  testWidgets('a phone keeps Apply at the foot of the filters and fills '
      'their chips', (tester) async {
    await pumpLibrary(tester);
    tester.view.physicalSize = const Size(393, 851);
    await settle(tester, 10);
    final l10n = l10nOf(tester);
    // On a phone Filters is an icon segment of the tool group.
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is M3EButton &&
                widget.tooltip == l10n.libraryFilterTitle,
          )
          .hitTestable(),
    );
    await settle(tester, 10);
    final apply = find.text(l10n.libraryFilterApply);
    expect(apply, findsOneWidget);
    // Apply sits outside the scrolling choices, in reach without scrolling.
    expect(
      find.ancestor(of: apply, matching: find.byType(SingleChildScrollView)),
      findsNothing,
    );
    // A quiet chip takes the step a group takes on the sheet, so it shows.
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    final scheme = Theme.of(tester.element(apply)).colorScheme;
    final chip = find.ancestor(
      of: find.text(l10n.libraryFilterDownloaded).last,
      matching: find.byType(AppChoiceChip),
    );
    final fills = tester
        .widgetList<Material>(
          find.descendant(of: chip, matching: find.byType(Material)),
        )
        .map((material) => material.color)
        .whereType<Color>()
        .where((color) => color.a > 0);
    expect(sheet.backgroundColor, scheme.surfaceContainerLow);
    expect(fills, contains(scheme.surfaceContainerHigh));
    await tester.tap(find.text(l10n.libraryFilterDownloaded).last);
    await tester.tap(apply);
    await settle(tester, 10);
    expect(apply, findsNothing);
    expect(tester.takeException(), isNull);
  });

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
          final action = find
              .byKey(const ValueKey('library-search-action'))
              .hitTestable();
          final outer = tester
              .widget<NestedScrollView>(find.byType(NestedScrollView))
              .controller!;
          FocusNode focusOf() => tester
              .widget<EditableText>(
                find.descendant(
                  of: find.byType(AppSearchField),
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode;

          // On a Material phone or tablet it opens out of a tool.
          final tool = !desktop && !mosix;
          expect(
            // Reduced motion keeps the tools as separate buttons.
            (reduceMotion
                    ? findByTooltip(l10n.mosixSearch)
                    : toolButton(l10n.mosixSearch))
                .hitTestable(),
            tool ? findsOneWidget : findsNothing,
          );
          final focus = tool ? null : focusOf();
          // It shows at the top, so the header repeats nothing.
          expect(action, findsNothing);

          // A computer keeps the field in the toolbar.
          if (desktop) {
            outer.jumpTo(outer.position.maxScrollExtent);
            await settle(tester, 10);
            expect(action, findsNothing);
            expect(find.byType(AppSearchField).hitTestable(), findsOneWidget);
            expect(focus!.hasFocus, isFalse);
            return;
          }

          outer.jumpTo(outer.position.maxScrollExtent);
          await settle(tester, 10);
          expect(action, findsOneWidget);
          expect(focus?.hasFocus ?? false, isFalse);

          await tester.tap(action);
          await settle(tester, 30);
          expect(outer.offset, 0);
          expect(focusOf().hasFocus, isTrue);
          expect(action, findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
