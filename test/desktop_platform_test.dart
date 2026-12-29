import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/app.dart';
import 'package:mosix/models/theme_settings.dart';
import 'package:mosix/providers/theme_provider.dart';
import 'package:mosix/theme/app_scroll_physics.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/desktop/computer_scrollbar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    debugDesktopPlatformOverride = null;
    debugDefaultTargetPlatformOverride = null;
  });

  void simulateDesktop(TargetPlatform platform) {
    debugDesktopPlatformOverride = true;
    debugDefaultTargetPlatformOverride = platform;
  }

  test('tests see a mobile app unless they opt in', () {
    expect(isDesktopPlatform, isFalse);
    debugDesktopPlatformOverride = true;
    expect(isDesktopPlatform, isTrue);
  });

  group('default theme style', () {
    setUp(() => debugDefaultThemeStyleOverride = null);
    tearDown(() => debugDefaultThemeStyleOverride = AppThemeStyle.material);

    test('uses Mosix on Android and Material on iOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(defaultAppThemeStyle(), AppThemeStyle.mosix);
      expect(themeStyleFromString(null), AppThemeStyle.mosix);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(defaultAppThemeStyle(), AppThemeStyle.material);
      expect(themeStyleFromString(null), AppThemeStyle.material);
    });

    test('is Mosix on macOS and Material on Windows and Linux', () {
      simulateDesktop(TargetPlatform.macOS);
      expect(themeStyleFromString(null), AppThemeStyle.mosix);
      simulateDesktop(TargetPlatform.windows);
      expect(themeStyleFromString(null), AppThemeStyle.material);
      simulateDesktop(TargetPlatform.linux);
      expect(themeStyleFromString(null), AppThemeStyle.material);
    });

    test('applies only when no style is stored', () async {
      simulateDesktop(TargetPlatform.macOS);
      SharedPreferences.setMockInitialValues({});
      var prefs = await SharedPreferences.getInstance();
      expect(loadBootstrapThemeSettings(prefs).style, AppThemeStyle.mosix);

      SharedPreferences.setMockInitialValues({kThemeStyleKey: 'material'});
      prefs = await SharedPreferences.getInstance();
      expect(loadBootstrapThemeSettings(prefs).style, AppThemeStyle.material);
    });
  });

  test('desktop windows keep native density at tablet sizes', () {
    const tabletSize = Size(1024, 1366);
    expect(adaptiveUiScaleForSize(tabletSize), 1.2);
    debugDesktopPlatformOverride = true;
    expect(adaptiveUiScaleForSize(tabletSize), 1);
  });

  group('scroll behavior', () {
    Future<ScrollPhysics> physicsFor(WidgetTester tester) async {
      late ScrollPhysics physics;
      final behavior = appScrollBehavior(disableOverscrollEffects: false);
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            physics = behavior.getScrollPhysics(context);
            return const SizedBox.shrink();
          },
        ),
      );
      return physics;
    }

    testWidgets('bounces on mobile', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await physicsFor(tester), isA<BouncingScrollPhysics>());
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('the Material style glides the Android way on Android only', (
      tester,
    ) async {
      Future<ScrollPhysics> material(WidgetTester tester) async {
        late ScrollPhysics physics;
        final behavior = appScrollBehavior(
          disableOverscrollEffects: false,
          materialStyle: true,
        );
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              physics = behavior.getScrollPhysics(context);
              return const SizedBox.shrink();
            },
          ),
        );
        return physics;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await material(tester), isA<AndroidGlideScrollPhysics>());
      // The Mosix style keeps the plain bounce there.
      expect(await physicsFor(tester), isNot(isA<AndroidGlideScrollPhysics>()));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final onIPhone = await material(tester);
      expect(onIPhone, isA<BouncingScrollPhysics>());
      expect(onIPhone, isNot(isA<AndroidGlideScrollPhysics>()));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('bounces on macOS', (tester) async {
      simulateDesktop(TargetPlatform.macOS);
      expect(await physicsFor(tester), isA<BouncingScrollPhysics>());
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('clamps with scrollbars on Windows and Linux', (tester) async {
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
        simulateDesktop(platform);
        expect(await physicsFor(tester), isA<ClampingScrollPhysics>());
        final behavior = appScrollBehavior(disableOverscrollEffects: false);
        expect(behavior, isA<MaterialScrollBehavior>());
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ScrollConfiguration(
              behavior: behavior,
              child: ListView(children: const [SizedBox(height: 2000)]),
            ),
          ),
        );
        // The Material style's own thumb, which grows under the pointer.
        expect(find.byType(ComputerScrollbar), findsOneWidget);
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('desktop rows that scroll sideways show no scrollbar', (
      tester,
    ) async {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
        simulateDesktop(platform);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ScrollConfiguration(
              behavior: appScrollBehavior(disableOverscrollEffects: false),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: const [SizedBox(width: 4000)],
              ),
            ),
          ),
        );
        expect(find.byType(Scrollbar), findsNothing);
      }
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
