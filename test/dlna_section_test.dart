import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/screens/settings/dlna_section.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/settings_group.dart';

void main() {
  for (final mosix in [false, true]) {
    final style = mosix ? 'Mosix' : 'Material';
    testWidgets(
      '$style explains access before sharing and handles missing Wi-Fi',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const channel = MethodChannel('com.zuancrisp.mosix/dlna');
        final messenger = tester.binding.defaultBinaryMessenger;
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'start') throw PlatformException(code: 'wifi');
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        const locale = Locale('id');
        final text = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: mosix
                  ? MosixTheme.build(Brightness.light)
                  : AppTheme.light(),
              locale: locale,
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: SingleChildScrollView(child: DlnaSection()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final row = find.byType(SettingsSwitchItem);
        expect(tester.widget<SettingsSwitchItem>(row).value, isFalse);
        expect(find.text(text.dlnaPrivacy), findsOneWidget);
        expect(calls, isEmpty);
        await tester.tap(find.text(text.dlnaTitle));
        await tester.pumpAndSettle();
        expect(calls, ['start', 'stop']);
        expect(find.text(text.dlnaWifi), findsOneWidget);
        expect(tester.widget<SettingsSwitchItem>(row).value, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
