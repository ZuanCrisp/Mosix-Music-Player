import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoButton;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/album_detail_header.dart';
import 'package:mosix/widgets/mosix_glass_press.dart';
import 'package:mosix/widgets/motion/glyph_swap.dart';

Widget _app(Widget child, {bool reduced = false}) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: Scaffold(body: Center(child: child)),
  ),
);

Widget _love(bool loved) => HeaderCircleButton(
  icon: loved ? Icons.favorite : Icons.favorite_border,
  selected: loved,
  tonal: true,
  tooltip: 'Love',
  onPressed: () {},
);

void main() {
  testWidgets('the Material Love button is an expressive toggle', (
    tester,
  ) async {
    final loved = ValueNotifier(false);
    addTearDown(loved.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: loved,
          builder: (context, value, _) => _love(value),
        ),
      ),
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).isSelected,
      isFalse,
    );

    loved.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).isSelected,
      isTrue,
    );
    // At every Material size the old heart fades as the new one grows in.
    expect(
      find.descendant(
        of: find.byType(GlyphSwap),
        matching: find.byKey(const ValueKey(Icons.favorite_border)),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey(Icons.favorite_border)), findsNothing);
    expect(find.byKey(const ValueKey(Icons.favorite)), findsOneWidget);
  });

  testWidgets('each glyph keeps its own colour through the crossfade', (
    tester,
  ) async {
    const loveRed = Color(0xFFB3261E);
    final loved = ValueNotifier(false);
    addTearDown(loved.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: loved,
          // As the collection Love button colours its active state.
          builder: (context, value, _) => HeaderCircleButton(
            icon: value ? Icons.favorite : Icons.favorite_border,
            selected: value,
            iconColor: value ? loveRed : null,
            tonal: true,
            tooltip: 'Love',
            onPressed: () {},
          ),
        ),
      ),
    );
    Color? glyphColor(IconData icon) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byKey(ValueKey(icon)),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style
        ?.color;
    final resting = glyphColor(Icons.favorite_border);
    expect(resting, isNot(loveRed));

    loved.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(glyphColor(Icons.favorite_border), resting);
    expect(glyphColor(Icons.favorite), loveRed);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('reduced motion keeps a static toggle', (tester) async {
    await tester.pumpWidget(_app(_love(true), reduced: true));
    expect(
      IconButtonTheme.variantOf(tester.element(find.byType(IconButton))),
      StyleVariant.material3,
    );
    expect(tester.widget<IconButton>(find.byType(IconButton)).isSelected, true);
  });

  testWidgets('plain actions stay plain', (tester) async {
    await tester.pumpWidget(
      _app(
        HeaderCircleButton(
          icon: Icons.playlist_add,
          tonal: true,
          tooltip: 'Add',
          onPressed: () {},
        ),
      ),
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).isSelected,
      isNull,
    );
    expect(find.byType(AnimatedSwitcher), findsNothing);
  });

  testWidgets('a Mosix desktop glass circle lights in one frame, no swell', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: HeaderCircleButton(
                icon: Icons.arrow_back,
                tooltip: 'Back',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<MosixGlassPress>(find.byType(MosixGlassPress)).enabled,
      isFalse,
    );
    final style = tester.widget<IconButton>(find.byType(IconButton)).style!;
    final scheme = Theme.of(
      tester.element(find.byType(IconButton)),
    ).colorScheme;
    expect(style.animationDuration, Duration.zero);
    expect(
      style.overlayColor?.resolve({WidgetState.hovered}),
      Colors.transparent,
    );
    expect(style.backgroundColor?.resolve({}), Colors.transparent);
    // A step of light under the pointer, kept while pressed.
    final lit = scheme.onSurface.withValues(alpha: 0.105);
    expect(style.backgroundColor?.resolve({WidgetState.hovered}), lit);
    expect(style.backgroundColor?.resolve({WidgetState.pressed}), lit);
  });

  testWidgets('a Mosix desktop capsule lights only its button, at once', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: MosixActionCapsule(
                children: [
                  HeaderCircleButton(
                    icon: Icons.more_horiz,
                    tooltip: 'More',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<MosixGlassPress>(find.byType(MosixGlassPress)).enabled,
      isFalse,
    );
    final style = tester.widget<IconButton>(find.byType(IconButton)).style!;
    final scheme = Theme.of(
      tester.element(find.byType(IconButton)),
    ).colorScheme;
    expect(style.animationDuration, Duration.zero);
    expect(
      style.overlayColor?.resolve({WidgetState.hovered}),
      Colors.transparent,
    );
    expect(
      style.backgroundColor?.resolve({WidgetState.hovered}),
      scheme.onSurface.withValues(alpha: 0.105),
    );
  });

  testWidgets('a Mosix desktop tonal circle stays still under the pointer', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: HeaderCircleButton(
                icon: Icons.shuffle,
                tonal: true,
                tooltip: 'Shuffle',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<MosixGlassPress>(find.byType(MosixGlassPress)).enabled,
      isFalse,
    );
    final scheme = Theme.of(
      tester.element(find.byType(CupertinoButton)),
    ).colorScheme;
    CupertinoButton circle() =>
        tester.widget<CupertinoButton>(find.byType(CupertinoButton));
    expect(circle().color, scheme.onSurface.withValues(alpha: 0.075));

    // A press lights the fill instead of dimming the button, until the
    // press leaves the circle.
    expect(circle().pressedOpacity, 1);
    final center = tester.getCenter(find.byType(CupertinoButton));
    final press = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(circle().color, scheme.onSurface.withValues(alpha: 0.16));
    // Past the button's reach, which is 70 pt on the test's platform and
    // none on a computer.
    await press.moveBy(const Offset(0, 120));
    await tester.pump();
    expect(circle().color, scheme.onSurface.withValues(alpha: 0.075));
    await press.up();
    await tester.pumpAndSettle();
  });
}
