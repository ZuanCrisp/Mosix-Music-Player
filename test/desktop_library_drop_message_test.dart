import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_snack_bar.dart';
import 'package:mosix/widgets/desktop/library_drop_target.dart';
import 'package:mosix/widgets/mosix_chrome.dart';

void main() {
  setUp(() => debugDesktopPlatformOverride = true);
  tearDown(() => debugDesktopPlatformOverride = null);

  for (final mosix in [false, true]) {
    testWidgets('a drop with no music says so in the style '
        '(Mosix: $mosix)', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => AppScaffoldMessenger(
              child: DesktopLibraryDropTarget(child: child!),
            ),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        ),
      );
      final target = tester.widget<DropTarget>(find.byType(DropTarget));
      await tester.runAsync(() async {
        target.onDragDone!(
          DropDoneDetails(
            files: [DropItemFile('/missing-folder/notes.txt')],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      final message = find.text(
        'Drop music files or folders to add them to your library',
      );
      expect(message, findsOneWidget);
      expect(
        find.ancestor(of: message, matching: find.byType(MosixGlassPanel)),
        mosix ? findsOneWidget : findsNothing,
      );
    });

    testWidgets('files over the window fade the drop page in and out '
        '(Mosix: $mosix)', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                DesktopLibraryDropTarget(child: child!),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        ),
      );
      final target = tester.widget<DropTarget>(find.byType(DropTarget));
      final details = DropEventDetails(
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      );
      final icon = find.descendant(
        of: find.byType(DesktopLibraryDropTarget),
        matching: find.byType(Icon),
      );
      double shown() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: icon, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      target.onDragEntered!(details);
      await tester.pump();
      expect(shown(), 0);
      await tester.pumpAndSettle();
      expect(shown(), 1);
      target.onDragExited!(details);
      await tester.pump();
      expect(shown(), 1);
      await tester.pumpAndSettle();
      expect(icon, findsNothing);
    });
  }
}
