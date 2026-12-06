import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/listening_statistics_screen.dart';
import 'package:mosix/services/listening_statistics.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_content_card.dart';
import 'package:mosix/widgets/desktop/desktop_page_controls.dart';
import 'package:mosix/widgets/settings_group.dart';

import 'support/fixed_settings.dart';

ListeningSummary _summary() => ListeningSummary.fromRows([
  for (var index = 0; index < 3; index++)
    {
      'day': '2026-10-0${index + 1}',
      'track_key': 'song$index',
      'title': 'Song $index',
      'artist': 'Artist $index',
      'album': 'Album',
      'milliseconds': (index + 1) * 120000,
      'plays': 1,
      'artwork': null,
    },
]);

Future<void> _pump(
  WidgetTester tester, {
  required bool mosix,
  required bool desktop,
  ListeningSummary? summary,
}) async {
  debugDesktopPlatformOverride = desktop;
  addTearDown(() => debugDesktopPlatformOverride = null);
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(FixedSettingsNotifier.new),
        listeningSummaryProvider.overrideWith(
          (ref, period) async => summary ?? _summary(),
        ),
      ],
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.dark) : ThemeData(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ListeningStatisticsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Mosix on a computer lists ranked rows without cards', (
    tester,
  ) async {
    await _pump(tester, mosix: true, desktop: true);
    expect(find.byType(AppContentCard), findsNothing);
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(SettingsGroup), findsNothing);
    // Three artists and three songs.
    expect(find.byType(DesktopRankRow), findsNWidgets(6));
    expect(
      tester.getSize(find.byType(DesktopRankRow).first).height,
      DesktopRankRow.height,
    );
    final heading = tester.widget<Text>(find.text('Top artists'));
    expect(heading.style?.fontSize, 15);
    expect(heading.style?.fontWeight, FontWeight.w600);
    final total = tester.widget<Text>(find.text('12 min'));
    expect(total.style?.fontSize, 26);
    expect(find.text('Rewind'), findsOneWidget);
    expect(find.text('Clear listening statistics'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mosix on a computer toggles recording with a checkbox', (
    tester,
  ) async {
    await _pump(tester, mosix: true, desktop: true);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ListeningStatisticsScreen)),
    );
    expect(container.read(settingsProvider).listeningStatisticsEnabled, true);
    await tester.tap(find.text('Record listening'));
    await tester.pump();
    expect(container.read(settingsProvider).listeningStatisticsEnabled, false);
  });

  testWidgets('Mosix on a computer switches to a year and back a year', (
    tester,
  ) async {
    final year = DateTime.now().year;
    await _pump(tester, mosix: true, desktop: true);
    expect(find.bySemanticsLabel('Previous year'), findsNothing);
    await tester.tap(find.text('$year'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Previous year'));
    await tester.pumpAndSettle();
    expect(find.text('${year - 1}'), findsOneWidget);
  });

  testWidgets('Mosix on a computer says so when nothing was played', (
    tester,
  ) async {
    await _pump(
      tester,
      mosix: true,
      desktop: true,
      summary: const ListeningSummary(),
    );
    expect(
      find.textContaining('Play music with the built-in player'),
      findsOneWidget,
    );
    expect(find.text('Top artists'), findsNothing);
    expect(find.byType(DesktopRankRow), findsNothing);
  });

  for (final (mosix, desktop) in [(true, false), (false, true)]) {
    testWidgets('mosix $mosix on desktop $desktop keeps the list tiles', (
      tester,
    ) async {
      await _pump(tester, mosix: mosix, desktop: desktop);
      expect(find.byType(AppContentCard), findsOneWidget);
      expect(find.byType(SettingsSwitchItem), findsOneWidget);
      expect(find.byType(DesktopRankRow), findsNothing);
      expect(find.byType(DesktopCheckRow), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
