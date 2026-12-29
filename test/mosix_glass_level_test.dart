import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show
        AdaptiveGlass,
        GlassAccessibilityData,
        GlassBackdropGroup,
        GlassBodyMode,
        LiquidGlassSettings;
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/theme_settings.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/theme_provider.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/app_switch.dart';
import 'package:mosix/widgets/extension_repo_card.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/mosix_glass_preparation.dart';
import 'package:mosix/widgets/mosix_liquid_backdrop.dart';
import 'package:mosix/widgets/mosix_selection_pill.dart';

class _Settings extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings();

  @override
  void setForceBackdropBlur(bool enabled) {
    state = state.copyWith(forceBackdropBlur: enabled);
  }
}

MosixGlassLevel _levelFor({
  required bool lowEnd,
  required bool blur,
  required bool liquidCapable,
}) {
  final container = ProviderContainer(
    overrides: [
      lowEndDeviceProvider.overrideWithValue(lowEnd),
      // Device default or the user's "always use blur effects" override.
      backdropBlurEnabledProvider.overrideWithValue(blur),
      deviceSupportsLiquidGlassProvider.overrideWithValue(liquidCapable),
    ],
  );
  addTearDown(container.dispose);
  return container.read(mosixGlassLevelProvider);
}

void main() {
  const content = SizedBox(width: 80, height: 40);
  for (final (name, widget) in [
    ('glass preparation', const MosixGlassPreparation(child: content)),
    ('warmup panel', const MosixGlassPanel.overlay(child: content)),
  ]) {
    testWidgets('$name respects motion settings without a View', (
      tester,
    ) async {
      MosixGlass.debugShaderFilterSupport = true;
      addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
          ],
          child: MaterialApp(
            theme: MosixTheme.build(Brightness.dark),
            home: LookupBoundary(child: widget),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final context = tester.element(find.byWidget(content));
      expect(View.maybeOf(context), isNull);
      if (widget is MosixGlassPanel) {
        expect(find.byType(AdaptiveGlass), findsOneWidget);
      }
      for (final (disableAnimations, reduceMotion) in [
        (false, false),
        (true, false),
        (false, true),
        (false, false),
      ]) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(
              disableAnimations: disableAnimations,
              reduceMotion: reduceMotion,
            );
        await tester.pump();
        expect(
          GlassAccessibilityData.of(context).reduceMotion,
          disableAnimations || reduceMotion,
        );
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  for (final brightness in Brightness.values) {
    for (final reduceMotion in [false, true]) {
      testWidgets(
        'glass override preserves accessibility ($brightness, motion: $reduceMotion)',
        (tester) async {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(
                highContrast: true,
                disableAnimations: reduceMotion,
              );
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                settingsProvider.overrideWith(_Settings.new),
                // A capable GPU must not implicitly override contrast.
                deviceSupportsBackdropBlurProvider.overrideWithValue(true),
              ],
              child: MaterialApp(
                theme: MosixTheme.build(brightness, glassClarity: 1),
                home: Scaffold(
                  body: Column(
                    children: [
                      const MosixGlass.navigation(
                        blurEnabled: true,
                        child: SizedBox(width: 200, height: 50),
                      ),
                      MosixSegmentedControl(
                        labels: const ['One', 'Two'],
                        selectedIndex: 0,
                        onChanged: (_) {},
                      ),
                      MosixTabBar(
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.home),
                            label: 'Home',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.music_note),
                            label: 'Library',
                          ),
                        ],
                        selectedIndex: 0,
                        onSelected: (_) {},
                        blurEnabled: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          final context = tester.element(find.byType(MosixTabBar));
          final container = ProviderScope.containerOf(context);
          // Turn the override on and off while the system request stays on.
          for (final forceBlur in [false, true, false]) {
            container
                .read(settingsProvider.notifier)
                .setForceBackdropBlur(forceBlur);
            await tester.pumpAndSettle();
            expect(
              find.byType(BackdropFilter),
              findsNWidgets(forceBlur ? 3 : 0),
            );
            final pills = tester.widgetList<MosixSelectionPill>(
              find.byType(MosixSelectionPill),
            );
            expect(
              pills.every((pill) => pill.contrastBlocked == !forceBlur),
              isTrue,
            );
            expect(pills.last.liquidInteraction, forceBlur && !reduceMotion);
            expect(MediaQuery.highContrastOf(context), isTrue);
            expect(MediaQuery.disableAnimationsOf(context), reduceMotion);
            expect(
              MosixTabBar.usesLiquidGlass(
                context,
                blurEnabled: true,
                liquidGlass: true,
                contrastBlocked: container.read(
                  mosixGlassContrastBlockedProvider(true),
                ),
              ),
              forceBlur && !reduceMotion,
            );
          }
          // A live system-contrast change restores normal glass automatically.
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: reduceMotion);
          await tester.pumpAndSettle();
          expect(find.byType(BackdropFilter), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  test('runtime tiers map to Mosix glass levels', () {
    // Low tier: arm32-only or low-RAM Android.
    expect(
      _levelFor(lowEnd: true, blur: false, liquidCapable: false),
      MosixGlassLevel.flat,
    );
    // Standard Android: frosted blur without shader passes.
    expect(
      _levelFor(lowEnd: false, blur: false, liquidCapable: false),
      MosixGlassLevel.frosted,
    );
    // iOS runs the standard tier but keeps the full material.
    expect(
      _levelFor(lowEnd: false, blur: false, liquidCapable: true),
      MosixGlassLevel.liquid,
    );
    // High-tier Android.
    expect(
      _levelFor(lowEnd: false, blur: true, liquidCapable: true),
      MosixGlassLevel.liquid,
    );
    // "Always use blur effects" restores the full material on any tier.
    for (final lowEnd in [true, false]) {
      expect(
        _levelFor(lowEnd: lowEnd, blur: true, liquidCapable: false),
        MosixGlassLevel.liquid,
      );
    }
  });

  test('a phone prepares the lens only for glass that is not flat', () {
    bool prepares(MosixGlassLevel level, {bool full = false}) {
      final container = ProviderContainer(
        overrides: [
          mosixGlassLevelProvider.overrideWithValue(level),
          initialThemeSettingsProvider.overrideWithValue(
            ThemeSettings(mosixFullLiquidGlass: full),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container.read(mosixDrawsLensProvider);
    }

    expect(prepares(MosixGlassLevel.liquid), isTrue);
    // Its bar is a lens.
    expect(prepares(MosixGlassLevel.frosted), usesMosixPhoneGlassSettings);
    expect(prepares(MosixGlassLevel.flat), isFalse);
    expect(prepares(MosixGlassLevel.flat, full: true), isTrue);
  });

  testWidgets('frosted level keeps blur but drops every shader surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceSupportsLiquidGlassProvider.overrideWithValue(false),
          backdropBlurEnabledProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Column(
              children: [
                const MosixGlass.navigation(
                  blurEnabled: true,
                  child: SizedBox(width: 200, height: 50),
                ),
                MosixSegmentedControl(
                  labels: const ['One', 'Two'],
                  selectedIndex: 0,
                  onChanged: (_) {},
                ),
                AppSwitch(value: true, onChanged: (_) {}),
                Consumer(
                  builder: (context, ref, _) => MosixTabBar(
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.home),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.music_note),
                        label: 'Library',
                      ),
                    ],
                    selectedIndex: 0,
                    onSelected: (_) {},
                    blurEnabled: ref.watch(mosixBlurEnabledProvider),
                    liquidGlass: ref.watch(mosixLiquidGlassProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(MosixSelectionPill), findsNWidgets(2));
    expect(find.byType(ImageFiltered), findsNothing);
    // The frosted material still samples the page behind it.
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.text('Library'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clear glass reduces blur and mid-range glass caps its radius', (
    tester,
  ) async {
    Future<ui.ImageFilter?> filterFor(double clarity, bool liquid) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            mosixGlassLevelProvider.overrideWithValue(
              liquid ? MosixGlassLevel.liquid : MosixGlassLevel.frosted,
            ),
          ],
          child: MaterialApp(
            theme: MosixTheme.build(Brightness.light, glassClarity: clarity),
            home: const MosixGlass.navigation(
              blurEnabled: true,
              child: SizedBox(width: 200, height: 50),
            ),
          ),
        ),
      );
      final filters = tester.widgetList<BackdropFilter>(
        find.byType(BackdropFilter),
      );
      return filters.isEmpty ? null : filters.single.filter;
    }

    expect(await filterFor(0, false), isNull);
    expect(await filterFor(0.1, false), isNull);
    expect(await filterFor(0.25, false), isNull);
    expect(await filterFor(0.5, false), isNull);
    expect(await filterFor(0.1, true), isNull);
    expect(await filterFor(0.2, true), isNull);
    expect(
      await filterFor(0.25, true),
      ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
    );
    expect(
      await filterFor(kDefaultMosixGlassClarity, true),
      ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
    );
    expect(
      await filterFor(1, false),
      ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
    );
    expect(await filterFor(1, true), ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2));
  });

  for (final clarity in [0.0, 0.5]) {
    testWidgets('liquid tab and segment pills follow clarity ($clarity)', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: MosixTheme.build(Brightness.dark, glassClarity: clarity),
            home: Scaffold(
              body: Builder(
                builder: (builderContext) {
                  context = builderContext;
                  return Column(
                    children: [
                      MosixSegmentedControl(
                        labels: const ['One', 'Two'],
                        selectedIndex: 0,
                        onChanged: (_) {},
                      ),
                      MosixTabBar(
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.home),
                            label: 'Home',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.music_note),
                            label: 'Library',
                          ),
                        ],
                        selectedIndex: 0,
                        onSelected: (_) {},
                        blurEnabled: true,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final liquid = clarity > 0;
      // Overlays aligned with the bar share this decision.
      expect(
        MosixTabBar.usesLiquidGlass(
          context,
          blurEnabled: true,
          liquidGlass: true,
          contrastBlocked: false,
        ),
        liquid,
      );
      // Every tier draws just one copy of each label and a painted pill.
      expect(find.byType(MosixSelectionPill), findsNWidgets(2));
      expect(find.byType(BackdropFilter), findsNWidgets(liquid ? 2 : 0));
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('plain-page panels keep the glass tint without a backdrop pass', (
    tester,
  ) async {
    Color? tintOf(Finder panel) {
      final decorated = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: panel, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((decoration) => decoration.color != null);
      return decorated.color;
    }

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Column(
              children: [
                const MosixGlass.navigation(
                  key: ValueKey('sampled'),
                  blurEnabled: true,
                  child: SizedBox(width: 200, height: 40),
                ),
                const MosixGlass.navigation(
                  key: ValueKey('plain-page'),
                  blurEnabled: true,
                  samplesBackdrop: false,
                  child: SizedBox(width: 200, height: 40),
                ),
                const ExtensionRepoCard(
                  child: SizedBox(width: 200, height: 40),
                ),
                const MosixGlassPanel.overlay(
                  samplesBackdrop: false,
                  child: SizedBox(width: 200, height: 40),
                ),
                MosixSegmentedControl(
                  labels: const ['One', 'Two'],
                  selectedIndex: 0,
                  onChanged: (_) {},
                  samplesBackdrop: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final sampled = find.byKey(const ValueKey('sampled'));
    final plain = find.byKey(const ValueKey('plain-page'));
    expect(
      find.descendant(of: sampled, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: plain, matching: find.byType(BackdropFilter)),
      findsNothing,
    );
    for (final type in [
      ExtensionRepoCard,
      MosixGlassPanel,
      MosixSegmentedControl,
    ]) {
      expect(
        find.descendant(
          of: find.byType(type),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
    }
    // Same translucent material, so the page looks identical behind it.
    expect(tintOf(plain), tintOf(sampled));
    expect(tintOf(plain)!.a, lessThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('full-quality glass has one blur; switches have none', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Column(
              children: [
                const MosixGlass.navigation(
                  blurEnabled: true,
                  child: SizedBox(width: 200, height: 50),
                ),
                AppSwitch(value: true, onChanged: (_) {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppSwitch),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  group('switch thumb lens', () {
    final lens = find.descendant(
      of: find.byType(AppSwitch),
      matching: find.byType(AdaptiveGlass),
    );

    Future<List<bool>> pumpSwitch(
      WidgetTester tester, {
      MosixGlassLevel level = MosixGlassLevel.liquid,
      double clarity = kDefaultMosixGlassClarity,
      bool highContrast = false,
      bool reduceMotion = false,
      bool enabled = true,
      double scale = 1,
    }) async {
      var value = false;
      final changes = <bool>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_Settings.new),
            mosixGlassLevelProvider.overrideWithValue(level),
          ],
          child: MaterialApp(
            theme: MosixTheme.build(Brightness.light, glassClarity: clarity),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                highContrast: highContrast,
                disableAnimations: reduceMotion,
              ),
              child: AdaptiveUiScaler(userScale: scale, child: child!),
            ),
            home: Scaffold(
              // A settings page: the switch sits in a scrolling list.
              body: ListView(
                children: [
                  const SizedBox(height: 200),
                  Center(
                    child: StatefulBuilder(
                      builder: (context, setState) => AppSwitch(
                        value: value,
                        onChanged: enabled
                            ? (next) {
                                changes.add(next);
                                setState(() => value = next);
                              }
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2000),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return changes;
    }

    testWidgets('appears only while a finger holds the thumb', (tester) async {
      MosixGlass.debugShaderFilterSupport = true;
      addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
      final changes = await pumpSwitch(tester);
      expect(lens, findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(AppSwitch)),
      );
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      final settings = tester.widget<AdaptiveGlass>(lens).settings;
      expect(settings.visibility, 1);
      expect(settings.refractiveIndex, closeTo(1.38, 0.0001));
      expect(settings.pinchStrength, closeTo(1, 0.0001));
      expect(settings.blur, 0);
      expect(settings.frost, 0);
      // The 37 x 24 thumb has become the 58 x 38.33 lens of iOS 27, in
      // window pixels under the window's own interface scale.
      final scale = AdaptiveUiScale.of(tester.element(find.byType(AppSwitch)));
      expect(tester.getSize(lens).width, closeTo(58 * scale, 0.01));
      expect(tester.getSize(lens).height, closeTo(115 / 3 * scale, 0.01));
      expect(changes, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(lens, findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('follows a drag and toggles once on release', (tester) async {
      MosixGlass.debugShaderFilterSupport = true;
      addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
      final changes = await pumpSwitch(tester);
      final center = tester.getCenter(find.byType(AppSwitch));
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 100));
      expect(lens, findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      final start = tester.getCenter(lens).dx;
      for (var step = 0; step < 10; step++) {
        await gesture.moveBy(const Offset(5, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // The whole 22 dp travel, under the finger.
      final scale = AdaptiveUiScale.of(tester.element(find.byType(AppSwitch)));
      expect(tester.getCenter(lens).dx, closeTo(start + 22 * scale, 0.01));
      await tester.pumpAndSettle();
      final glass = tester.widget<AdaptiveGlass>(lens);
      await gesture.moveBy(const Offset(-3, 0));
      await tester.pump();
      expect(tester.widget<AdaptiveGlass>(lens), same(glass));
      expect(changes, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(lens, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('drops when a scroll takes the finger', (tester) async {
      MosixGlass.debugShaderFilterSupport = true;
      addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
      final changes = await pumpSwitch(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(AppSwitch)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      // The list wins the pointer while the finger stays down.
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(lens, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(tester.takeException(), isNull);
    });

    for (final (name, setup) in <(String, Map<String, Object>)>[
      ('no shader filters', {'shaders': false}),
      ('frosted level', {'level': MosixGlassLevel.frosted}),
      ('flat level', {'level': MosixGlassLevel.flat}),
      ('clarity at the lens threshold', {'clarity': 0.2}),
      ('high contrast', {'highContrast': true}),
      ('reduced motion', {'reduceMotion': true}),
      ('disabled', {'enabled': false}),
    ]) {
      testWidgets('stays a plain thumb when held: $name', (tester) async {
        MosixGlass.debugShaderFilterSupport = setup['shaders'] as bool? ?? true;
        addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
        await pumpSwitch(
          tester,
          level: setup['level'] as MosixGlassLevel? ?? MosixGlassLevel.liquid,
          clarity: setup['clarity'] as double? ?? kDefaultMosixGlassClarity,
          highContrast: setup['highContrast'] as bool? ?? false,
          reduceMotion: setup['reduceMotion'] as bool? ?? false,
          enabled: setup['enabled'] as bool? ?? true,
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(AppSwitch)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(lens, findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        final thumb = find.descendant(
          of: find.byType(AppSwitch),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).color == Colors.white,
          ),
        );
        expect(tester.getSize(thumb), const Size(37, 24));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('measures the window under an interface scale', (tester) async {
      MosixGlass.debugShaderFilterSupport = true;
      addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final scale in [0.8, 1.0, 1.3]) {
        await pumpSwitch(tester, scale: scale);
        final control = tester.getRect(find.byType(AppSwitch));
        expect(control.width, closeTo(71 * scale, 0.001), reason: '$scale');
        final gesture = await tester.startGesture(control.center);
        await tester.pumpAndSettle();
        final window = MediaQuery.of(tester.element(lens));
        expect(window.size.width, closeTo(400, 0.001), reason: '$scale');
        expect(window.devicePixelRatio, closeTo(2, 0.001), reason: '$scale');
        final box = tester.renderObject<RenderBox>(lens);
        expect(
          box.getTransformTo(null).getMaxScaleOnAxis(),
          closeTo(1, 0.000001),
          reason: '$scale',
        );
        // Centered on the resting thumb: 11 app pixels before the middle.
        final shown = tester.getRect(lens);
        expect(shown.width, closeTo(58 * scale, 0.01), reason: '$scale');
        expect(shown.height, closeTo(115 / 3 * scale, 0.01), reason: '$scale');
        expect(
          shown.center.dx,
          closeTo(control.center.dx - 11 * scale, 0.01),
          reason: '$scale',
        );
        expect(shown.center.dy, closeTo(control.center.dy, 0.01));
        await gesture.up();
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'the default clarity is the iOS 27 material (${brightness.name})',
      (tester) async {
        MosixGlass.debugShaderFilterSupport = true;
        addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
        Future<LiquidGlassSettings> lensAt(
          double clarity, {
          Color? tintColor,
        }) async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                mosixGlassLevelProvider.overrideWithValue(
                  MosixGlassLevel.liquid,
                ),
              ],
              child: MaterialApp(
                theme: MosixTheme.build(brightness, glassClarity: clarity),
                home: Scaffold(
                  body: Center(
                    child: MosixGlass.navigation(
                      blurEnabled: true,
                      tintColor: tintColor,
                      child: const SizedBox(width: 80, height: 40),
                    ),
                  ),
                ),
              ),
            ),
          );
          // A changed theme is animated in.
          await tester.pumpAndSettle();
          return tester
              .widget<AdaptiveGlass>(find.byType(AdaptiveGlass))
              .settings;
        }

        // Mosix's labels on dark glass stay white, so its dark glass pulls
        // a bright backdrop down further. Nothing else leaves the preset.
        final material = brightness == Brightness.dark
            ? LiquidGlassSettings.ios27Dark.copyWith(bodyShade: 0.55)
            : LiquidGlassSettings.ios27Light;
        expect(MosixLiquidBackdrop.material(brightness), material);
        // Only the shadow differs: the app draws the material's own.
        expect(
          await lensAt(kDefaultMosixGlassClarity),
          material.copyWith(shadow: const []),
        );

        final tinted = await lensAt(0.4);
        expect(tinted.glassColor.a, greaterThan(material.glassColor.a));
        expect(tinted.blur, greaterThan(material.blur));
        expect(tinted.frost, material.frost);
        expect(tinted.bodyMode, GlassBodyMode.clear);

        // Above the default the frost thins on the way to clear glass.
        final thinned = await lensAt(0.9);
        expect(thinned.frost, inExclusiveRange(0, material.frost));
        expect(thinned.bodyMode, material.bodyMode);

        // The clearest setting has no frost: a plain blur stands in for it
        // and the material's color thins. The body that pulls a bright
        // backdrop down under white labels stays.
        final clear = await lensAt(1);
        expect(clear.frost, 0);
        expect(clear.blur, greaterThan(material.blur));
        expect(clear.glassColor.a, lessThan(material.glassColor.a));
        expect(clear.glassColor.a, greaterThan(0));
        expect(clear.bodyMode, material.bodyMode);
        expect(clear.bodyShade, material.bodyShade);

        // A neutral tint is only density, which the material sets itself. A
        // colored one is a meaning, such as a state, and stays.
        final neutral = await lensAt(
          kDefaultMosixGlassClarity,
          tintColor: Colors.black,
        );
        expect(neutral.glassColor, material.glassColor);
        final colored = await lensAt(
          kDefaultMosixGlassClarity,
          tintColor: const Color(0xffff3b30),
        );
        expect(colored.bodyMode, GlassBodyMode.clear);
        expect(colored.glassColor.r, greaterThan(colored.glassColor.b + 0.2));
        expect(colored.glassColor.a, greaterThan(0.4));
        expect(colored.frost, material.frost);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('lenses share a backdrop read only inside one group', (
    tester,
  ) async {
    MosixGlass.debugShaderFilterSupport = true;
    addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
    Widget glass(String key, {Widget? child}) => MosixGlass.navigation(
      key: ValueKey(key),
      blurEnabled: true,
      child: child ?? const SizedBox(width: 80, height: 40),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Column(
              children: [
                // Overlapping standalone glass must not share a backdrop.
                Stack(children: [glass('back'), glass('front')]),
                glass('outer', child: glass('inner')),
                MosixGlassPanel.overlay(child: const SizedBox(height: 40)),
                MosixSegmentedControl(
                  labels: const ['One', 'Two'],
                  selectedIndex: 0,
                  onChanged: (_) {},
                ),
                GlassBackdropGroup(
                  child: Row(children: [glass('chip-a'), glass('chip-b')]),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final lenses = find.byType(AdaptiveGlass).evaluate().toList();
    // The nested glass paints on its parent's surface without a lens.
    expect(lenses, hasLength(7));
    BackdropKey? keyOf(String glass) => GlassBackdropGroup.keyOf(
      tester.element(
        find.descendant(
          of: find.byKey(ValueKey(glass)),
          matching: find.byType(AdaptiveGlass),
        ),
      ),
    );
    expect(keyOf('chip-a'), isNotNull);
    expect(keyOf('chip-a'), same(keyOf('chip-b')));
    // Glass outside a group reads alone, so overlapping glass sees glass.
    expect(keyOf('back'), isNull);
    expect(keyOf('front'), isNull);
    expect(
      lenses.where((lens) => GlassBackdropGroup.keyOf(lens) != null),
      hasLength(2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a lens under an interface scale measures the window', (
    tester,
  ) async {
    MosixGlass.debugShaderFilterSupport = true;
    addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MediaQueryData? content;

    Future<void> pumpAt(double scale) => tester.pumpWidget(
      ProviderScope(
        overrides: [
          mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          builder: (context, child) =>
              AdaptiveUiScaler(userScale: scale, child: child!),
          home: Scaffold(
            body: MosixGlass.navigation(
              blurEnabled: true,
              child: Builder(
                builder: (context) {
                  content = MediaQuery.of(context);
                  return const SizedBox(width: 80, height: 40);
                },
              ),
            ),
          ),
        ),
      ),
    );

    for (final scale in [0.8, 1.0, 1.3]) {
      await pumpAt(scale);
      // The lens turns its place in the window into pixels with these two.
      final glass = find.byType(AdaptiveGlass);
      final lens = MediaQuery.of(tester.element(glass));
      expect(lens.size.width, closeTo(400, 0.001), reason: '$scale');
      expect(lens.size.height, closeTo(800, 0.001), reason: '$scale');
      expect(lens.devicePixelRatio, closeTo(2, 0.001), reason: '$scale');
      // It is laid out in window pixels, and nothing scales it on the way
      // to the screen: its shaders assume as much.
      final box = tester.renderObject<RenderBox>(glass);
      expect(box.size.width, closeTo(80 * scale, 0.001), reason: '$scale');
      expect(
        box.getTransformTo(null).getMaxScaleOnAxis(),
        closeTo(1, 0.000001),
        reason: '$scale',
      );
      // What sits on the glass still lays out in the scaled viewport, and
      // covers the glass.
      expect(content!.size.width, closeTo(400 / scale, 0.001));
      expect(content!.devicePixelRatio, closeTo(2 * scale, 0.001));
      final onGlass = find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.width == 80,
      );
      expect(tester.getSize(onGlass), const Size(80, 40));
      final shown = tester.getRect(onGlass);
      final surface = tester.getRect(glass);
      expect(shown.left, closeTo(surface.left, 0.001), reason: '$scale');
      expect(shown.width, closeTo(surface.width, 0.001), reason: '$scale');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a lens under an interface scale keeps its build on a '
      'keyboard inset change', (tester) async {
    MosixGlass.debugShaderFilterSupport = true;
    addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    MediaQueryData? content;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          builder: (context, child) =>
              AdaptiveUiScaler(userScale: 0.9, child: child!),
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: MosixGlass.navigation(
              blurEnabled: true,
              child: Builder(
                builder: (context) {
                  content = MediaQuery.of(context);
                  return const SizedBox(width: 80, height: 40);
                },
              ),
            ),
          ),
        ),
      ),
    );
    final lens = tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
    expect(content!.viewInsets.bottom, 0);

    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pump();

    // A lens rebuild repaints its glass.
    expect(
      tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass)),
      same(lens),
    );
    expect(content!.viewInsets.bottom, closeTo(300 / 0.9, 0.001));
    final window = MediaQuery.of(tester.element(find.byType(AdaptiveGlass)));
    expect(window.size.width, closeTo(400, 0.001));
    expect(window.devicePixelRatio, closeTo(2, 0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sheet blurs its backdrop and mounts no lens', (tester) async {
    MosixGlass.debugShaderFilterSupport = true;
    addTearDown(() => MosixGlass.debugShaderFilterSupport = null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAppModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const SizedBox(height: 300),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final sheet = find.byType(MosixGlassPanel);
    expect(sheet, findsOneWidget);
    // The lens costs by the pixel, and a sheet can cover the screen.
    expect(
      find.descendant(of: sheet, matching: find.byType(AdaptiveGlass)),
      findsNothing,
    );
    expect(
      find.descendant(of: sheet, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );
  });
}
