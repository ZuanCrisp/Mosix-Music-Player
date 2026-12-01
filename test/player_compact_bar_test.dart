import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/utils/playback_seek_preview.dart';
import 'package:mosix/widgets/playback_seek_slider.dart';
import 'package:mosix/widgets/player_compact_bar.dart';

import 'support/tooltip_finder.dart';

class _Player extends MusicPlayerController {
  final calls = <String>[];

  @override
  Future<void> togglePlayPause(bool isPlaying) async =>
      calls.add(isPlaying ? 'pause' : 'play');

  @override
  Future<void> next() async => calls.add('next');

  @override
  Future<void> previous() async => calls.add('previous');
}

Future<void> _pumpBar(
  WidgetTester tester, {
  required _Player player,
  required VoidCallback onOpenQueue,
  AppSettings settings = const AppSettings(),
}) async {
  final seekPreview = PlaybackSeekPreview();
  addTearDown(seekPreview.dispose);
  final theme = AppTheme.light();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        initialSettingsProvider.overrideWithValue(settings),
        playbackPlayingProvider.overrideWith((ref) => true),
        playbackLoadingProvider.overrideWith((ref) => false),
        playbackPositionProvider.overrideWith(
          (ref) => const Duration(seconds: 30),
        ),
        musicPlayerControllerProvider.overrideWithValue(player),
      ],
      child: MaterialApp(
        theme: theme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // The playing timeline keeps moving; the player rests here.
        home: TickerMode(
          enabled: false,
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: PlayerCompactBar(
                mediaItem: const MediaItem(
                  id: 'song',
                  title: 'Song',
                  artist: 'Artist',
                  duration: Duration(minutes: 2),
                ),
                seekPreview: seekPreview,
                colorScheme: theme.colorScheme,
                onOpenQueue: onOpenQueue,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _tempoBadge = ValueKey('playback-tempo-badge');

void main() {
  testWidgets('the compact player keeps the transport, timeline and queue', (
    tester,
  ) async {
    final player = _Player();
    var queueOpened = 0;
    await _pumpBar(tester, player: player, onOpenQueue: () => queueOpened++);

    expect(find.text('Song'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('2:00'), findsOneWidget);
    expect(find.byType(PlaybackSeekSlider), findsOneWidget);
    // Normal speed and pitch show no label.
    expect(find.byKey(_tempoBadge), findsNothing);
    final l10n = AppLocalizations.of(tester.element(find.text('Song')));
    await tester.tap(findByTooltip(l10n.nowPlayingPreviousTrack));
    await tester.tap(findByTooltip(l10n.actionPause));
    await tester.tap(findByTooltip(l10n.nowPlayingNextTrack));
    expect(player.calls, ['previous', 'pause', 'next']);
    await tester.tap(findByTooltip(l10n.nowPlayingUpNext));
    expect(queueOpened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the compact player shows a changed speed and pitch', (
    tester,
  ) async {
    await _pumpBar(
      tester,
      player: _Player(),
      onOpenQueue: () {},
      settings: const AppSettings(playbackSpeed: 1.25, playbackPitch: -2),
    );

    expect(find.byKey(_tempoBadge), findsOneWidget);
    expect(find.text('1.25x · −2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
