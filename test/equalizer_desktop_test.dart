import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/equalizer_settings.dart';
import 'package:mosix/providers/equalizer_provider.dart';
import 'package:mosix/screens/equalizer_screen.dart';
import 'package:mosix/services/playback_equalizer.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_switch.dart';
import 'package:mosix/widgets/desktop/desktop_page_controls.dart';
import 'package:mosix/widgets/desktop/desktop_push_button.dart';
import 'package:mosix/widgets/desktop/desktop_sheet_controls.dart'
    show DesktopSlider, DesktopValueLabel;
import 'package:mosix/widgets/mosix_level_slider.dart';
import 'package:mosix/widgets/settings_group.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required bool mosix,
  required bool desktop,
}) async {
  debugDesktopPlatformOverride = desktop;
  addTearDown(() => debugDesktopPlatformOverride = null);
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.dark) : ThemeData(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const EqualizerScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    playbackEqualizer.value = const EqualizerSettings();
    playbackEqualizerError.value = null;
  });

  testWidgets('Mosix on a computer uses checkboxes and no grouped cards', (
    tester,
  ) async {
    final container = await _pump(tester, mosix: true, desktop: true);
    expect(find.byType(SettingsGroup), findsNothing);
    expect(find.byType(AppSwitch), findsNothing);
    // On, headroom, limiter and compressor.
    expect(find.byType(DesktopCheckRow), findsNWidgets(4));
    final heading = tester.widget<Text>(find.text('Bands'));
    expect(heading.style?.fontSize, 15);
    final faders = tester
        .widgetList<MosixLevelSlider>(find.byType(MosixLevelSlider))
        .where((slider) => slider.vertical);
    expect(faders, hasLength(10));
    expect(faders.every((slider) => slider.knobRadius == 7.25), isTrue);
    expect(find.text('Reset'), findsOneWidget);

    expect(container.read(equalizerProvider).settings.enabled, isFalse);
    await tester.tap(find.text('Enable equalizer'));
    await tester.pump();
    expect(container.read(equalizerProvider).settings.enabled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mosix on a computer picks a preset from the pop-up', (
    tester,
  ) async {
    final container = await _pump(tester, mosix: true, desktop: true);
    // Untouched settings match the Flat preset.
    await tester.tap(find.text('Flat').first);
    await tester.pumpAndSettle();
    expect(find.text('Save preset'), findsOneWidget);
    expect(find.text('Import preset'), findsOneWidget);
    final rock = EqualizerPreset.builtIn.firstWhere((p) => p.name == 'Rock');
    await tester.tap(find.text('Rock').last);
    await tester.pumpAndSettle();
    expect(
      container.read(equalizerProvider).settings.gains,
      rock.settings.gains,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mosix on a computer lists filters with checkboxes', (
    tester,
  ) async {
    final container = await _pump(tester, mosix: true, desktop: true);
    container
        .read(equalizerProvider.notifier)
        .update(
          const EqualizerSettings(
            parametric: true,
            filters: [EqualizerFilter(frequency: 220, gain: -2)],
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('220 Hz'), findsOneWidget);
    expect(find.text('Add filter'), findsOneWidget);
    // The filter's box joins the four page checkboxes.
    expect(find.byType(DesktopCheckRow), findsNWidgets(5));
    await tester.tap(find.bySemanticsLabel(RegExp('220 Hz')).first);
    await tester.pump();
    expect(
      container.read(equalizerProvider).settings.filters.single.enabled,
      isFalse,
    );
  });

  testWidgets('Mosix on a computer edits a filter in a compact panel', (
    tester,
  ) async {
    final container = await _pump(tester, mosix: true, desktop: true);
    container
        .read(equalizerProvider.notifier)
        .update(
          const EqualizerSettings(
            parametric: true,
            filters: [EqualizerFilter(frequency: 220, gain: -2)],
          ),
        );
    await tester.pumpAndSettle();
    await tester.tap(find.text('220 Hz'));
    await tester.pumpAndSettle();
    // Thin sliders under 13 pt labels with a small pencil each.
    expect(find.byType(DesktopSlider), findsNWidgets(3));
    expect(find.byType(DesktopValueLabel), findsNWidgets(3));
    final pencils = find.byWidgetPredicate(
      (w) => w is DesktopGlyphButton && w.icon == CupertinoIcons.pencil,
    );
    expect(pencils, findsNWidgets(3));
    expect(tester.getSize(pencils.first), const Size(22, 22));
    final buttons = find.byType(DesktopPushButton);
    expect(buttons, findsNWidgets(2));
    expect(tester.widget<DesktopPushButton>(buttons.first).destructive, isTrue);
    expect(tester.widget<DesktopPushButton>(buttons.last).accent, isTrue);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSlider), findsNothing);
    expect(container.read(equalizerProvider).settings.filters, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  for (final (mosix, desktop) in [(true, false), (false, true)]) {
    testWidgets('mosix $mosix on desktop $desktop edits a filter with '
        'its own sliders', (tester) async {
      final container = await _pump(tester, mosix: mosix, desktop: desktop);
      container
          .read(equalizerProvider.notifier)
          .update(
            const EqualizerSettings(
              parametric: true,
              filters: [EqualizerFilter(frequency: 220, gain: -2)],
            ),
          );
      await tester.pumpAndSettle();
      await tester.tap(find.text('220 Hz'));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSlider), findsNothing);
      expect(find.byType(DesktopPushButton), findsNothing);
      expect(find.text('Remove filter'), findsOneWidget);
    });

    testWidgets('mosix $mosix on desktop $desktop keeps its layout', (
      tester,
    ) async {
      await _pump(tester, mosix: mosix, desktop: desktop);
      expect(find.byType(SettingsGroup), findsWidgets);
      expect(find.byType(AppSwitch), findsWidgets);
      expect(find.byType(DesktopCheckRow), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
