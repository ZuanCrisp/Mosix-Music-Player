import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoButton;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/services/app_remote_config_service.dart';
import 'package:mosix/services/update_checker.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_announcement_dialog.dart';
import 'package:mosix/widgets/desktop/desktop_alert_panel.dart';
import 'package:mosix/widgets/desktop/desktop_push_button.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/update_dialog.dart';

import 'support/reduced_motion.dart';

const _update = UpdateInfo(
  version: '9.0.0',
  changelog: '## Added\n- Faster library scans\n',
  downloadUrl: 'https://example.com/release',
);

const _notice = RemoteAnnouncement(
  id: 'notice',
  enabled: true,
  title: 'Service notice',
  message: 'Some sources are paused tonight.',
  ctaEnabled: true,
  ctaLabel: 'Read more',
  ctaUrl: 'https://example.com/notice',
);

Future<void> _open(
  WidgetTester tester, {
  required bool mosix,
  required void Function(BuildContext context) show,
  Size size = const Size(1200, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (!mosix) reduceMotion(tester);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.dark) : ThemeData(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => show(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Finder _push(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(DesktopPushButton),
);

void main() {
  setUp(() => debugDesktopPlatformOverride = true);
  tearDown(() => debugDesktopPlatformOverride = null);

  testWidgets('a Mosix computer shows the update as an alert panel', (
    tester,
  ) async {
    var disabled = 0;
    await _open(
      tester,
      mosix: true,
      show: (context) => showUpdateDialog(
        context,
        updateInfo: _update,
        onDisableUpdates: () => disabled++,
      ),
    );
    expect(find.byType(DesktopAlertPanel), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Update Available')).style?.fontSize,
      13,
    );
    final install = _push('View Release');
    expect(tester.widget<DesktopPushButton>(install).accent, isTrue);
    expect(
      tester.getSize(
        find.descendant(of: install, matching: find.byType(CupertinoButton)),
      ),
      isA<Size>().having((size) => size.height, 'height', 28),
    );
    expect(_push('Later'), findsOneWidget);
    // The panel stays narrow, not a phone sheet across the window.
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(DesktopAlertPanel),
              matching: find.byType(MosixGlassPanel),
            ),
          )
          .width,
      desktopAlertPanelWidth,
    );
    await tester.tap(_push("Don't remind"));
    await tester.pumpAndSettle();
    expect(disabled, 1);
    expect(find.byType(UpdateDialog), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a Mosix computer closes a notice with a push button', (
    tester,
  ) async {
    var dismissals = 0;
    await _open(
      tester,
      mosix: true,
      show: (context) => showAppAnnouncementDialog(
        context,
        announcements: const [_notice],
        onDismiss: (_) => dismissals++,
      ),
    );
    expect(find.byType(DesktopAlertPanel), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
    expect(tester.widget<DesktopPushButton>(_push('Read more')).accent, true);
    await tester.tap(_push('Close'));
    await tester.pumpAndSettle();
    expect(dismissals, 1);
    expect(find.byType(AppAnnouncementDialog), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final (style, mosix, desktop) in [
    ('Mosix computer', true, true),
    ('Material computer', false, true),
    ('Mosix phone', true, false),
    ('Material phone', false, false),
  ]) {
    testWidgets('a link that cannot open says so in the notice ($style)', (
      tester,
    ) async {
      debugDesktopPlatformOverride = desktop;
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(launcher, (_) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
      await _open(
        tester,
        mosix: mosix,
        size: desktop ? const Size(1200, 800) : const Size(400, 800),
        show: (context) => showAppAnnouncementDialog(
          context,
          announcements: const [_notice],
          onDismiss: (_) {},
        ),
      );
      await tester.tap(find.text('Read more'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppAnnouncementDialog),
          matching: find.text('Unable to open link. Please try again.'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  for (final mosix in [false, true]) {
    testWidgets('other layouts keep their dialogs (Mosix: $mosix)', (
      tester,
    ) async {
      // Material on a computer, or Mosix on a phone.
      if (mosix) debugDesktopPlatformOverride = false;
      await _open(
        tester,
        mosix: mosix,
        show: (context) => showUpdateDialog(
          context,
          updateInfo: _update,
          onDisableUpdates: () {},
        ),
      );
      expect(find.byType(DesktopAlertPanel), findsNothing);
      expect(find.byType(DesktopPushButton), findsNothing);
      expect(find.text('Later'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }
}
