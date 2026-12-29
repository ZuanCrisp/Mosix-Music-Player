import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/create_playlist_sheet.dart';

class _Settings extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings();
}

class _Collections extends LibraryCollectionsNotifier {
  final createdNames = <String>[];
  _Collections({this.failCreate = false});

  final bool failCreate;

  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);

  @override
  Future<String> createPlaylist(String name) async {
    if (failCreate) throw StateError('disk full');
    createdNames.add(name);
    return name;
  }
}

Widget _app(Widget home, _Collections collections, {required bool mosix}) =>
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(_Settings.new),
        libraryCollectionsProvider.overrideWith(() => collections),
      ],
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.light) : ThemeData(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() async {
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });

  for (final mosix in [false, true]) {
    testWidgets('create playlist offers three sources (Mosix: $mosix)', (
      tester,
    ) async {
      final collections = _Collections();
      await tester.pumpWidget(
        _app(
          Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => showCreatePlaylistSheet(context, ref),
                child: const Text('create'),
              ),
            ),
          ),
          collections,
          mosix: mosix,
        ),
      );
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      for (final source
          in mosix
              ? [
                  find.text('Empty playlist'),
                  find.text('From a folder'),
                  find.text('Import playlist file'),
                ]
              : [
                  for (final source in ['empty', 'folder', 'file'])
                    find.byKey(ValueKey('new-playlist-$source')),
                ]) {
        expect(source, findsOneWidget);
      }

      if (mosix) {
        await tester.tap(find.text('Empty playlist'));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(EditableText), 'Evening');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(collections.createdNames, ['Evening']);
    });

    testWidgets('a playlist that cannot be saved says so (Mosix: $mosix)', (
      tester,
    ) async {
      final collections = _Collections(failCreate: true);
      await tester.pumpWidget(
        _app(
          Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => showCreatePlaylistSheet(context, ref),
                child: const Text('create'),
              ),
            ),
          ),
          collections,
          mosix: mosix,
        ),
      );
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      if (mosix) {
        await tester.tap(find.text('Empty playlist'));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(EditableText), 'Evening');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't create the playlist. Try again."),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
