import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/song_lyrics_offset_provider.dart';
import 'package:mosix/theme/material_expressive.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/theme/mosix_icons.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/theme/player_artwork_theme.dart';
import 'package:mosix/services/cast_output.dart';
import 'package:mosix/services/link/desktop/link_desktop_host.dart';
import 'package:mosix/services/playback_deck.dart' show playbackOutputVolume;
import 'package:mosix/utils/lyrics_parser.dart';
import 'package:mosix/utils/lyrics_timeline.dart';
import 'package:mosix/utils/string_utils.dart';
import 'package:mosix/utils/text_direction.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/audio_quality_badges.dart';
import 'package:mosix/widgets/desktop/desktop_commands.dart';
import 'package:mosix/widgets/desktop/desktop_cast_button.dart';
import 'package:mosix/widgets/desktop/desktop_downloads_button.dart';
import 'package:mosix/widgets/desktop/desktop_inspector.dart';
import 'package:mosix/widgets/desktop/desktop_link_devices_button.dart';
import 'package:mosix/widgets/desktop/desktop_row_ink.dart';
import 'package:mosix/widgets/desktop/desktop_window.dart';
import 'package:mosix/widgets/desktop/desktop_volume_scroll.dart';
import 'package:mosix/widgets/connected_icon_buttons.dart';
import 'package:mosix/widgets/expressive_playback_transport.dart';
import 'package:mosix/widgets/link/link_devices_sheet.dart';
import 'package:mosix/widgets/mosix_playback_button.dart';
import 'package:mosix/widgets/mosix_player_background.dart';
import 'package:mosix/widgets/mosix_player_favorite_button.dart'
    show togglePlayerItemLoved, watchPlayerItemLoved;
import 'package:mosix/widgets/player_artwork.dart';
import 'package:mosix/widgets/player_kinds/player_kind_state.dart';
import 'package:mosix/widgets/player_kinds/player_kind_widgets.dart';
import 'package:mosix/widgets/player_lyrics.dart';
import 'package:mosix/widgets/player_playback_controls.dart';
import 'package:mosix/widgets/player_track_crossfade.dart';
import 'package:mosix/widgets/player_volume_control.dart';
import 'package:mosix/widgets/playback_seek_slider.dart';

part 'desktop_mini_player.dart';

/// An explicit dismiss hides the idle bar. Any active track shows it again.
final desktopPlayerDismissed = ValueNotifier<bool>(false);

/// The desktop player. It replaces the mobile mini player: no
/// swipe gestures, with transport, seek, volume, lyrics, Up Next and
/// downloads in reach. Paused local playback offers a dismiss button.
/// Clicking the artwork or title shows Now
/// Playing in the content pane; lyrics and Up Next toggle the trailing
/// inspector.
///
/// Material docks an 80dp bar along the bottom of the window, on the
/// `surfaceContainer` fill of the current artwork's scheme
/// ([PlayerArtworkTheme]). Mosix draws a glass capsule that the shell
/// floats over the bottom of the content pane: shuffle and transport, a
/// center display with the track and its progress, then lyrics, Up Next,
/// downloads and volume.
class DesktopPlayerBar extends ConsumerWidget {
  const DesktopPlayerBar({super.key});

  static const double materialHeight = 80;

  /// Height of the Mosix bar docked along the window's bottom edge.
  static const double dockedHeight = 80;

  /// Height of the Mosix capsule.
  static const double mosixHeight = 54;

  /// Space between the Mosix capsule and the bottom of the window.
  static const double floatingMargin = 19;

  /// Bottom padding the content pane gives its pages, so their last rows
  /// scroll clear of the floating capsule with a margin above it.
  static const double floatingInset = mosixHeight + floatingMargin + 12;

  /// Width of the Mosix capsule in a content pane [paneWidth] wide: a fixed
  /// 700, as the reference app's edge to edge, never closer than 12 to the
  /// pane's sides.
  static double floatingWidth(double paneWidth) =>
      math.min(700.0, math.max(0.0, paneWidth - 24));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(playerUiEnabledProvider)) return const SizedBox.shrink();
    final mediaItem = ref.watch(currentMediaItemProvider).value;
    return context.isMosix
        ? _OpaqueLabels(child: _MosixDockedBar(mediaItem: mediaItem))
        // The bar takes the track's artwork scheme; the downloads popover
        // it hosts keeps the app scheme. Only the fill fades: moving the
        // whole scheme rebuilt the bar on every frame of a song change.
        : PlayerArtworkTheme(
            artUri: mediaItem?.artUri?.toString(),
            fadesSurfaceOnly: true,
            background: _barFill,
            child: _MaterialPlayerBar(
              mediaItem: mediaItem,
              appTheme: Theme.of(context),
            ),
          );
  }
}

/// Fully white labels on the glass capsule, where the page's are 85%: the
/// reference app's capsule text and glyphs measure 255.
class _OpaqueLabels extends StatelessWidget {
  const _OpaqueLabels({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = theme.colorScheme.onSurface;
    if (label.a == 1) return child;
    final opaque = label.withValues(alpha: 1);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(onSurface: opaque),
        textTheme: theme.textTheme.apply(
          bodyColor: opaque,
          displayColor: opaque,
        ),
      ),
      child: child,
    );
  }
}

