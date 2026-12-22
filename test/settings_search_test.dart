import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/settings/about_page.dart';
import 'package:mosix/screens/settings/settings_tab.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/settings_search_catalog.dart';
import 'package:mosix/widgets/settings_group.dart';

import 'support/page_back.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpSettings(WidgetTester tester, {ThemeData? theme}) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: theme ?? AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SettingsTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final mosix in [false, true]) {
    testWidgets('Settings scrolls to the last group and back ($mosix)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpSettings(
        tester,
        theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.light(),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      final about = find.text(l10n.settingsAbout);
      expect(find.text(l10n.settingsAppearance), findsOneWidget);
      if (!mosix) expect(about, findsNothing);
      final scroll = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(about, 240, scrollable: scroll);
      await tester.pumpAndSettle();
      expect(about.hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l10n.settingsAppearance),
        -240,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsAppearance).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('comment finds the download tag settings', (tester) async {
    await pumpSettings(tester);
    await tester.enterText(find.byType(TextField), 'comment');
    await tester.pump();
    expect(find.text('Tags to include in new downloads'), findsOneWidget);
  });

  testWidgets('finds controls nested inside a settings page', (tester) async {
    await pumpSettings(tester);

    await tester.enterText(find.byType(TextField), 'parallel downloads');
    await tester.pump();

    expect(find.text('Concurrent downloads'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(
      find.text('No settings found for "parallel downloads"'),
      findsNothing,
    );
  });

  for (final mosix in [false, true]) {
    testWidgets('broad search builds only visible grouped results ($mosix)', (
      tester,
    ) async {
      await pumpSettings(
        tester,
        theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.light(),
      );
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump();
      final group = tester.widget<SliverSettingsGroup>(
        find.byType(SliverSettingsGroup),
      );
      expect(group.itemCount, greaterThan(30));
      final rows = find.descendant(
        of: find.byType(SliverSettingsGroup),
        matching: find.byType(SettingsItem),
      );
      expect(rows.evaluate().length, lessThan(group.itemCount ~/ 2));
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('podcast and audiobook rows are found by search', (tester) async {
    await pumpSettings(tester);
    for (final (query, row, page) in [
      ('new episodes', 'Check for new episodes', 'Podcasts and audiobooks'),
      ('audiobook folders', 'Audiobook folders', 'Podcasts and audiobooks'),
      ('skip forward', 'Skip forward', 'Playback'),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text(row), findsWidgets, reason: query);
      expect(find.text(page), findsWidgets, reason: query);
    }
  });

  testWidgets('startup tab search follows Radio visibility', (tester) async {
    await pumpSettings(tester);
    await tester.enterText(find.byType(TextField), 'radio default tab');
    await tester.pumpAndSettle();
    final startup = find.text('Startup tab');
    expect(startup, findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsTab)),
    );
    container.read(settingsProvider.notifier).setShowRadioTab(true);
    await tester.pumpAndSettle();
    expect(startup, findsOneWidget);
    container.read(settingsProvider.notifier).setPlayerMode('external');
    await tester.pumpAndSettle();
    expect(startup, findsNothing);
  });

  testWidgets('network protocols are discoverable from Settings', (
    tester,
  ) async {
    await pumpSettings(tester);
    for (final query in ['SMB', 'WebDAV', 'NAS']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text('Network storage'), findsOneWidget);
    }
  });

  testWidgets('preferred lyrics are searchable with the mobile player', (
    tester,
  ) async {
    await pumpSettings(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(SettingsTab)));
    final title = l10n.lyricsLockScreenPreference;
    final entry = SettingsSearchCatalog(
      l10n,
    ).lyrics.singleWhere((entry) => entry.title == title);
    expect(entry.targetLabel, title);
    for (final term in [
      'romanization',
      'translation',
      'pronunciation',
      'transliteration',
    ]) {
      expect(entry.matches(SettingsSearchQuery('lock screen $term')), isTrue);
    }
    expect(
      SettingsSearchCatalog(
        l10n,
        builtInPlayer: false,
      ).lyrics.any((entry) => entry.title == title),
      isFalse,
    );
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    expect(
      SettingsSearchCatalog(l10n).lyrics.any((entry) => entry.title == title),
      isFalse,
    );
  });

  testWidgets('results point at rows their page builds', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)));
    final catalog = SettingsSearchCatalog(l10n);
    Set<String> titles(List<SettingsSearchEntry> entries) => {
      for (final entry in entries) entry.title,
    };

    expect(titles(catalog.library), contains(l10n.libraryAddFolder));
    final startup = catalog.app.singleWhere(
      (entry) => entry.title == l10n.optionsStartupTab,
    );
    expect(startup.matches(SettingsSearchQuery('default tab')), isTrue);
    expect(titles(catalog.library), isNot(contains(l10n.libraryFolder)));
    expect(titles(catalog.download), isNot(contains(l10n.downloadLossyFormat)));
    final clearAll = catalog.cache.singleWhere(
      (entry) => entry.title == l10n.cacheClearAll,
    );
    expect(clearAll.targetLabel, l10n.cacheClearAll);
  });

  testWidgets(
    'returning from a search result does not restore keyboard focus',
    (tester) async {
      await pumpSettings(tester);

      final searchField = find.byType(TextField);
      await tester.tap(searchField);
      await tester.enterText(searchField, 'build number');
      await tester.pump();

      final focusedField = tester.widget<TextField>(searchField);
      expect(focusedField.focusNode?.hasFocus, isTrue);
      expect(find.text('Version'), findsOneWidget);

      await tester.tap(find.text('Version'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutPage), findsOneWidget);

      await pageBack(tester);
      await tester.pumpAndSettle();

      final restoredField = tester.widget<TextField>(find.byType(TextField));
      expect(restoredField.focusNode?.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('Version'), findsOneWidget);
    },
  );

  testWidgets('search target scrolls into view with standard selected color', (
    tester,
  ) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SettingsSearchHighlightScope(
          targetLabel: 'Target setting',
          child: Scaffold(
            body: CustomScrollView(
              controller: scrollController,
              slivers: const [
                SliverToBoxAdapter(child: SizedBox(height: 1200)),
                SliverToBoxAdapter(
                  child: SettingsItem(title: 'Target setting'),
                ),
                SliverToBoxAdapter(child: SizedBox(height: 600)),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(scrollController.offset, greaterThan(0));
    final highlightFinder = find.byKey(
      const ValueKey('settings-highlight:Target setting'),
    );
    final highlighted = tester.widget<AnimatedContainer>(highlightFinder);
    final highlightedDecoration = highlighted.decoration! as BoxDecoration;
    final colorScheme = Theme.of(tester.element(highlightFinder)).colorScheme;
    expect(
      highlightedDecoration.color,
      colorScheme.primaryContainer.withValues(alpha: 0.3),
    );
    expect(highlightedDecoration.border, isNull);
    expect(highlightedDecoration.boxShadow, isNull);

    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));
    final faded = tester.widget<AnimatedContainer>(highlightFinder);
    final fadedDecoration = faded.decoration! as BoxDecoration;
    expect(fadedDecoration.color, Colors.transparent);
  });
}
