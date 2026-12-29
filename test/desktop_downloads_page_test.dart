import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/download_item.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/extension_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/queue_tab.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_alert_dialog.dart' show AppAlertDialog;
import 'package:mosix/widgets/desktop/desktop_download_row.dart';
import 'package:mosix/widgets/error_card.dart' show StateBadge;
import 'package:mosix/widgets/track_card.dart';

import 'support/fixed_settings.dart';

class _History extends DownloadHistoryNotifier {
  @override
  DownloadHistoryState build() => DownloadHistoryState();
}

class _Extensions extends ExtensionNotifier {
  @override
  ExtensionState build() => const ExtensionState();
}

class _Queue extends DownloadQueueNotifier {
  _Queue(this.statuses);

  final List<DownloadStatus> statuses;

  @override
  DownloadQueueState build() => const DownloadQueueState().copyWith(
    items: [
      for (final (index, status) in statuses.indexed)
        DownloadItem(
          id: 'download-$index',
          track: Track(
            id: 'example:song-$index',
            name: 'Song $index',
            artistName: 'Artist',
            albumName: 'Album',
            duration: 180,
          ),
          service: 'example-provider',
          status: status,
          error: status == DownloadStatus.failed ? 'Track not found' : null,
          createdAt: DateTime.utc(2026),
        ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  List<DownloadStatus> statuses, {
  required bool mosix,
  required bool desktop,
}) async {
  debugDesktopPlatformOverride = desktop;
  addTearDown(() => debugDesktopPlatformOverride = null);
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(FixedSettingsNotifier.new),
        downloadHistoryProvider.overrideWith(_History.new),
        downloadQueueProvider.overrideWith(() => _Queue(statuses)),
        extensionProvider.overrideWith(_Extensions.new),
      ],
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.dark(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: QueueTab(librarySection: 'downloads')),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  const busy = [
    DownloadStatus.queued,
    DownloadStatus.queued,
    DownloadStatus.failed,
  ];

  testWidgets('Mosix on a computer lists downloads as compact rows', (
    tester,
  ) async {
    await _pump(tester, busy, mosix: true, desktop: true);
    expect(find.byType(TrackCard), findsNothing);
    expect(find.byType(DesktopDownloadRow), findsNWidgets(3));
    // A one-line status keeps the 48 pt row of the app's desktop lists.
    expect(
      tester.getSize(find.byType(DesktopDownloadRow).first).height,
      DesktopDownloadLayout.rowHeight,
    );
    final cover = find.descendant(
      of: find.byType(DesktopDownloadRow).first,
      matching: find.byType(ClipPath),
    );
    expect(tester.getSize(cover.first), const Size.square(34));
    final title = tester.widget<Text>(find.text('Song 0'));
    expect(title.style?.fontSize, 13);
    // No tonal fills behind the row's buttons.
    final buttons = find.descendant(
      of: find.byType(DesktopDownloadRow).first,
      matching: find.byType(IconButton),
    );
    for (final button in tester.widgetList<IconButton>(buttons)) {
      expect(button.style?.backgroundColor?.resolve({}), isNull);
    }
    // The queue's tools sit in the toolbar, the status is a 15 pt heading.
    expect(find.byKey(const ValueKey('downloads-pause')), findsOneWidget);
    expect(find.byKey(const ValueKey('downloads-clear-all')), findsOneWidget);
    expect(find.byKey(const ValueKey('downloads-retry-all')), findsOneWidget);
    final heading = tester.widget<Text>(
      find.byKey(const ValueKey('downloads-desktop-heading')),
    );
    expect(heading.style?.fontSize, 15);
    expect(heading.style?.fontWeight, FontWeight.w600);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cancelled download says so on a Mosix computer', (
    tester,
  ) async {
    await _pump(
      tester,
      const [DownloadStatus.skipped],
      mosix: true,
      desktop: true,
    );
    final status = tester.widget<Text>(find.text('Download cancelled'));
    expect(status.style?.fontSize, 11);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mosix on a computer shows a gray line when nothing waits', (
    tester,
  ) async {
    await _pump(tester, const [], mosix: true, desktop: true);
    final l10n = AppLocalizations.of(tester.element(find.byType(QueueTab)));
    final empty = tester.widget<Text>(find.text(l10n.libraryNoActiveDownloads));
    expect(empty.style?.fontSize, 13);
    expect(find.byKey(const ValueKey('downloads-pause')), findsNothing);
  });

  for (final (mosix, desktop) in [(false, true), (true, false)]) {
    testWidgets('Mosix $mosix, desktop $desktop keeps the track cards', (
      tester,
    ) async {
      await _pump(tester, busy, mosix: mosix, desktop: desktop);
      expect(find.byType(DesktopDownloadRow), findsNothing);
      expect(find.byType(TrackCard), findsNWidgets(3));
      expect(find.byKey(const ValueKey('downloads-pause')), findsNothing);
      expect(
        find.byKey(const ValueKey('downloads-desktop-heading')),
        findsNothing,
      );
    });
  }

  for (final (label, mosix, desktop) in [
    ('a Material computer', false, true),
    ('a Mosix tablet', true, false),
  ]) {
    testWidgets('$label opens a failed download '
        '${mosix ? 'without' : 'with'} the prompt badge', (tester) async {
      await _pump(tester, busy, mosix: mosix, desktop: desktop);
      await tester.tap(find.text('Song 2'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppAlertDialog),
          matching: find.text('Track not found'),
        ),
        findsOneWidget,
      );
      if (mosix) {
        expect(find.byType(StateBadge), findsNothing);
      } else {
        expect(
          tester.widget<StateBadge>(find.byType(StateBadge)).failure,
          true,
        );
      }
    });
  }
}