/// The fill of the bar and of the mini player, which fades on a song change
/// while the scheme swaps.
Color _barFill(ColorScheme scheme) => scheme.surfaceContainer;

/// Shows Now Playing in the content pane, or returns to the content when it
/// is already showing.
void _toggleNowPlaying() =>
    desktopNowPlayingOpen.value = !desktopNowPlayingOpen.value;

class _MaterialPlayerBar extends StatelessWidget {
  const _MaterialPlayerBar({required this.mediaItem, required this.appTheme});

  // Lyrics, queue, mini player, Link, downloads and dismiss each keep their
  // 48dp target. Reserve both sides equally so transport stays centered.
  static const double _sideControlsMinWidth = 6 * 48;

  final MediaItem? mediaItem;

  /// The theme outside the bar's artwork scope.
  final ThemeData appTheme;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final loaded = mediaItem != null;
    // Made outside the LayoutBuilder, so a resize frame only lays them out.
    final summary = _TrackSummary(mediaItem: mediaItem);
    final center = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _MaterialTransportRow(enabled: loaded),
        SizedBox(height: 24, child: _SeekRow(mediaItem: mediaItem)),
      ],
    );
    final trailing = _TrailingControls(enabled: loaded, appTheme: appTheme);
    return PlayerArtworkSurface(
      surface: colorScheme.surfaceContainer,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: DesktopPlayerBar.materialHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sideWidth = math.max(
                    _sideControlsMinWidth,
                    (constraints.maxWidth - 32) * 0.3,
                  );
                  return Row(
                    children: [
                      SizedBox(
                        width: sideWidth,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: summary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: center),
                      const SizedBox(width: 16),
                      SizedBox(width: sideWidth, child: trailing),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shuffle and repeat as M3E toggle buttons around the transport, which
/// fill and turn square while on. A narrow center keeps the transport alone.
class _MaterialTransportRow extends StatelessWidget {
  const _MaterialTransportRow({required this.enabled});

  static const double _transportWidth = 192;
  static const double _modeSize = 40;
  static const double _gap = 8;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // Made outside the LayoutBuilder, so a resize frame only lays them out.
    final transport = _Transport(enabled: enabled);
    final colorScheme = Theme.of(context).colorScheme;
    Widget mode(PlayerPlaybackMode mode) => PlayerPlaybackModeButton(
      key: ValueKey('desktop-player-${mode.name}'),
      mode: mode,
      colorScheme: colorScheme,
      secondary: true,
      size: _modeSize,
      iconSize: 20,
      enabled: enabled,
    );
    final shuffle = _KindStepButton(
      next: false,
      enabled: enabled,
      size: _modeSize,
      song: mode(PlayerPlaybackMode.shuffle),
    );
    final repeat = _KindStepButton(
      next: true,
      enabled: enabled,
      size: _modeSize,
      song: mode(PlayerPlaybackMode.repeat),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _transportWidth + 2 * (_modeSize + _gap)) {
          return transport;
        }
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              shuffle,
              const SizedBox(width: _gap),
              transport,
              const SizedBox(width: _gap),
              repeat,
            ],
          ),
        );
      },
    );
  }
}

/// The Mosix player bar, docked along the window's bottom edge: the song
/// and its favorite on the left, shuffle, transport and repeat over the seek
/// bar in the middle, and the panels, devices, downloads, volume, mini
/// player and Now Playing on the right.
class _MosixDockedBar extends StatelessWidget {
  const _MosixDockedBar({required this.mediaItem});

  /// Narrowest room for each side, so the middle stays centered.
  static const double _sideMinWidth = 240;

  /// Widest the seek bar grows in a wide window.
  static const double _seekMaxWidth = 640;

  final MediaItem? mediaItem;

