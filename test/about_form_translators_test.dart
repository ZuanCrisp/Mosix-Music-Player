import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/screens/settings/about_page.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/settings_form.dart';

void main() {
  setUp(() => debugDesktopPlatformOverride = true);
  tearDown(() => debugDesktopPlatformOverride = null);

  testWidgets('the form lists translators as names in two columns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MosixSettingsForm(
              child: Navigator(
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => const AboutPage()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Plain 13 pt names, no chips: the first two share a line, side by
    // side.
    final first = find.text('Pedro Marcondes');
    final second = find.text('Credits 125');
    expect(tester.widget<Text>(first).style?.fontSize, 13);
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(
      tester.getTopLeft(second).dx,
      greaterThan(tester.getTopRight(first).dx),
    );
    final scheme = Theme.of(tester.element(first)).colorScheme;
    expect(
      find.ancestor(
        of: first,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.color == scheme.secondaryContainer,
        ),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
