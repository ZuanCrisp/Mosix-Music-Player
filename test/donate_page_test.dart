import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/screens/settings/donate_page.dart';
import 'package:mosix/services/app_remote_config_service.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_content_card.dart';
import 'package:mosix/widgets/settings_form.dart';
import 'package:mosix/widgets/settings_group.dart';

/// Keeps the built-in methods: no cache, no network.
class _OfflineConfig extends AppRemoteConfigService {
  @override
  Future<RemoteConfigSnapshot?> readCachedConfig() async => null;

  @override
  Future<RemoteConfigSnapshot?> fetchConfigSnapshot({String? locale}) async =>
      null;
}

<<<<<<< HEAD
/// The built-in methods plus a wallet, as a remote config can list one.
final _withWallet = DonateConfig(
  enabled: true,
  title: 'Support',
  methods: [
    ...DonateConfig.fallback().methods,
    const DonateMethod(
      id: 'test-wallet',
      title: 'Test Wallet',
      subtitle: 'WALLET-ADDRESS-1',
      walletAddress: 'WALLET-ADDRESS-1',
      icon: 'crypto',
    ),
  ],
  supporters: const [],
  notices: DonateConfig.fallback().notices,
);

class _WalletConfig extends AppRemoteConfigService {
  @override
  Future<RemoteConfigSnapshot?> readCachedConfig() async => null;

  @override
  Future<RemoteConfigSnapshot?> fetchConfigSnapshot({String? locale}) async =>
      RemoteConfigSnapshot(
        config: AppRemoteConfig(donate: _withWallet),
        rawJson: '{}',
        changed: true,
=======
/// Its goal is read while the page is already up.
class _GoalConfig extends _OfflineConfig {
  @override
  Future<RemoteConfigSnapshot?> readCachedConfig() async =>
      RemoteConfigSnapshot(
        config: AppRemoteConfig.fromJson(const {
          'donate': {
            'monthly_goal': {
              'enabled': true,
              'active': true,
              'title': 'Server costs',
              'progress_ratio': .4,
            },
          },
        }),
        rawJson: 'goal',
        changed: false,
>>>>>>> theirs
      );
}

void main() {
  const browser = MethodChannel('plugins.flutter.io/url_launcher');
  final l10n = lookupAppLocalizations(const Locale('en'));

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(browser, null),
  );

  testWidgets('a link that cannot open says so', (tester) async {
    final opened = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(browser, (call) async {
          if (call.method == 'canLaunch') return false;
          opened.add(call.method);
          return false;
        });
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DonatePage(remoteConfigService: _OfflineConfig()),
      ),
    );
    await tester.pump();

    final method = DonateConfig.fallback().methods.firstWhere(
      (method) => !method.isWallet && (method.url ?? '').isNotEmpty,
    );
    final row = find.text(method.title);
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(opened, isNotEmpty);
    expect(find.text(l10n.announcementUnableToOpenLink), findsOneWidget);
  });

  testWidgets('the goal grows in once and is there on the next visit', (
    tester,
  ) async {
    final service = _GoalConfig();
    Future<void> visit() => tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DonatePage(remoteConfigService: service),
      ),
    );
    final method = find.text(DonateConfig.fallback().methods.first.title);
    await visit();
    final start = tester.getTopLeft(method).dy;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final early = tester.getTopLeft(method).dy;
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(method).dy;
    expect(find.text('Server costs'), findsOneWidget);
    expect(early - start, lessThan((end - start) / 2));

    await visit();
    expect(find.text('Server costs'), findsOneWidget);
    expect(tester.getTopLeft(method).dy, end);
  });

  testWidgets('a copied address says so in the app language', (tester) async {
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DonatePage(remoteConfigService: _WalletConfig()),
      ),
    );
    await tester.pump();

    final method = _withWallet.methods.firstWhere((method) => method.isWallet);
    final row = find.text(method.title);
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(copied, [method.walletAddress]);
    expect(
      find.text(
        lookupAppLocalizations(
          const Locale('id'),
        ).donateAddressCopied(method.title),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Material phone lists the methods in one group', (
    tester,
  ) async {
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DonatePage(remoteConfigService: _OfflineConfig()),
        ),
      ),
    );
    await tester.pump();

    final methods = DonateConfig.fallback().methods;
    expect(find.byType(AppContentCard), findsNothing);
    final group = find.ancestor(
      of: find.text(methods.first.title),
      matching: find.byType(SettingsGroup),
    );
    for (final method in methods) {
      expect(
        find.descendant(of: group, matching: find.text(method.title)),
        findsOneWidget,
      );
    }

    final wallet = methods.firstWhere((method) => method.isWallet);
    await tester.tap(find.text(wallet.title));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(copied, [wallet.walletAddress]);
  });

  testWidgets('the desktop form lists the methods as link rows', (
    tester,
  ) async {
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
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
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) =>
                      DonatePage(remoteConfigService: _WalletConfig()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final methods = _withWallet.methods;
    expect(find.byType(SettingsFormLinkRow), findsNWidgets(methods.length));
    expect(find.byType(AppContentCard), findsNothing);

    final wallet = methods.firstWhere((method) => method.isWallet);
    await tester.tap(find.text(wallet.title));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(copied, [wallet.walletAddress]);
  });
}
