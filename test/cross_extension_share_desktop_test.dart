import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/cross_extension_share_sheet.dart';
import 'package:mosix/widgets/desktop/desktop_page_controls.dart';

void main() {
  const channel = MethodChannel('com.zuancrisp.mosix/backend');

  Future<void> pump(WidgetTester tester, {required bool desktop}) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => jsonEncode([
            {
              'extension_id': 'example.one',
              'display_name': 'Example One',
              'found': true,
              'url': 'https://one.example.com/1',
            },
          ]),
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    addTearDown(() => debugDesktopPlatformOverride = null);
    // The mocked method channel answers only off the desktop, so the
    // lookup starts first and the desktop look follows.
    debugDesktopPlatformOverride = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.dark),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: CrossExtensionShareSheet(
              name: 'Song',
              artists: 'Artist',
              type: 'track',
              sourceExtensionId: '',
            ),
          ),
        ),
      ),
    );
    debugDesktopPlatformOverride = desktop;
    await tester.pumpAndSettle();
  }

  testWidgets('a Mosix computer lists services as small ruled rows', (
    tester,
  ) async {
    await pump(tester, desktop: true);

    expect(find.text('Example One'), findsOneWidget);
    expect(find.byType(AppSheetOptions), findsOneWidget);
    expect(find.byType(DesktopGlyphButton), findsOneWidget);
    expect(find.byType(AppIconButton), findsNothing);
  });

  testWidgets('a phone keeps the large rows', (tester) async {
    await pump(tester, desktop: false);

    expect(find.text('Example One'), findsOneWidget);
    expect(find.byType(DesktopGlyphButton), findsNothing);
    expect(find.byType(AppIconButton), findsOneWidget);
  });
}
