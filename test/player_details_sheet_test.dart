import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/desktop/desktop_info_section.dart';
import 'package:mosix/widgets/desktop/desktop_push_button.dart';
import 'package:mosix/widgets/mosix_metadata_row.dart';
import 'package:mosix/widgets/mosix_player_details_sheet.dart';
import 'package:mosix/widgets/player_details_sheet.dart';

import 'support/tooltip_finder.dart';

const _item = MediaItem(
  id: 'song',
  title: 'A song',
  artist: 'An artist',
  album: 'An album',
  extras: {'source': 'https://example.com/song.flac'},
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDesktopPlatformOverride = null);

  Future<void> open(
    WidgetTester tester, {
    required bool mosix,
    MediaItem item = _item,
  }) async {
    final metadata = PlayerMetadataController(
      readMetadata: (_) async => const {},
    );
    addTearDown(metadata.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showPlayerDetailsSheet(
                  context,
                  Theme.of(context).colorScheme,
                  metadata: metadata,
                  mediaItem: item,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('Material phones open the shared sheet with its handle', (
    tester,
  ) async {
    await open(tester, mosix: false);
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(sheet.showDragHandle, isNot(true));
    expect(find.byType(AppSheetHandle), findsOneWidget);
    expect(find.byType(AppBottomSheet), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('A song · An artist'), findsOneWidget);
    expect(find.text('An album'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Material desktop opens the details as a dialog', (tester) async {
    debugDesktopPlatformOverride = true;
    await open(tester, mosix: false);
    final dialog = find.byKey(const ValueKey('app-sheet-dialog'));
    expect(dialog, findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Details'), findsOneWidget);
    // The always-visible bar accepts the draggable sheet's controller.
    expect(
      find.descendant(of: dialog, matching: find.byType(Scrollbar)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(findByTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final desktop in [false, true]) {
    testWidgets(
      'Mosix keeps its glass details on ${desktop ? 'desktop' : 'phones'}',
      (tester) async {
        debugDesktopPlatformOverride = desktop;
        await open(tester, mosix: true);
        expect(find.byType(MosixPlayerDetailsSheet), findsOneWidget);
        expect(find.byType(AppBottomSheet), findsNothing);
        // A computer's panel has no handle: gray labels in a column before
        // the values and a Done capsule.
        expect(
          find.byType(AppSheetHandle),
          desktop ? findsNothing : findsOneWidget,
        );
        expect(
          find.byType(DesktopInfoRow),
          desktop ? findsWidgets : findsNothing,
        );
        expect(
          find.byType(MosixMetadataRow),
          desktop ? findsNothing : findsWidgets,
        );
        expect(
          find.widgetWithText(DesktopPushButton, 'Done'),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey('app-sheet-dialog')),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the Material sheet ends at its last row', (tester) async {
    await open(tester, mosix: false);
    final list = find.byType(ListView);
    final viewport = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    // Three rows fill their list, and the sheet is no taller than them.
    expect(viewport.position.maxScrollExtent, 0);
    expect(tester.getSize(list).height, lessThan(screen * 0.4));
    expect(
      tester.getBottomLeft(list).dy -
          tester.getBottomLeft(find.text('An album')).dy,
      lessThan(48),
    );
  });

  for (final device in ['phone', 'tablet', 'computer']) {
    testWidgets('a Material $device groups the facts under quiet labels', (
      tester,
    ) async {
      tester.view
        ..physicalSize = device == 'phone'
            ? const Size(1080, 2340)
            : const Size(2560, 1600)
        ..devicePixelRatio = device == 'phone' ? 2.75 : 2;
      addTearDown(tester.view.reset);
      debugDesktopPlatformOverride = device == 'computer';
      await open(
        tester,
        mosix: false,
        item: _item.copyWith(
          extras: {
            ..._item.extras!,
            'format': 'flac',
            'sample_rate': 96000,
            'bit_depth': 24,
          },
        ),
      );
      expect(find.text('Metadata'), findsOneWidget);
      expect(find.text('Audio'), findsOneWidget);
      // No release facts, so no empty Release group.
      expect(find.text('Release'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Metadata')).dy,
        lessThan(tester.getTopLeft(find.text('An album')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Audio')).dy,
        greaterThan(tester.getTopLeft(find.text('An album')).dy),
      );
      expect(find.text('An album'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final desktop in [false, true]) {
    testWidgets('the Mosix ${desktop ? 'dialog' : 'sheet'} ends at its '
        'last row', (tester) async {
      debugDesktopPlatformOverride = desktop;
      await open(tester, mosix: true);
      final list = find.byType(CustomScrollView);
      final rows = find.byType(desktop ? DesktopInfoRow : MosixMetadataRow);
      // Only the list's own padding follows the last row.
      expect(
        tester.getBottomLeft(list).dy - tester.getBottomLeft(rows.last).dy,
        moreOrLessEquals(desktop ? 12 : 24),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Mosix decodes the cover at its thumbnail size', (tester) async {
    await open(
      tester,
      mosix: true,
      item: _item.copyWith(artUri: Uri.file('/covers/song.jpg')),
    );
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(MosixPlayerDetailsSheet),
        matching: find.byType(Image),
      ),
    );
    final provider = image.image as ResizeImage;
    expect(provider.width, (70 * tester.view.devicePixelRatio).ceil());
    expect(provider.height, isNull);
  });
}
