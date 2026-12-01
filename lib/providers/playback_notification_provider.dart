import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/models/theme_settings.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/theme_provider.dart';
import 'package:mosix/services/playback_notification.dart';

/// Kept alive by the app shell so notification favorites share the exact
/// Library identity and refresh when the same track is starred inside the app.
final playbackNotificationProvider = Provider.autoDispose
    .family<
      void,
      ({
        String favorite,
        String unfavorite,
        String shuffleOn,
        String shuffleOff,
      })
    >((ref, labels) {
      final mosix = ref.watch(
        themeProvider.select((theme) => theme.style == AppThemeStyle.mosix),
      );
      final item = ref.watch(localMediaItemProvider).value;
      final track = item == null
          ? null
          : ref.watch(playerCollectionTrackProvider(item)).value;
      final loved =
          track != null &&
          ref.watch(
            libraryCollectionsProvider.select((state) => state.isLoved(track)),
          );
      // Publishing playback state inside a provider build would synchronously
      // modify the stream provider this binding is observing.
      var active = true;
      ref.onDispose(() => active = false);
      scheduleMicrotask(() {
        if (!active) return;
        final runtime = ref.read(musicPlayerRuntimeProvider);
        runtime.configureNotification(
          presentation: PlaybackNotification(
            mosix: mosix,
            mediaId: item?.id,
            source: item?.extras?['source']?.toString(),
            loved: loved,
            favoriteLabel: labels.favorite,
            unfavoriteLabel: labels.unfavorite,
            shuffleOnLabel: labels.shuffleOn,
            shuffleOffLabel: labels.shuffleOff,
          ),
          toggleFavorite: (selected) async {
            final collections = ref.read(libraryCollectionsProvider.notifier);
            final selectedTrack = await ref.read(
              playerCollectionTrackProvider(selected).future,
            );
            return collections.toggleLoved(selectedTrack);
          },
        );
      });
    });
