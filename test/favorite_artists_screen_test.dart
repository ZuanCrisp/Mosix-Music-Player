import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/extension_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/screens/favorite_artists_screen.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';

class _Extensions extends ExtensionNotifier {
  @override
  ExtensionState build() => ExtensionState(
    extensions: [
      Extension.fromJson({
        'id': 'example-provider',
        'name': 'example-provider',
        'display_name': 'Example Provider',
        'enabled': true,
      }),
    ],
  );
}

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(
    isLoaded: true,
    favoriteArtists: [
      CollectionArtistEntry(
        key: 'example-provider:installed',
        artistId: 'installed',
        providerId: 'example-provider',
        name: 'Installed Artist',
        addedAt: DateTime(2026),
      ),
      CollectionArtistEntry(
        key: 'removed-provider:missing',
        artistId: 'missing',
        providerId: 'removed-provider',
        name: 'Missing Artist',
        addedAt: DateTime(2026),
      ),
    ],
  );
}

void main() {
  for (final mosix in [false, true]) {
    testWidgets('favorite artists name their extension '
        '(Mosix=$mosix)', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            extensionProvider.overrideWith(_Extensions.new),
            libraryCollectionsProvider.overrideWith(_Collections.new),
          ],
          child: MaterialApp(
            theme: mosix
                ? MosixTheme.build(Brightness.light)
                : AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FavoriteArtistsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Example Provider'), findsOneWidget);
      expect(find.text('example-provider'), findsNothing);
      // An extension no longer installed keeps its id.
      expect(find.text('removed-provider'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
