import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/weekly_releases_provider.dart';
import 'package:mosix/screens/listening_statistics_screen.dart';
import 'package:mosix/screens/weekly_releases_screen.dart';
import 'package:mosix/services/listening_statistics.dart';
import 'package:mosix/services/weekly_releases.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/player_artwork.dart';

import 'support/fixed_settings.dart';

void main() {
  for (final mosix in [false, true]) {
    Widget app(Widget page) => MaterialApp(
      theme: mosix ? MosixTheme.build(Brightness.dark) : ThemeData(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: page,
    );
    testWidgets(
      'listening recap shows totals and supports annual view ($mosix)',
      (tester) async {
        final requested = <({int days, int year})>[];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(FixedSettingsNotifier.new),
              listeningSummaryProvider.overrideWith((ref, period) async {
                requested.add(period);
                return ListeningSummary.fromRows([
                  {
                    'day': '2026-10-01',
                    'track_key': 'one',
                    'title': 'One',
                    'artist': 'Artist',
                    'album': 'Album',
                    'milliseconds': 120000,
                    'plays': 1,
                    'artwork': '/covers/album.jpg',
                  },
                ]);
              }),
            ],
            child: app(const ListeningStatisticsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 play · 1 track · 1 active day'), findsOneWidget);
        // The expressive segmented group also lays out a measuring copy.
        await tester.tap(find.text('${DateTime.now().year}').first);
        await tester.pumpAndSettle();
        expect(requested.last.days, 0);
        expect(requested.last.year, DateTime.now().year);
        final artistTile = find.byWidgetPredicate(
          (widget) =>
              widget is ListTile &&
              widget.title is Text &&
              (widget.title! as Text).data == 'Artist',
        );
        await tester.scrollUntilVisible(artistTile, 150);
        await tester.pumpAndSettle();
        final artistArtwork = find.descendant(
          of: artistTile,
          matching: find.byType(PlayerArtwork),
        );
        expect(artistArtwork, findsOneWidget);
        expect(
          tester.widget<PlayerArtwork>(artistArtwork).artUri,
          '/covers/album.jpg',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'listening recap shows network covers and none for broken ones ($mosix)',
      (tester) async {
        const cover = 'network://nas/Album/cover.jpg';
        Map<String, Object?> row(String key, String artwork, int minutes) => {
          'day': '2026-10-01',
          'track_key': key,
          'title': key,
          'artist': key,
          'album': 'Album',
          'milliseconds': minutes * 60000,
          'plays': 1,
          'artwork': artwork,
        };
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(FixedSettingsNotifier.new),
              listeningSummaryProvider.overrideWith(
                (ref, period) async => ListeningSummary.fromRows([
                  row('Network', cover, 3),
                  row('Old', 'http://127.0.0.1:41234/7f3a', 2),
                ]),
              ),
            ],
            child: app(const ListeningStatisticsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        Finder tile(String title, {required bool artist}) =>
            find.byWidgetPredicate(
              (widget) =>
                  widget is ListTile &&
                  widget.title is Text &&
                  (widget.title! as Text).data == title &&
                  (widget.trailing == null) == artist,
            );
        Finder artwork(Finder tile) =>
            find.descendant(of: tile, matching: find.byType(PlayerArtwork));
        for (final (title, artist, expected) in [
          ('Network', true, cover),
          ('Old', true, null),
          ('Network', false, cover),
          ('Old', false, null),
        ]) {
          final row = tile(title, artist: artist);
          await tester.scrollUntilVisible(row, 150);
          await tester.pumpAndSettle();
          if (artist && expected == null) {
            expect(artwork(row), findsNothing);
          } else {
            expect(tester.widget<PlayerArtwork>(artwork(row)).artUri, expected);
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'new releases supports week/month and explains incomplete providers ($mosix)',
      (tester) async {
        final now = DateTime.now();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              weeklyReleasesProvider.overrideWith(
                (ref, refresh) async => WeeklyReleaseFeed(
                  [
                    for (final days in [1, 10])
                      WeeklyRelease(
                        id: '$days',
                        name: 'Release $days',
                        artist: 'Artist',
                        providerId: 'provider-a',
                        date: now.subtract(Duration(days: days)),
                      ),
                  ],
                  unavailableArtists: ['Other Artist'],
                ),
              ),
            ],
            child: app(const WeeklyReleasesScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Release 1'), findsOneWidget);
        expect(find.text('Release 10'), findsNothing);
        // The expressive segmented group also lays out a measuring copy.
        await tester.tap(find.text('30 days').first);
        await tester.pumpAndSettle();
        expect(find.text('Release 10'), findsOneWidget);
        expect(find.textContaining('Other Artist'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