  @override
  Widget build(BuildContext context) {
    final loaded = mediaItem != null;
    final colorScheme = Theme.of(context).colorScheme;
    final summary = _MosixDockedSummary(mediaItem: mediaItem);
    final center = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _KindStepButton(
                next: false,
                enabled: loaded,
                song: _MosixModeButton(
                  mode: _MosixMode.shuffle,
                  enabled: loaded,
                ),
              ),
              const SizedBox(width: 10),
              _Transport(enabled: loaded, docked: true),
              const SizedBox(width: 10),
              _KindStepButton(
                next: true,
                enabled: loaded,
                song: _MosixModeButton(
                  mode: _MosixMode.repeat,
                  enabled: loaded,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _seekMaxWidth),
          child: SizedBox(
            height: 20,
            child: _SeekRow(mediaItem: mediaItem, remaining: false),
          ),
        ),
      ],
    );
    final trailing = _TrailingControls(enabled: loaded);
    return Material(
      key: const ValueKey('desktop-player-docked'),
      color: colorScheme.surfaceContainerLowest,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: DesktopPlayerBar.dockedHeight,
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: const Size(34, 32),
                fixedSize: const Size(34, 32),
                padding: EdgeInsets.zero,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sideWidth = math.max(
                    _sideMinWidth,
                    (constraints.maxWidth - 32) * 0.3,
                  );
                  return Row(
                    children: [
                      SizedBox(
                        width: sideWidth,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: summary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: center),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: sideWidth,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: trailing,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The docked bar's song: artwork, title and artist, which open Now
/// Playing, then a favorite button.
class _MosixDockedSummary extends StatelessWidget {
  const _MosixDockedSummary({required this.mediaItem});

  final MediaItem? mediaItem;

  @override
  Widget build(BuildContext context) {
    final item = mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const artwork = 56.0;
    if (item == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Artwork(mediaItem: null, size: artwork, radius: 6),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              context.l10n.desktopPlayerIdle,
              style: textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('desktop-player-summary'),
              behavior: HitTestBehavior.opaque,
              onTap: _toggleNowPlaying,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Artwork(mediaItem: item, size: artwork, radius: 6),
                  const SizedBox(width: 12),
                  Flexible(child: _TitleAndArtist(mediaItem: item)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _DockedFavorite(mediaItem: item),
      ],
    );
  }
}

/// Adds the playing song to, or removes it from, the loved songs.
class _DockedFavorite extends ConsumerWidget {
  const _DockedFavorite({required this.mediaItem});

  final MediaItem mediaItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loved = watchPlayerItemLoved(ref, mediaItem);
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return MergeSemantics(
      child: Semantics(
        toggled: loved,
        child: _CapsuleButton(
          key: const ValueKey('desktop-player-favorite'),
          icon: loved ? CupertinoIcons.star_fill : CupertinoIcons.star,
          label: loved
              ? l10n.trackOptionRemoveFromLoved
              : l10n.trackOptionAddToLoved,
          color: loved ? colorScheme.primary : colorScheme.onSurfaceVariant,
          iconSize: 17,
          onPressed: () => togglePlayerItemLoved(context, ref, mediaItem),
        ),
      ),
    );
  }
}

/// The docked bar's play button: a solid disc in the label color with the
/// glyph cut out of it, round while paused and while playing.
class _DockedPlayButton extends StatelessWidget {
  const _DockedPlayButton({
    required this.playing,
    required this.loading,
    required this.tooltip,
    required this.onPressed,
  });

  static const double _size = 36;

  final bool playing;
  final bool loading;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final disc = enabled
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.38);
    final glyph = colorScheme.surfaceContainerLowest;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: _size,
          child: Material(
            key: const ValueKey('desktop-player-play'),
            color: disc,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: Center(
                child: loading
                    ? AppLoadingIndicator(size: 16, color: glyph)
                    : Padding(
                        // The play triangle sits a little right of center.
                        padding: EdgeInsetsDirectional.only(
                          start: playing ? 0 : 2,
                        ),
                        child: Icon(
                          playing
                              ? CupertinoIcons.pause_fill
                              : CupertinoIcons.play_fill,
                          size: 18,
                          color: glyph,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The docked bar's volume: a speaker that mutes and unmutes, then the
/// level's slider.
class _DockedVolume extends ConsumerWidget {
  const _DockedVolume();

  /// A level raised since the mute counts as unmuted.
  void _toggleMute(WidgetRef ref) {
    final write = ref.read(systemVolumeWriterProvider);
    final muted = _volumeBeforeMute;
    if (muted != null && playbackOutputVolume.value <= 0) {
      _volumeBeforeMute = null;
      unawaited(write(muted));
      return;
    }
    final level = playbackOutputVolume.value;
    if (level <= 0) return;
    _volumeBeforeMute = level;
    unawaited(write(0));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = ref.watch(
      systemVolumeProvider.select(
        (state) => switch (state.value) {
          null => CupertinoIcons.speaker_2_fill,
          <= 0 => CupertinoIcons.speaker_slash_fill,
          < 0.34 => CupertinoIcons.speaker_1_fill,
          < 0.67 => CupertinoIcons.speaker_2_fill,
          _ => CupertinoIcons.speaker_3_fill,
        },
      ),
    );
    final cast = CastOutput.instance;
    return DesktopVolumeScroll(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListenableBuilder(
            listenable: cast,
            builder: (context, _) => _CapsuleButton(
              key: const ValueKey('desktop-player-volume'),
              label: context.l10n.nowPlayingVolume,
              color: cast.connected
                  ? colorScheme.primary
                  : colorScheme.onSurface,
              icon: cast.connected ? mosixIconFor(Icons.cast_connected) : icon,
              animateSwap: false,
              iconSize: 19,
              onPressed: () => _toggleMute(ref),
            ),
          ),
          SizedBox(
            width: 96,
            height: 24,
            child: PlayerVolumeControl(
              key: const ValueKey('desktop-player-volume-track'),
              foreground: colorScheme.onSurface,
              trackOnly: true,
            ),
          ),
        ],
      ),
    );
  }
}

enum _MosixMode { shuffle, repeat }

/// Shuffle or repeat in the capsule: small secondary glyphs, accent while
/// on, and dimmed while nothing is loaded.
class _MosixModeButton extends ConsumerWidget {
  const _MosixModeButton({required this.mode, required this.enabled});

  final _MosixMode mode;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(musicPlayerControllerProvider);
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    late final bool selected;
    late final IconData icon;
    late final String tooltip;
    late final VoidCallback onPressed;
    switch (mode) {
      case _MosixMode.shuffle:
        selected = ref.watch(
          playbackStateProvider.select(
            (state) => state.value?.shuffleMode == AudioServiceShuffleMode.all,
          ),
        );
        icon = CupertinoIcons.shuffle;
        tooltip = selected
            ? l10n.nowPlayingShuffleOn
            : l10n.nowPlayingPlayInOrder;
        onPressed = () => controller.setShuffle(!selected);
      case _MosixMode.repeat:
        final repeatMode = ref.watch(
          playbackStateProvider.select(
            (state) => state.value?.repeatMode ?? AudioServiceRepeatMode.none,
          ),
        );
        selected = repeatMode != AudioServiceRepeatMode.none;
        icon = repeatMode == AudioServiceRepeatMode.one
            ? CupertinoIcons.repeat_1
            : CupertinoIcons.repeat;
        tooltip = switch (repeatMode) {
          AudioServiceRepeatMode.one => l10n.nowPlayingRepeatOne,
          AudioServiceRepeatMode.none => l10n.nowPlayingRepeatOff,
          _ => l10n.nowPlayingRepeatAll,
        };
        onPressed = () => controller.setRepeatMode(switch (repeatMode) {
          AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
          AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
          _ => AudioServiceRepeatMode.none,
        });
    }
    // Narrow 24pt targets, as the reference app's: an accent disc of 24pt
    // marks the active mode, and a press darkens a 30pt one.
    return MergeSemantics(
      child: Semantics(
        toggled: selected,
        child: IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(
              fixedSize: const Size(24, 32),
              minimumSize: const Size(24, 32),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary.withValues(alpha: 0.1),
                  ),
                  child: const SizedBox.square(dimension: 24),
                ),
              MosixPlaybackButton(
                key: ValueKey('desktop-player-${mode.name}'),
                icon: icon,
                tooltip: tooltip,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                iconSize: 12.5,
                padding: EdgeInsets.zero,
                pointerPress: true,
                pressDiameter: 30,
                onPressed: enabled ? onPressed : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Artwork, title and artist for the Material bar. The whole group opens
/// Now Playing, like tapping the mobile mini player.
class _TrackSummary extends StatelessWidget {
  const _TrackSummary({required this.mediaItem});

  final MediaItem? mediaItem;

  @override
  Widget build(BuildContext context) {
    final item = mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Artwork(mediaItem: item, size: 56, radius: 12),
        const SizedBox(width: 12),
        Flexible(
          child: item == null
              ? Text(
                  context.l10n.desktopPlayerIdle,
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : _TitleAndArtist(mediaItem: item),
        ),
        const SizedBox(width: 8),
      ],
    );
    if (item == null) return content;
    final press = desktopRowInk(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _toggleNowPlaying,
      splashFactory: press.splashFactory,
      highlightColor: press.highlightColor,
      child: Padding(padding: const EdgeInsets.all(4), child: content),
    );
  }
}

class _TitleAndArtist extends StatelessWidget {
  const _TitleAndArtist({required this.mediaItem});

  final MediaItem mediaItem;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return PlayerTrackCrossfade(
      trackKey: mediaItem.id,
      alignment: AlignmentDirectional.topStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExplicitTrackTitle(
            title: mediaItem.title,
            explicit: parseExplicitFlag(mediaItem.extras?['explicit']) == true,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Consumer(
            builder: (context, ref, _) => Text(
              playerSubtitle(context, ref, mediaItem),
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // While the desktop follows a phone, the bar shows and drives it.
          LinkPlayingOnText(
            color: colorScheme.primary,
            style: textTheme.labelSmall,
            glyphSize: 14,
          ),
        ],
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.mediaItem,
    required this.size,
    required this.radius,
  });

  final MediaItem? mediaItem;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Now Playing opens in the content pane rather than as a route, so the
    // artwork has no route transition to fly in.
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: PlayerArtwork(
          artUri: mediaItem?.artUri?.toString(),
          colorScheme: Theme.of(context).colorScheme,
          cacheWidth: (size * 2).round(),
          iconSize: size * 0.4,
          crossfade: playerTrackChangeMotion(context),
        ),
      ),
    );
  }
}

/// Previous, play/pause and next. Material keeps the mini player's filled
/// play button, round while paused and square while playing.
class _Transport extends ConsumerWidget {
  const _Transport({required this.enabled, this.docked = false});

  final bool enabled;

  /// Mosix's docked bar, with its play button on a solid disc.
  final bool docked;

  // Media controls keep their order in right-to-left layouts.
  @override
  Widget build(BuildContext context, WidgetRef ref) => Directionality(
    textDirection: TextDirection.ltr,
    child: _buildControls(context, ref),
  );

  Widget _buildControls(BuildContext context, WidgetRef ref) {
    final controller = ref.read(musicPlayerControllerProvider);
    final isPlaying = ref.watch(playbackPlayingProvider);
    final isLoading = ref.watch(playbackLoadingProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    // Talk skips by seconds on both sides of play; previous and next move
    // to the slots around the transport.
    final kind = ref.watch(playerMediaKindProvider);
    final skip = kind.isSpoken ? watchSkipSeconds(ref) : null;
    final playTooltip = desktopTooltip(
      context,
      isPlaying ? l10n.actionPause : l10n.tooltipPlay,
      DesktopCommand.playPause,
    );
    final previousTooltip = skip != null
        ? l10n.playerSkipBack(skip.back)
        : desktopTooltip(
            context,
            playerPreviousTooltip(l10n, kind),
            DesktopCommand.previous,
          );
    final nextTooltip = skip != null
        ? l10n.playerSkipForward(skip.forward)
        : desktopTooltip(
            context,
            playerNextTooltip(l10n, kind),
            DesktopCommand.next,
          );
    final onPlayPause = enabled && !isLoading
        ? () => controller.togglePlayPause(isPlaying)
        : null;
    final VoidCallback? onPrevious = !enabled
        ? null
        : skip != null
        ? controller.skipBack
        : controller.previous;
    final VoidCallback? onNext = !enabled
        ? null
        : skip != null
        ? controller.skipForward
        : controller.next;

    if (context.isMosix) {
      // The transport sizes its own buttons, not the capsule's 37pt ones.
      return IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MosixPlaybackButton(
              icon: skip != null
                  ? SkipSecondsIcon.cupertinoGlyph(skip.back, forward: false)
                  : CupertinoIcons.backward_fill,
              tooltip: previousTooltip,
              color: colorScheme.onSurface,
              // Glyphs and spacing of the reference app's capsule: 30pt skip
              // and 36pt play targets.
              iconSize: 20.5,
              padding: const EdgeInsets.symmetric(
                horizontal: 4.75,
                vertical: 5.75,
              ),
              pointerPress: true,
              pressDiameter: 31,
              onPressed: onPrevious,
            ),
            if (docked) ...[
              const SizedBox(width: 8),
              _DockedPlayButton(
                playing: isPlaying,
                loading: isLoading,
                tooltip: playTooltip,
                onPressed: onPlayPause,
              ),
              const SizedBox(width: 8),
            ] else
              MosixPlaybackButton(
                icon: isPlaying
                    ? CupertinoIcons.pause_fill
                    : CupertinoIcons.play_fill,
                tooltip: playTooltip,
                color: colorScheme.onSurface,
                iconSize: 25.5,
                padding: const EdgeInsets.symmetric(
                  horizontal: 5.25,
                  vertical: 3.25,
                ),
                loading: isLoading,
                pointerPress: true,
                // Press discs: 40 pt behind play, 31 behind the skips.
                pressDiameter: 40,
                // The reference's play triangle sits 1.25pt right of the
                // button's center, its pause bars on it.
                offsetGlyph: CupertinoIcons.play_fill,
                glyphOffset: const Offset(1.25, 0),
                onPressed: onPlayPause,
              ),
            MosixPlaybackButton(
              icon: skip != null
                  ? SkipSecondsIcon.cupertinoGlyph(skip.forward, forward: true)
                  : CupertinoIcons.forward_fill,
              tooltip: nextTooltip,
              color: colorScheme.onSurface,
              iconSize: 20.5,
              padding: const EdgeInsets.symmetric(
                horizontal: 4.75,
                vertical: 5.75,
              ),
              pointerPress: true,
              pressDiameter: 31,
              // Measured: the reference's disc sits 0.75pt left of the
              // glyph's center.
              pressOffset: const Offset(-0.75, 0),
              onPressed: onNext,
            ),
          ],
        ),
      );
    }
    final previousIcon = skip == null
        ? null
        : SkipSecondsIcon(seconds: skip.back, forward: false);
    final nextIcon = skip == null
        ? null
        : SkipSecondsIcon(seconds: skip.forward, forward: true);
    if (materialExpressiveEnabled(context)) {
      return SizedBox(
        width: 192,
        child: ExpressivePlaybackTransport(
          colorScheme: colorScheme,
          playing: isPlaying,
          loading: isLoading,
          dense: true,
          playTooltip: playTooltip,
          previousTooltip: previousTooltip,
          nextTooltip: nextTooltip,
          onPlayPause: onPlayPause,
          onPrevious: onPrevious,
          onNext: onNext,
          previousIcon: previousIcon,
          nextIcon: nextIcon,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconButton(
          tooltip: previousTooltip,
          icon: previousIcon ?? const AppIcon(Icons.skip_previous),
          onPressed: onPrevious,
        ),
        const SizedBox(width: 8),
        AppIconButton.filled(
          tooltip: playTooltip,
          isSelected: isPlaying,
          style: IconButton.styleFrom(
            backgroundColor: colorScheme.primary,
            foregroundColor: colorScheme.onPrimary,
          ),
          icon: isLoading
              ? AppLoadingIndicator(size: 20, color: colorScheme.onPrimary)
              : const AppIcon(Icons.play_arrow),
          selectedIcon: isLoading
              ? AppLoadingIndicator(size: 20, color: colorScheme.onPrimary)
              : const AppIcon(Icons.pause),
          onPressed: onPlayPause,
        ),
        const SizedBox(width: 8),
        AppIconButton(
          tooltip: nextTooltip,
          icon: nextIcon ?? const AppIcon(Icons.skip_next),
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Where a song has shuffle or repeat beside the transport: previous or
/// next for an episode or book file, which move by chapter where it has
/// chapters, and nothing for a station.
class _KindStepButton extends ConsumerWidget {
  const _KindStepButton({
    required this.next,
    required this.enabled,
    required this.song,
    this.size,
  });

  final bool next;
  final bool enabled;

  /// What a song shows here.
  final Widget song;

  /// The Material slot's size.
  final double? size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(playerMediaKindProvider);
    if (kind.isSong) return song;
    if (kind.isLive) return const SizedBox.shrink();
    final controller = ref.read(musicPlayerControllerProvider);
    final l10n = context.l10n;
    final chapters = ref.watch(playerChaptersProvider).isNotEmpty;
    final mosix = context.isMosix;
    final tooltip = desktopTooltip(
      context,
      next
          ? playerNextTooltip(l10n, kind, chapters: chapters)
          : playerPreviousTooltip(l10n, kind, chapters: chapters),
      next ? DesktopCommand.next : DesktopCommand.previous,
    );
    final button = AppIconButton(
      key: ValueKey(
        next ? 'desktop-player-step-next' : 'desktop-player-step-previous',
      ),
      tooltip: tooltip,
      iconSize: mosix ? 15 : 20,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: AppIcon(
        mosix
            ? (next
                  ? CupertinoIcons.forward_end_fill
                  : CupertinoIcons.backward_end_fill)
            : (next ? Icons.skip_next : Icons.skip_previous),
      ),
      onPressed: enabled
          ? (next ? controller.next : controller.previous)
          : null,
    );
    return size == null
        ? button
        : SizedBox.square(
            dimension: size,
            child: Center(child: button),
          );
  }
}

/// Elapsed time, seek track and duration. Watches the playback position on
/// its own so the rest of the bar does not rebuild every tick.
class _SeekRow extends ConsumerWidget {
  const _SeekRow({
    required this.mediaItem,
    this.dense = false,
    this.remaining = true,
  });

  final MediaItem? mediaItem;

  /// Mosix only: the end shows the time left rather than the length.
  final bool remaining;

  /// The Mosix LCD's thin bar with a small thumb.
  final bool dense;

  // Time runs left to right in right-to-left layouts too.
  @override
  Widget build(BuildContext context, WidgetRef ref) => RepaintBoundary(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: _buildRow(context, ref),
    ),
  );

  Widget _buildRow(BuildContext context, WidgetRef ref) {
    final item = mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    final mosix = context.isMosix;
    final kind = mediaKindOf(item);
    // A station has no length to seek in.
    // The LCD keeps its on-air line alone.
    if (kind.isLive) {
      if (dense) return const SizedBox.shrink();
      return Center(child: PlayerLiveMark(color: colorScheme.onSurfaceVariant));
    }
    final clock = kind.isSpoken ? formatPlayerClock : formatClock;
    final duration = item?.duration ?? Duration.zero;
    final visible = TickerMode.valuesOf(context).enabled;
    final position = item == null
        ? Duration.zero
        : (visible
              ? ref.watch(playbackPositionProvider)
              : ref.read(playbackPositionProvider));
    final playing =
        (visible
            ? ref.watch(playbackPlayingProvider)
            : ref.read(playbackPlayingProvider)) &&
        !(visible
            ? ref.watch(playbackLoadingProvider)
            : ref.read(playbackLoadingProvider));
    final timeStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final elapsed = position.inSeconds.clamp(0, duration.inSeconds);
    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: dense ? 3 : 4,
        activeTrackColor: mosix
            ? colorScheme.onSurface.withValues(alpha: 0.85)
            : colorScheme.primary,
        inactiveTrackColor: mosix
            ? colorScheme.onSurface.withValues(alpha: 0.16)
            : colorScheme.secondaryContainer,
        thumbColor: dense ? colorScheme.onSurface : colorScheme.primary,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: dense ? 4 : 6),
        overlayShape: RoundSliderOverlayShape(overlayRadius: dense ? 8 : 12),
      ),
      child: PlaybackSeekSlider(
        key: ValueKey(item?.id),
        position: position,
        duration: duration,
        playing: playing,
        hairline: dense,
        onSeek: ref.read(musicPlayerControllerProvider).seek,
      ),
    );
    // The LCD has room for the bar alone; Now Playing shows the times.
    if (dense) return slider;
    return Row(
      children: [
        Text(clock(elapsed), style: timeStyle),
        const SizedBox(width: 8),
        Expanded(child: slider),
        const SizedBox(width: 8),
        Text(
          mosix && remaining
              ? '-${clock(duration.inSeconds - elapsed)}'
              : clock(duration.inSeconds),
          style: timeStyle,
        ),
      ],
    );
  }
}

/// Lyrics and Up Next, which toggle the trailing inspector, downloads, and
/// volume. Material fills its third of the bar, with phones and downloads
/// after Up Next and then the volume slider, and paused local playback adds
/// a dismiss button. The Mosix capsule, as the reference app's, has only
/// phones, lyrics, Up Next and a volume button whose slider grows in a pill
/// over lyrics and Up Next; downloads, the mini player, dismiss and Cast are
/// in the LCD's More.
/// The phones button shows only while a phone is connected over Mosix Link.
class _TrailingControls extends ConsumerWidget {
  const _TrailingControls({required this.enabled, this.appTheme});

  /// Narrowest room in which the Material bar keeps its volume slider.
  static const double _materialVolumeMinWidth = 140;

  /// Space between the Material bar's button groups.
  static const double _groupGap = 8;

  final bool enabled;

  /// The Material bar's app theme, for the downloads button and popover.
  final ThemeData? appTheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!context.isMosix) {
      return _buildMaterial(
        context,
        ref,
        enabled && _canDismissDesktopPlayer(ref),
      );
    }
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<DesktopInspectorPanel?>(
          valueListenable: desktopInspectorPanel,
          builder: (context, panel, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: _inspectorToggles(
              context,
              panel,
              kind: ref.watch(playerMediaKindProvider),
            ),
          ),
        ),
        const DesktopLinkDevicesButton(),
        const DesktopDownloadsButton(),
        const DesktopCastButton(),
        const _DockedVolume(),
        if (desktopMiniPlayerSupported)
          _CapsuleButton(
            key: const ValueKey('desktop-player-mini'),
            icon: CupertinoIcons.rectangle_on_rectangle,
            label: desktopTooltip(
              context,
              l10n.desktopMenuMiniPlayer,
              DesktopCommand.miniPlayer,
            ),
            color: colorScheme.onSurface,
            iconSize: 17,
            onPressed: toggleDesktopMiniPlayer,
          ),
        ValueListenableBuilder<bool>(
          valueListenable: desktopNowPlayingOpen,
          builder: (context, open, _) => _CapsuleButton(
            key: const ValueKey('desktop-player-now-playing'),
            icon: CupertinoIcons.fullscreen,
            label: l10n.nowPlayingTitle,
            color: open ? colorScheme.primary : colorScheme.onSurface,
            iconSize: 17,
            onPressed: enabled || open ? _toggleNowPlaying : null,
          ),
        ),
        if (enabled && _canDismissDesktopPlayer(ref))
          _CapsuleButton(
            key: const ValueKey('desktop-player-dismiss'),
            icon: CupertinoIcons.xmark,
            label: l10n.actionDismiss,
            color: colorScheme.onSurfaceVariant,
            iconSize: 15,
            onPressed: () => _dismissDesktopPlayer(ref),
          ),
      ],
    );
  }

  /// Material joins the controls into one connected M3E button group, then
  /// the volume slider and dismiss on its own. A narrow window drops the
  /// slider first, then Cast; the volume shortcuts still work.
  Widget _buildMaterial(BuildContext context, WidgetRef ref, bool canDismiss) {
    final colorScheme = Theme.of(context).colorScheme;
    final appTheme = this.appTheme ?? Theme.of(context);
    final link = ref.watch(linkDevicesAvailableProvider);
    final kind = ref.watch(playerMediaKindProvider);
    final buttons =
        (kind.isLive ? 2 : 3) +
        (desktopMiniPlayerSupported ? 1 : 0) +
        (link ? 1 : 0);
    Widget group(bool cast) => ValueListenableBuilder<DesktopInspectorPanel?>(
      valueListenable: desktopInspectorPanel,
      builder: (context, panel, _) => ConnectedIconButtons(
        colorScheme: colorScheme,
        children: [
          ..._inspectorToggles(context, panel, kind: kind),
          if (desktopMiniPlayerSupported) _miniPlayerButton(context),
          // The menus and sheets these open keep the app scheme.
          if (link)
            Theme(data: appTheme, child: const DesktopLinkDevicesButton()),
          Theme(data: appTheme, child: const DesktopDownloadsButton()),
          if (cast) Theme(data: appTheme, child: const DesktopCastButton()),
        ],
      ),
    );
    // Kept across resize frames, which only build the row around them again.
    Widget? withCast;
    Widget? withoutCast;
    Widget? volume;
    final dismiss = canDismiss
        ? ConnectedIconButtons(
            colorScheme: colorScheme,
            children: [_dismissButton(context, ref)],
          )
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        double width(int count) => ConnectedIconButtons.widthOf(context, count);
        final fixed = width(buttons) + (canDismiss ? _groupGap + width(1) : 0);
        final castCost = width(buttons + 1) - width(buttons);
        final cast = constraints.maxWidth - fixed >= castCost;
        final slider =
            constraints.maxWidth - fixed - (cast ? castCost : 0) >=
            _groupGap + _materialVolumeMinWidth;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            cast ? withCast ??= group(true) : withoutCast ??= group(false),
            if (slider) ...[
              const SizedBox(width: _groupGap),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: volume ??= PlayerVolumeControl(
                    foreground: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
            if (dismiss != null) ...[const SizedBox(width: _groupGap), dismiss],
          ],
        );
      },
    );
  }

  List<Widget> _inspectorToggles(
    BuildContext context,
    DesktopInspectorPanel? panel, {
    required MediaKind kind,
  }) {
    final mosix = context.isMosix;
    final l10n = context.l10n;
    return [
      if (!kind.isLive)
        _InspectorToggle(
          key: const ValueKey('desktop-player-lyrics'),
          panel: DesktopInspectorPanel.lyrics,
          selected: panel == DesktopInspectorPanel.lyrics,
          enabled: enabled,
          tooltip: desktopTooltip(
            context,
            kind.isSpoken
                ? l10n.nowPlayingTranscript
                : l10n.nowPlayingTabLyrics,
            DesktopCommand.lyrics,
          ),
          icon: mosix ? CupertinoIcons.quote_bubble : Icons.lyrics_outlined,
        ),
      _InspectorToggle(
        key: const ValueKey('desktop-player-up-next'),
        panel: DesktopInspectorPanel.upNext,
        selected: panel == DesktopInspectorPanel.upNext,
        enabled: enabled,
        tooltip: desktopTooltip(
          context,
          l10n.nowPlayingUpNext,
          DesktopCommand.upNext,
        ),
        icon: mosix ? CupertinoIcons.list_bullet : Icons.queue_music,
      ),
    ];
  }

  Widget _miniPlayerButton(BuildContext context) => AppIconButton(
    key: const ValueKey('desktop-player-mini'),
    tooltip: desktopTooltip(
      context,
      context.l10n.desktopMenuMiniPlayer,
      DesktopCommand.miniPlayer,
    ),
    icon: const AppIcon(Icons.picture_in_picture_alt_outlined),
    onPressed: toggleDesktopMiniPlayer,
  );

  Widget _dismissButton(BuildContext context, WidgetRef ref) => AppIconButton(
    key: const ValueKey('desktop-player-dismiss'),
    tooltip: context.l10n.actionDismiss,
    icon: const AppIcon.adaptive(Icons.close),
    onPressed: () => _dismissDesktopPlayer(ref),
  );
}

