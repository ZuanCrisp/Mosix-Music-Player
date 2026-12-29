import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/android_tv.dart';
import 'package:mosix/widgets/playlist_picker_sheet.dart';

class _Settings extends SettingsNotifier {
  @override
  AppSettings build() => const AppSettings();
}

class _FailingCollections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);

  @override
  Future<String> createPlaylist(String name) async =>
      throw StateError('disk full');
}

class _RecordingCollections extends LibraryCollectionsNotifier {
  static final created = <String>[];

  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);

  @override
  Future<String> createPlaylist(String name) async {
    created.add(name);
    throw StateError('stop here');
  }
}

const _track = Track(
  id: 'song',
  name: 'Song',
  artistName: 'Artist',
  albumName: 'Album',
  duration: 180,
);

Future<void> _open(
  WidgetTester tester, {
  required bool mosix,
  required Future<List<PlaylistPickerSummary>> Function() load,
  LibraryCollectionsNotifier Function()? collections,
  String? prefill,
}) async {
  // Of the Material devices only a television still shows this picker.
  debugAndroidTvOverride = !mosix;
  addTearDown(() => debugAndroidTvOverride = null);
  final theme = mosix ? MosixTheme.build(Brightness.dark) : AppTheme.light();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsProvider.overrideWith(_Settings.new),
        if (collections != null)
          libraryCollectionsProvider.overrideWith(collections),
        libraryPlaylistPickerSummariesProvider.overrideWith(
          (ref, request) => load(),
        ),
      ],
      child: MaterialApp(
        theme: theme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              onPressed: () => showAddTracksToPlaylistSheet(context, ref, [
                _track,
              ], playlistNamePrefill: prefill),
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final mosix in [false, true]) {
    testWidgets('a failed load is not shown as no playlists ($mosix)', (
      tester,
    ) async {
      await _open(
        tester,
        mosix: mosix,
        load: () async => throw StateError('unreadable'),
      );
      expect(find.text("Couldn't load your playlists"), findsOneWidget);
      expect(find.text('No playlists yet'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no playlists says so ($mosix)', (tester) async {
      await _open(tester, mosix: mosix, load: () async => const []);
      expect(find.text('No playlists yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed new playlist says so in the sheet ($mosix)', (
      tester,
    ) async {
      await _open(
        tester,
        mosix: mosix,
        load: () async => const [],
        collections: _FailingCollections.new,
      );
      await tester.tap(find.text('Create playlist').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Evening');
      await tester.tap(find.text('Create').last);
      await tester.pumpAndSettle();
      // The sheet stays open and names the failure above Done.
      expect(find.text('Done'), findsOneWidget);
      expect(
        find.textContaining('disk full', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new playlist starts with the given name, which can still '
        'be changed ($mosix)', (tester) async {
      _RecordingCollections.created.clear();
      await _open(
        tester,
        mosix: mosix,
        load: () async => const [],
        collections: _RecordingCollections.new,
        prefill: albumPlaylistName(album: 'Album', artist: 'Artist'),
      );
      await tester.tap(find.text('Create playlist').last);
      await tester.pumpAndSettle();
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, 'Artist - Album');

      await tester.enterText(
        find.byType(EditableText),
        'Artist - Album (live)',
      );
      await tester.tap(find.text('Create').last);
      await tester.pumpAndSettle();
      expect(_RecordingCollections.created, ['Artist - Album (live)']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without a name to start from the field is empty ($mosix)', (
      tester,
    ) async {
      await _open(tester, mosix: mosix, load: () async => const []);
      await tester.tap(find.text('Create playlist').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test('an album\'s playlist name is its artist, then the album', () {
    expect(
      albumPlaylistName(album: 'Album', artist: 'Artist'),
      'Artist - Album',
    );
    expect(
      albumPlaylistName(album: ' Album ', artist: ' Artist '),
      'Artist - Album',
    );
    // No artist: the album alone, with no dash left over.
    expect(albumPlaylistName(album: 'Album'), 'Album');
    expect(albumPlaylistName(album: 'Album', artist: '  '), 'Album');
    // No album name: nothing to start from.
    expect(albumPlaylistName(album: '', artist: 'Artist'), isNull);
    expect(albumPlaylistName(album: '  '), isNull);
  });
}
