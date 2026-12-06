import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/services/batch_metadata_re_enrich.dart';
import 'package:mosix/services/cover_image_picker.dart';
import 'package:mosix/services/metadata_cover_resources.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/app_action_button.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/desktop/desktop_page_controls.dart';
import 'package:mosix/widgets/desktop/desktop_plain_row.dart';
import 'package:mosix/widgets/desktop/desktop_sheet_controls.dart';
import 'package:mosix/widgets/metadata_text_field.dart';
import 'package:mosix/widgets/re_enrich_field_dialog.dart';

const _coverPath = '/picked/cover.png';

Widget _app(Widget child, {required bool mosix}) => ProviderScope(
  child: MaterialApp(
    theme: mosix ? MosixTheme.build(Brightness.dark) : null,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final mosix in [false, true]) {
    final style = mosix ? 'Mosix' : 'Material';

    testWidgets('$style Set common values picks, shows and returns a cover', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final covers = MetadataCoverResources();
      var picks = 0;
      ReEnrichFieldSelection? result;
      await tester.pumpWidget(
        _app(
          mosix: mosix,
          Builder(
            builder: (context) => CupertinoButton(
              onPressed: () async {
                result = await showReEnrichFieldDialog(
                  context,
                  selectedCount: 3,
                  covers: covers,
                  pickCover: (owner) async {
                    expect(owner, same(covers));
                    picks++;
                    return (
                      preview: const MetadataCoverPreview(
                        path: _coverPath,
                        tempDir: '/picked',
                      ),
                      name: 'front.png',
                    );
                  },
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await _tap(tester, find.text('Open'));
      await _tap(tester, find.text('Set common values'));

      expect(find.text('Cover Art'), findsOneWidget);
      expect(find.text('Pick Cover'), findsOneWidget);
      final review = find.widgetWithText(AppActionButton, 'Review changes');
      expect(tester.widget<AppActionButton>(review).onPressed, isNull);

      await _tap(tester, find.text('Pick Cover'));
      expect(picks, 1);
      expect(find.text('front.png'), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as ResizeImage).imageProvider, isA<FileImage>());
      expect(
        ((image.image as ResizeImage).imageProvider as FileImage).file.path,
        _coverPath,
      );
      expect(tester.widget<AppActionButton>(review).onPressed, isNotNull);

      // Clearing takes the cover back out, and nothing is left to apply.
      await _tap(
        tester,
        mosix
            ? find.byIcon(CupertinoIcons.xmark_circle_fill)
            : find.byWidgetPredicate(
                (widget) =>
                    widget is AppIconButton &&
                    widget.tooltip == 'Clear selected cover',
              ),
      );
      expect(find.text('front.png'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(tester.widget<AppActionButton>(review).onPressed, isNull);

      await _tap(tester, find.text('Pick Cover'));
      await _tap(tester, find.text('Review changes'));
      expect(result?.mode, ReEnrichBatchMode.manualValues);
      expect(result?.manualCoverPath, _coverPath);
      expect(result?.manualValues, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$style a failed cover pick shows its reason in the sheet', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var fail = true;
      await tester.pumpWidget(
        _app(
          mosix: mosix,
          Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showReEnrichFieldDialog(
                context,
                selectedCount: 2,
                covers: MetadataCoverResources(),
                pickCover: (_) async {
                  if (fail) throw Exception('unreadable image');
                  return (
                    preview: const MetadataCoverPreview(
                      path: _coverPath,
                      tempDir: '/picked',
                    ),
                    name: 'front.png',
                  );
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await _tap(tester, find.text('Open'));
      await _tap(tester, find.text('Set common values'));
      await _tap(tester, find.text('Pick Cover'));

      expect(find.byType(SnackBar), findsNothing);
      final notice = find.textContaining('Error:');
      expect(notice, findsOneWidget);
      expect(
        find.ancestor(of: notice, matching: find.byType(AppBottomSheet)),
        findsOneWidget,
      );

      fail = false;
      // The Material row shows the reason in place of its "Pick Cover" line.
      await _tap(tester, find.text(mosix ? 'Pick Cover' : 'Cover Art'));
      expect(notice, findsNothing);
      expect(find.text('front.png'), findsOneWidget);
    });
  }

  testWidgets('a cover is not offered without an owner for the file', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        mosix: false,
        Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => showReEnrichFieldDialog(context, selectedCount: 2),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await _tap(tester, find.text('Open'));
    await _tap(tester, find.text('Set common values'));
    expect(find.text('Pick Cover'), findsNothing);
    expect(find.text('Genre'), findsWidgets);
  });

  testWidgets('a cover chosen before switching modes is not returned', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    ReEnrichFieldSelection? result;
    Future<PickedCoverImage?> picker(MetadataCoverResources _) async => (
      preview: const MetadataCoverPreview(path: _coverPath, tempDir: '/x'),
      name: 'front.png',
    );
    await tester.pumpWidget(
      _app(
        mosix: false,
        Builder(
          builder: (context) => CupertinoButton(
            onPressed: () async {
              result = await showReEnrichFieldDialog(
                context,
                selectedCount: 2,
                covers: MetadataCoverResources(),
                pickCover: picker,
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await _tap(tester, find.text('Open'));
    await _tap(tester, find.text('Set common values'));
    await _tap(tester, find.text('Pick Cover'));
    await _tap(tester, find.text('ISRC only'));
    await _tap(tester, find.text('Review changes'));
    expect(result?.mode, ReEnrichBatchMode.isrcOnly);
    expect(result?.manualCoverPath, isNull);
  });

  group('on a Mosix computer', () {
    setUp(() => debugDesktopPlatformOverride = true);
    tearDown(() => debugDesktopPlatformOverride = null);

    ReEnrichFieldSelection? picked;

    Future<void> open(
      WidgetTester tester, {
      MetadataCoverResources? covers,
    }) async {
      picked = null;
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          mosix: true,
          Builder(
            builder: (context) => CupertinoButton(
              onPressed: () async {
                picked = await showReEnrichFieldDialog(
                  context,
                  selectedCount: 3,
                  covers: covers,
                  pickCover: (_) async => (
                    preview: const MetadataCoverPreview(
                      path: _coverPath,
                      tempDir: '/picked',
                    ),
                    name: 'front.png',
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await _tap(tester, find.text('Open'));
    }

    DesktopPushButton review(WidgetTester tester) =>
        tester.widget<DesktopPushButton>(
          find.widgetWithText(DesktopPushButton, 'Review changes'),
        );

    testWidgets('modes are checked rows and fields are checkboxes', (
      tester,
    ) async {
      await open(tester);
      expect(
        find.byKey(const ValueKey('re-enrich-fields-desktop')),
        findsOneWidget,
      );
      expect(find.byType(AppActionButton), findsNothing);
      expect(find.byType(DesktopPlainRow), findsNWidgets(4));
      expect(review(tester).accent, isTrue);
      final title = tester.widget<Text>(find.text('Fill missing tags'));
      expect(title.style?.fontSize, 13);

      await _tap(tester, find.text('Update selected tags'));
      // Select all and one box per group of tags.
      expect(find.byType(DesktopCheckRow), findsNWidgets(7));
      await _tap(tester, find.text('Select All'));
      expect(review(tester).onPressed, isNull);
      await _tap(tester, find.text('Lyrics'));
      expect(review(tester).onPressed, isNotNull);
      await _tap(tester, find.text('Review changes'));
      expect(picked?.mode, ReEnrichBatchMode.selectedFields);
      expect(picked?.fields, [ReEnrichFields.lyrics]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('common values follow the form and return what was typed', (
      tester,
    ) async {
      await open(tester, covers: MetadataCoverResources());
      await _tap(tester, find.text('Set common values'));
      expect(review(tester).onPressed, isNull);
      expect(find.byType(MetadataTextField), findsWidgets);

      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(MetadataTextField, 'Genre'),
          matching: find.byType(TextField),
        ),
        'Jazz',
      );
      await tester.pump();
      expect(review(tester).onPressed, isNotNull);

      await _tap(tester, find.widgetWithText(DesktopPushButton, 'Pick Cover'));
      expect(find.text('front.png'), findsOneWidget);
      await _tap(tester, find.byIcon(CupertinoIcons.xmark_circle_fill));
      expect(find.text('front.png'), findsNothing);
      await _tap(tester, find.widgetWithText(DesktopPushButton, 'Pick Cover'));
      await _tap(tester, find.text('Review changes'));
      expect(picked?.mode, ReEnrichBatchMode.manualValues);
      expect(picked?.manualValues, {'genre': 'Jazz'});
      expect(picked?.manualCoverPath, _coverPath);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Cancel returns nothing', (tester) async {
      await open(tester);
      await _tap(tester, find.widgetWithText(DesktopPushButton, 'Cancel'));
      expect(
        find.byKey(const ValueKey('re-enrich-fields-desktop')),
        findsNothing,
      );
      expect(picked, isNull);
    });
  });
}