/// Whether the bar offers to dismiss: local playback that is paused.
bool _canDismissDesktopPlayer(WidgetRef ref) =>
    !ref.watch(playbackPlayingProvider) &&
    !ref.watch(playbackLoadingProvider) &&
    ref.watch(activeRemotePlaybackProvider) == null;

/// Ends paused playback and hides the bar with its panels.
Future<void> _dismissDesktopPlayer(WidgetRef ref) async {
  await ref.read(musicPlayerControllerProvider).dismiss();
  desktopPlayerDismissed.value = true;
  desktopInspectorPanel.value = null;
  closeDesktopNowPlaying();
}

/// The level the capsule's speaker muted; unmuting restores it.
double? _volumeBeforeMute;

/// A trailing button of the Mosix capsule, as the reference app's: nothing
/// under the pointer, no tooltip, and a 40pt dark disc while pressed.
class _CapsuleButton extends StatelessWidget {
  const _CapsuleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
    this.animateSwap = true,
    this.iconSize = 19,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool animateSwap;
  final double iconSize;

  @override
  Widget build(BuildContext context) => MosixPlaybackButton(
    icon: icon,
    tooltip: label,
    color: color,
    iconSize: iconSize,
    padding: EdgeInsets.zero,
    pointerPress: true,
    pressDiameter: 40,
    animateSwap: animateSwap,
    onPressed: onPressed,
  );
}

/// A toggle for one inspector panel. Mosix marks the open panel with the
/// accent alone, as the reference app's capsule; Material uses the selected
/// standard icon button.
class _InspectorToggle extends StatelessWidget {
  const _InspectorToggle({
    super.key,
    required this.panel,
    required this.selected,
    required this.enabled,
    required this.tooltip,
    required this.icon,
  });

  final DesktopInspectorPanel panel;
  final bool selected;
  final bool enabled;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final mosix = context.isMosix;
    final colorScheme = Theme.of(context).colorScheme;
    // An open panel can always close, even after playback stops.
    final onPressed = enabled || selected
        ? () => toggleDesktopInspector(panel)
        : null;
    if (mosix) {
      return MergeSemantics(
        child: Semantics(
          selected: selected,
          child: _CapsuleButton(
            icon: icon,
            label: tooltip,
            color: selected ? colorScheme.primary : colorScheme.onSurface,
            onPressed: onPressed,
          ),
        ),
      );
    }
    // In Material the button is a group segment that fills and rounds
    // fully while its panel is open.
    return AppIconButton(
      tooltip: tooltip,
      isSelected: selected,
      icon: AppIcon(icon),
      onPressed: onPressed,
    );
  }
}
