import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/desktop/track_table.dart';
import 'package:mosix/widgets/selection_action_button.dart';
import 'package:mosix/widgets/selection_bottom_bar.dart';
import 'package:mosix/widgets/settings_group.dart';

void main() {
  setUp(() => debugDesktopPlatformOverride = true);
  tearDown(() => debugDesktopPlatformOverride = null);

  Widget app({required bool mosix, required Widget child}) => MaterialApp(
    theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  test('Material desktop registers the compact tokens', () {
    expect(AppTheme.light().extension<AppTokens>(), same(AppTokens.desktop));
    debugDesktopPlatformOverride = false;
    expect(AppTheme.light().extension<AppTokens>(), same(AppTokens.standard));

    final desktop = AppTokens.desktop;
    final standard = AppTokens.standard;
    expect(desktop.rowPaddingV, lessThan(standard.rowPaddingV));
    expect(desktop.coverList, lessThan(standard.coverList));
    expect(
      desktop.headerExpandedHeight,
      lessThan(standard.headerExpandedHeight),
    );
    // Shapes, motion and the control target are not density.
    expect(desktop.radiusCard, standard.radiusCard);
    expect(desktop.motionMedium, standard.motionMedium);
    expect(desktop.minTouchTarget, standard.minTouchTarget);
  });

  testWidgets('desktop lists center past the style reading width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final mosix in [false, true]) {
      late double inset;
      late double rowHeight;
      await tester.pumpWidget(
        app(
          mosix: mosix,
          child: Builder(
            builder: (context) {
              inset = wideListInset(context);
              rowHeight = TrackTableLayout.rowMinHeightFor(context);
              return const SizedBox();
            },
          ),
        ),
      );
      // MaterialApp animates a theme change; settle so the new theme applies.
      await tester.pumpAndSettle();
      expect(
        inset,
        mosix
            ? (1920 - desktopContentMaxWidth) / 2
            : (1920 - desktopMaterialContentMaxWidth) / 2,
        reason: 'Mosix=$mosix',
      );
      expect(rowHeight, mosix ? 40 : 44, reason: 'Mosix=$mosix');
    }
  });

  testWidgets('Material desktop settings rows use the compact density', (
    tester,
  ) async {
    for (final desktop in [true, false]) {
      debugDesktopPlatformOverride = desktop;
      await tester.pumpWidget(
        app(
          mosix: false,
          child: SettingsGroup(
            children: [
              SettingsItem(
                icon: Icons.tune,
                title: 'Row',
                onTap: () {},
                showDivider: false,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final height = tester.getSize(find.byType(SettingsItem)).height;
      expect(
        height,
        desktop ? lessThanOrEqualTo(48) : greaterThanOrEqualTo(56),
        reason: 'desktop=$desktop',
      );
    }
  });

  testWidgets('desktop selection toolbar drops the handle and lays actions '
      'in a row', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget bar() => Align(
      alignment: Alignment.bottomCenter,
      child: SelectionBottomBar(
        selectedCount: 2,
        allSelected: false,
        onClose: () {},
        onToggleSelectAll: () {},
        bottomPadding: 0,
        children: [
          SelectionActionGrid(
            children: [
              for (final label in ['Convert', 'Apply ReplayGain to 2 songs'])
                Builder(
                  builder: (context) => SelectionActionButton(
                    icon: Icons.swap_horiz,
                    label: label,
                    onPressed: () {},
                    colorScheme: Theme.of(context).colorScheme,
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    for (final desktop in [true, false]) {
      debugDesktopPlatformOverride = desktop;
      await tester.pumpWidget(app(mosix: false, child: bar()));
      await tester.pumpAndSettle();
      final buttons = find.byType(SelectionActionButton);
      final first = tester.getRect(buttons.at(0));
      final second = tester.getRect(buttons.at(1));
      // The button surface inside the focus ring outset and the tap target
      // padding. The expressive button renders its own Material copy and
      // excludes inner semantics, so match by name and walk every element.
      final surface = tester.getSize(
        find
            .descendant(
              of: buttons.at(0),
              matching: find.byWidgetPredicate(
                (widget) => widget.runtimeType.toString() == 'Material',
                skipOffstage: false,
              ),
              skipOffstage: false,
            )
            .first,
      );
      if (desktop) {
        expect(find.byType(AppSheetHandle), findsNothing);
        expect(find.textContaining('Tap'), findsNothing);
        expect(second.top, closeTo(first.top, 0.01));
        expect(second.width, isNot(closeTo(first.width, 0.01)));
        expect(surface.height, 40);
      } else {
        expect(find.byType(AppSheetHandle), findsOneWidget);
        expect(second.width, closeTo(first.width, 0.01));
        expect(surface.height, greaterThanOrEqualTo(48));
      }
    }
  });

  testWidgets('a Mosix computer spaces a tab title as the reference app', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        mosix: true,
        child: const CustomScrollView(
          slivers: [AppSliverHeader.tabRoot(title: 'Home')],
        ),
      ),
    );
    final style = DefaultTextStyle.of(
      tester.element(find.text('Home')),
    ).style.merge(tester.widget<Text>(find.text('Home')).style);
    expect(style.letterSpacing, 0.4);
  });

  for (final height in [1000.0, 700.0]) {
    testWidgets('a pushed page title clears its back button at $height', (
      tester,
    ) async {
      tester.view.physicalSize = Size(1280, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          mosix: false,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(
                    body: CustomScrollView(
                      slivers: [AppSliverHeader.page(title: 'Playlists')],
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // The tab root keeps the compact desktop header; a back button gets
      // the full one, with room between the button and the large title.
      final back = tester.getRect(find.byType(AppIconButton));
      // The large line; the bar's word may follow it.
      final title = tester.getRect(find.text('Playlists').first);
      expect(title.top - back.bottom, greaterThanOrEqualTo(12));
    });
  }
}
