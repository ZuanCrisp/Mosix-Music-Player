import 'package:audio_service/audio_service.dart';
import 'package:mosix/services/media_kind.dart';

/// Presentation only; every transport action still uses the audio handler.
class PlaybackNotification {
  static const favoriteAction = 'mosix.favorite';
  static const shuffleAction = 'mosix.shuffle';

  final bool mosix;
  final String? mediaId;
  final String? source;
  final bool loved;
  final String favoriteLabel;
  final String unfavoriteLabel;
  final String shuffleOnLabel;
  final String shuffleOffLabel;

  const PlaybackNotification({
    this.mosix = false,
    this.mediaId,
    this.source,
    this.loved = false,
    this.favoriteLabel = 'Favorite',
    this.unfavoriteLabel = 'Remove from favorites',
    this.shuffleOnLabel = 'Shuffle on',
    this.shuffleOffLabel = 'Shuffle off',
  });

  String get favoriteActionLabel => loved ? unfavoriteLabel : favoriteLabel;

  /// Whether [item] is the song this presentation knows to be loved.
  bool isLoved(MediaItem? item) =>
      loved && item?.id == mediaId && item?.extras?['source'] == source;

  PlaybackNotification withFavorite(MediaItem item, bool loved) =>
      PlaybackNotification(
        mosix: mosix,
        mediaId: item.id,
        source: item.extras?['source']?.toString(),
        loved: loved,
        favoriteLabel: favoriteLabel,
        unfavoriteLabel: unfavoriteLabel,
        shuffleOnLabel: shuffleOnLabel,
        shuffleOffLabel: shuffleOffLabel,
      );

  /// The controls the compact notification shows, as indices into
  /// [controls] for the same [item].
  List<int> compactIndices(MediaItem? item) =>
      mediaKindOf(item).isSong ? const [1, 2, 3] : const [0, 1, 2];

  /// A song's controls: favorite, previous, play or pause, next, shuffle.
  /// An episode or audiobook file skips by seconds around play or pause,
  /// then next; a station has previous, play or pause and next.
  List<MediaControl> controls({
    required bool playing,
    required MediaItem? item,
    bool shuffle = false,
  }) {
    final starred = isLoved(item);
    final playPause = playing ? MediaControl.pause : MediaControl.play;
    final kind = mediaKindOf(item);
    if (!kind.isSong) {
      return [
        if (kind.isSpoken) MediaControl.rewind else _previous,
        _playPause(playing),
        if (kind.isSpoken) MediaControl.fastForward,
        _next,
      ];
    }
    return [
      MediaControl.custom(
        name: favoriteAction,
        androidIcon: starred
            ? 'drawable/ic_notification_star_filled'
            : 'drawable/ic_notification_star',
        label: starred ? unfavoriteLabel : favoriteLabel,
      ),
      mosix
          ? MediaControl.skipToPrevious.copyWith(
              androidIcon: 'drawable/ic_widget_previous',
            )
          : MediaControl.skipToPrevious,
      mosix
          ? playPause.copyWith(
              androidIcon: playing
                  ? 'drawable/ic_widget_pause'
                  : 'drawable/ic_widget_play',
            )
          : playPause,
      mosix
          ? MediaControl.skipToNext.copyWith(
              androidIcon: 'drawable/ic_widget_next',
            )
          : MediaControl.skipToNext,
      MediaControl.custom(
        name: shuffleAction,
        androidIcon: shuffle
            ? 'drawable/ic_notification_shuffle_on'
            : 'drawable/ic_notification_shuffle',
        label: shuffle ? shuffleOnLabel : shuffleOffLabel,
      ),
    ];
  }

  MediaControl get _previous => mosix
      ? MediaControl.skipToPrevious.copyWith(
          androidIcon: 'drawable/ic_widget_previous',
        )
      : MediaControl.skipToPrevious;

  MediaControl get _next => mosix
      ? MediaControl.skipToNext.copyWith(androidIcon: 'drawable/ic_widget_next')
      : MediaControl.skipToNext;

  MediaControl _playPause(bool playing) {
    final control = playing ? MediaControl.pause : MediaControl.play;
    if (!mosix) return control;
    return control.copyWith(
      androidIcon: playing
          ? 'drawable/ic_widget_pause'
          : 'drawable/ic_widget_play',
    );
  }
}
