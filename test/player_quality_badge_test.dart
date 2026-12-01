import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/lyrics_parser.dart';
import 'package:mosix/utils/playback_seek_preview.dart';
import 'package:mosix/widgets/player_playback_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';

void main() {
  Future<void> pumpControls(
    WidgetTester tester, {
    required Map<String, dynamic> file,
    required String mode,
    required bool mosix,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final metadata = PlayerMetadataController(
      readMetadata: (_) async => file,
      parseLyrics: (raw) async => LyricsParser.parse(raw ?? ''),
    );
    addTearDown(metadata.dispose);
    await metadata.load(
      const MediaItem(
        id: 'song',
        title: 'Song',
        extras: {'source': '/music/song'},
      ),
    );
    final preview = PlaybackSeekPreview();
    addTearDown(preview.dispose);
    final theme = mosix ? MosixTheme.build(Brightness.dark) : AppTheme.dark();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            () => FixedSettingsNotifier(
              AppSettings(libraryQualityLabelMode: mode),
            ),
          ),
          playbackStateProvider.overrideWith((ref) => const Stream.empty()),
        ],
        child: MaterialApp(
          theme: theme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PlayerPlaybackControls(
              mediaId: 'song',
              duration: const Duration(minutes: 3),
              seekPreview: preview,
              colorScheme: theme.colorScheme,
              metadata: metadata,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const opus = {'format': 'opus', 'sample_rate': 48000, 'bitrate': 375};

  for (final mosix in [false, true]) {
    testWidgets('the format line keeps its figures (Mosix: $mosix)', (
      tester,
    ) async {
      await pumpControls(
        tester,
        file: opus,
        mode: AppSettings.libraryQualityLabelBitDepthOnly,
        mosix: mosix,
      );
      expect(find.text('OPUS  ·  48 kHz  ·  375 kbps'), findsOneWidget);
    });

    testWidgets('the Simple label mode shortens it (Mosix: $mosix)', (
      tester,
    ) async {
      for (final (file, label) in const [
        (opus, 'OPUS'),
        ({'format': 'flac', 'bit_depth': 16, 'sample_rate': 44100}, 'Lossless'),
        ({'format': 'flac', 'bit_depth': 24, 'sample_rate': 96000}, 'Hi-Res'),
        ({'format': 'm4a', 'audio_codec': 'eac3', 'bitrate': 768}, 'Dolby'),
      ]) {
        await pumpControls(
          tester,
          file: file,
          mode: AppSettings.libraryQualityLabelSimple,
          mosix: mosix,
        );
        expect(find.text(label), findsOneWidget, reason: '$file');
        expect(find.textContaining('kHz'), findsNothing);
        expect(find.textContaining('kbps'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
