import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
<<<<<<< HEAD
=======
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerExitEvent, kPrimaryMouseButton;
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderProxyBox;
>>>>>>> theirs
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/song_lyrics_offset_provider.dart';
import 'package:mosix/theme/material_expressive.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/theme/cover_palette.dart';
import 'package:mosix/theme/mosix_icons.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/theme/player_artwork_theme.dart';
import 'package:mosix/services/cast_output.dart';
import 'package:mosix/services/link/desktop/link_desktop_host.dart';
<<<<<<< HEAD
import 'package:mosix/services/playback_deck.dart' show playbackOutputVolume;
=======
import 'package:mosix/utils/audio_quality_badge_policy.dart';
>>>>>>> theirs
import 'package:mosix/utils/lyrics_parser.dart';
import 'package:mosix/utils/lyrics_timeline.dart';
import 'package:mosix/utils/page_choices.dart';
import 'package:mosix/utils/string_utils.dart';
import 'package:mosix/utils/text_direction.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_menu_button.dart';
import 'package:mosix/widgets/audio_quality_badges.dart';
<<<<<<< HEAD
=======
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/cast_device_picker.dart';
import 'package:mosix/widgets/desktop/desktop_airplay_button.dart';
>>>>>>> theirs
import 'package:mosix/widgets/desktop/desktop_commands.dart';
import 'package:mosix/widgets/desktop/desktop_cast_button.dart';
import 'package:mosix/widgets/desktop/desktop_downloads_button.dart';
import 'package:mosix/widgets/desktop/desktop_inspector.dart';
import 'package:mosix/widgets/desktop/desktop_link_devices_button.dart';
import 'package:mosix/widgets/desktop/desktop_link_devices_sheet.dart'
    show showDesktopLinkDevicesSheet;
import 'package:mosix/widgets/desktop/desktop_row_ink.dart';
import 'package:mosix/widgets/desktop/desktop_window.dart';
import 'package:mosix/widgets/desktop/desktop_volume_scroll.dart';
import 'package:mosix/widgets/expressive_navigation_bar.dart'
    show FloatingChrome;
import 'package:mosix/widgets/expressive_playback_transport.dart';
import 'package:mosix/widgets/expressive_pressable.dart';
import 'package:mosix/widgets/link/link_devices_sheet.dart';
<<<<<<< HEAD
import 'package:mosix/widgets/mosix_playback_button.dart';
import 'package:mosix/widgets/mosix_player_background.dart';
import 'package:mosix/widgets/mosix_player_favorite_button.dart'
    show togglePlayerItemLoved, watchPlayerItemLoved;
=======
import 'package:mosix/widgets/lossless_mark.dart';
import 'package:mosix/widgets/mini_player_handoff.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/mosix_context_menu.dart' show mosixMenuAnchor;
import 'package:mosix/widgets/mosix_playback_button.dart';
import 'package:mosix/widgets/mosix_player_background.dart';
import 'package:mosix/widgets/output_waves_glyph.dart';
import 'package:mosix/widgets/overflow_marquee.dart';
>>>>>>> theirs
import 'package:mosix/widgets/player_artwork.dart';
import 'package:mosix/widgets/player_collection_actions.dart';
import 'package:mosix/widgets/player_kinds/player_kind_state.dart';
import 'package:mosix/widgets/player_kinds/player_kind_widgets.dart';
import 'package:mosix/widgets/player_lyric_preview.dart'
    show shouldRefreshLyricPreview;
import 'package:mosix/widgets/player_lyrics.dart';
import 'package:mosix/widgets/player_next_artwork_prewarmer.dart';
import 'package:mosix/widgets/player_playback_controls.dart';
import 'package:mosix/widgets/player_track_crossfade.dart';
import 'package:mosix/widgets/player_volume_control.dart';
import 'package:mosix/widgets/playback_seek_slider.dart';
import 'package:mosix/widgets/player_kinds/player_sleep_timer.dart';
import 'package:mosix/widgets/sleep_timer/desk/sleep_timer_host.dart';
import 'package:mosix/widgets/sleep_timer/sleep_flower.dart';
import 'package:mosix/widgets/sleep_timer/sleep_timer_dim.dart';
import 'package:mosix/widgets/sleep_timer/sleep_timer_pill.dart';
import 'package:mosix/utils/playback_seek_preview.dart';

part 'desktop_mini_player.dart';
part 'desktop_player_island.dart';

/// An explicit dismiss hides the idle bar. Any active track shows it again.
final desktopPlayerDismissed = ValueNotifier<bool>(false);

/// The desktop player. It replaces the mobile mini player: no
/// swipe gestures, with transport, seek, volume, lyrics, Up Next and
/// downloads in reach. Paused local playback offers a dismiss button.
/// Clicking the artwork or title shows Now
/// Playing in the content pane; lyrics and Up Next toggle the trailing
/// inspector.
///
/// The shell floats it over the bottom of the content pane. Material draws
/// a card in the current artwork's scheme ([PlayerArtworkTheme]) that opens
/// under the pointer and tucks in as the page scrolls ([_PlayerIsland]).
/// Mosix draws a glass capsule: shuffle and transport, a center display
/// with the track and its progress, then lyrics, Up Next, downloads and
/// volume.
class DesktopPlayerBar extends ConsumerStatefulWidget {
  const DesktopPlayerBar({super.key});

  /// Height of the Material island.
  static const double islandHeight = 64;

  /// Space between the Material island and the bottom of the window.
  static const double islandMargin = 18;

  /// The room over the island for the running sleep timer's pill: its height
  /// and the gap under it.
  static const double sleepPillRoom = 44;

  /// The widest the Material island opens, and the least space it leaves
  /// beside it.
  static const double islandWidth = 1080;
  static const double islandSide = 16;

  /// Height of the Mosix bar docked along the window's bottom edge.
  static const double dockedHeight = 80;

  /// Height of the Mosix capsule.
  static const double mosixHeight = 54;

  /// Space between the Mosix capsule and the bottom of the window.
  static const double floatingMargin = 19;

  /// Bottom padding the content pane gives its pages, so their last rows
  /// scroll clear of the floating player with a margin above it.
  static double insetOf(BuildContext context) =>
      (context.isMosix
          ? mosixHeight + floatingMargin
          : islandHeight + islandMargin) +
      12;

  /// The widest the Mosix capsule grows, as the reference app's edge to
  /// edge.
  static const double mosixWidth = 700;

  /// Width of the Mosix capsule in a content pane [paneWidth] wide, never
  /// closer than 12 to the pane's sides.
  static double floatingWidth(double paneWidth) =>
      math.min(mosixWidth, math.max(0.0, paneWidth - 24));

  @override
  ConsumerState<DesktopPlayerBar> createState() => _DesktopPlayerBarState();
}

class _DesktopPlayerBarState extends ConsumerState<DesktopPlayerBar> {
  /// The song a dismissed bar still shows while it leaves.
  MediaItem? _last;
  Timer? _nextTimer;

  @override
  void initState() {
    super.initState();
    desktopPlayerDismissed.addListener(_followDismissed);
    ref.listenManual(
      currentMediaItemProvider.select((item) => item.value?.artUri),
      (_, cover) => _warm(cover?.toString()),
    );
    ref.listenManual(nextQueueArtUriProvider, (_, cover) => _warmNext(cover));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _warm(ref.read(currentMediaItemProvider).value?.artUri?.toString());
    _warmNext(ref.read(nextQueueArtUriProvider));
  }

  @override
  void dispose() {
    desktopPlayerDismissed.removeListener(_followDismissed);
    _nextTimer?.cancel();
    super.dispose();
  }

  void _followDismissed() => setState(() {});

  // Now Playing takes its colours from the cover. Known ahead, it opens and
  // changes songs on them instead of on gray.
  void _warm(String? cover) {
    if (cover == null || cover.isEmpty) return;
    if (context.isMosix) {
      unawaited(CoverPalette.resolveSourceColor(cover));
    } else {
      PlayerArtworkTheme.warm(cover, Theme.of(context).brightness);
    }
  }

  void _warmNext(String? cover) {
    _nextTimer?.cancel();
    if (cover == null) return;
    _nextTimer = Timer(PlayerNextArtworkPrewarmer.settle, () {
      _warm(cover);
      // The bar and the row that plays show it at this size.
      final image = coverImageProvider(
        cover,
        cacheWidth: PlayerArtwork.miniCacheWidth,
      );
      if (image != null) {
        unawaited(precacheImage(image, context, onError: (_, _) {}));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(playerUiEnabledProvider)) return const SizedBox.shrink();
    final current = ref.watch(currentMediaItemProvider).value;
    if (current != null || !desktopPlayerDismissed.value) _last = current;
    final mediaItem = _last;
    return context.isMosix
<<<<<<< HEAD
        ? _OpaqueLabels(child: _MosixDockedBar(mediaItem: mediaItem))
        // The bar takes the track's artwork scheme; the downloads popover
        // it hosts keeps the app scheme. Only the fill fades: moving the
        // whole scheme rebuilt the bar on every frame of a song change.
=======
        ? _OpaqueLabels(
            child: _MosixPlayerBar(
              mediaItem: mediaItem,
              airPlay: ref.watch(desktopAirPlayPlayerProvider),
            ),
          )
        // The island takes the track's artwork scheme; the menus it opens
        // keep the app scheme. Only the fill fades: moving the whole scheme
        // rebuilt the player on every frame of a song change.
>>>>>>> theirs
        : PlayerArtworkTheme(
            artUri: mediaItem?.artUri?.toString(),
            fadesSurfaceOnly: true,
            background: _islandFill,
            child: _PlayerIsland(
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

/// The mini player's fill, which fades on a song change while the scheme
/// swaps.
Color _barFill(ColorScheme scheme) => scheme.surfaceContainer;

/// Shows Now Playing in the content pane, or returns to the content when it
/// is already showing.
void _toggleNowPlaying() =>
    desktopNowPlayingOpen.value = !desktopNowPlayingOpen.value;

<<<<<<< HEAD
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
=======
/// The Mosix capsule: shuffle, transport and repeat, the center display,
/// then downloads, lyrics, Up Next and a volume button whose slider opens in
/// a popover. Its buttons take macOS
/// toolbar sizes rather than touch sizes. A narrow window keeps the track
/// and the transport, as on a phone; the cover opens the rest.
class _MosixPlayerBar extends StatelessWidget {
  const _MosixPlayerBar({required this.mediaItem, required this.airPlay});
>>>>>>> theirs

  final MediaItem? mediaItem;
  final String? airPlay;

  /// The capsule's width below which its display would have no room beside
  /// every control.
  static const double _compactWidth = 440;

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
<<<<<<< HEAD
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
=======
          child: Padding(
            // Shuffle starts 17 pt from the capsule's edge.
            padding: const EdgeInsetsDirectional.fromSTEB(11, 4, 8, 4),
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth <
                      _compactWidth - 19 + (airPlay == null ? 0 : 37)
                  ? Row(
                      children: [
                        Expanded(child: _MosixLcd(mediaItem: mediaItem)),
                        const SizedBox(width: 8),
                        _Transport(enabled: loaded),
                        if (airPlay != null && constraints.maxWidth >= 320)
                          DesktopAirPlayButton(playerId: airPlay!),
                      ],
                    )
                  : Row(
                      children: [
                        _KindStepButton(
                          next: false,
                          enabled: loaded,
                          song: _MosixModeButton(
                            mode: PlayerPlaybackMode.shuffle,
                            enabled: loaded,
                          ),
                        ),
                        _Transport(enabled: loaded),
                        _KindStepButton(
                          next: true,
                          enabled: loaded,
                          song: _MosixModeButton(
                            mode: PlayerPlaybackMode.repeat,
                            enabled: loaded,
                          ),
                        ),
                        // The artwork starts 17.5 pt after repeat.
                        const SizedBox(width: 11),
                        Expanded(child: _MosixLcd(mediaItem: mediaItem)),
                        const SizedBox(width: 8),
                        _TrailingControls(enabled: loaded),
                        if (airPlay != null)
                          DesktopAirPlayButton(playerId: airPlay!),
                      ],
                    ),
>>>>>>> theirs
            ),
          ),
        ),
      ),
    );
  }
}

<<<<<<< HEAD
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

=======
>>>>>>> theirs
/// Shuffle or repeat in the capsule: small secondary glyphs, accent while
/// on, and dimmed while nothing is loaded.
class _MosixModeButton extends ConsumerWidget {
  const _MosixModeButton({required this.mode, required this.enabled});

  final PlayerPlaybackMode mode;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final (:selected, :icon, :tooltip, :onPressed) = watchPlaybackMode(
      context,
      ref,
      mode,
    );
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
                icon: mosixIconFor(icon),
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

class _TitleAndArtist extends StatelessWidget {
  const _TitleAndArtist({required this.mediaItem, this.twoLines = false});

  /// Null shows that nothing plays.
  final MediaItem? mediaItem;

  /// Shows what this computer follows in place of the artist, where a third
  /// line has no room.
  final bool twoLines;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final mediaItem = this.mediaItem;
    final alignment = twoLines
        ? AlignmentDirectional.centerStart
        : AlignmentDirectional.topStart;
    if (mediaItem == null) {
      return PlayerTrackCrossfade(
        trackKey: null,
        alignment: alignment,
        child: Text(
          context.l10n.desktopPlayerIdle,
          style: textTheme.titleSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return PlayerTrackCrossfade(
      trackKey: mediaItem.id,
      alignment: alignment,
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
            builder: (context, ref, _) =>
                twoLines && ref.watch(activeRemotePlaybackProvider) != null
                ? const SizedBox.shrink()
                : _SleepPausedLine(
                    paused:
                        sleepFlowerLayout(context) &&
                        ref.watch(playerPausedBySleepProvider),
                    child: Text(
                      playerSubtitle(context, ref, mediaItem),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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

/// The artist, or that the sleep timer paused the music while it did.
class _SleepPausedLine extends StatelessWidget {
  const _SleepPausedLine({required this.paused, required this.child});

  final bool paused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.effects(
      context,
      const AppMotionSpec(Duration.zero, Curves.linear),
    );
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedSwitcher(
      duration: motion.duration,
      switchInCurve: motion.curve,
      switchOutCurve: motion.leaving,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [...previous, ?current],
      ),
      child: !paused
          ? child
          : Row(
              key: const ValueKey('desktop-player-sleep-paused'),
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(Icons.bedtime_outlined, size: 13, color: color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    context.l10n.nowPlayingSleepTimerPaused,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: color),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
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
          // The decode a large cover falls back on until its own is there.
          cacheWidth: math.max(
            PlayerArtwork.miniCacheWidth,
            (size * 2).round(),
          ),
          iconSize: size * 0.4,
          crossfade: playerTrackChangeMotion(context),
        ),
      ),
    );
  }
}

/// What the transport's buttons show and do now. Talk skips by seconds on
/// both sides of play; previous and next move to the slots around it.
({
  bool playing,
  bool loading,
  ({int back, int forward})? skip,
  String playTooltip,
  String previousTooltip,
  String nextTooltip,
  Widget? previousIcon,
  Widget? nextIcon,
  VoidCallback? onPlayPause,
  VoidCallback? onPrevious,
  VoidCallback? onNext,
})
_watchTransport(BuildContext context, WidgetRef ref, {required bool enabled}) {
  final controller = ref.read(musicPlayerControllerProvider);
  final playing = ref.watch(playbackPlayingProvider);
  final loading = ref.watch(playbackLoadingProvider);
  final l10n = context.l10n;
  final kind = ref.watch(playerMediaKindProvider);
  final skip = kind.isSpoken ? watchSkipSeconds(ref) : null;
  return (
    playing: playing,
    loading: loading,
    skip: skip,
    playTooltip: desktopTooltip(
      context,
      playing ? l10n.actionPause : l10n.tooltipPlay,
      DesktopCommand.playPause,
    ),
    previousTooltip: skip != null
        ? l10n.playerSkipBack(skip.back)
        : desktopTooltip(
            context,
            playerPreviousTooltip(l10n, kind),
            DesktopCommand.previous,
          ),
    nextTooltip: skip != null
        ? l10n.playerSkipForward(skip.forward)
        : desktopTooltip(
            context,
            playerNextTooltip(l10n, kind),
            DesktopCommand.next,
          ),
    previousIcon: skip == null
        ? null
        : SkipSecondsIcon(seconds: skip.back, forward: false),
    nextIcon: skip == null
        ? null
        : SkipSecondsIcon(seconds: skip.forward, forward: true),
    onPlayPause: enabled && !loading
        ? () => controller.togglePlayPause(playing)
        : null,
    onPrevious: !enabled
        ? null
        : skip != null
        ? controller.skipBack
        : controller.previous,
    onNext: !enabled
        ? null
        : skip != null
        ? controller.skipForward
        : controller.next,
  );
}

/// Previous, play/pause and next, for the Mosix capsule and the mini
/// player. Material keeps the mini player's filled play button, round while
/// paused and square while playing.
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
    final colorScheme = Theme.of(context).colorScheme;
    final (
      playing: isPlaying,
      loading: isLoading,
      :skip,
      :playTooltip,
      :previousTooltip,
      :nextTooltip,
      :previousIcon,
      :nextIcon,
      :onPlayPause,
      :onPrevious,
      :onNext,
    ) = _watchTransport(
      context,
      ref,
      enabled: enabled,
    );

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

<<<<<<< HEAD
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

=======
/// The thin seek bar of the Mosix LCD and the mini player.
class _SeekRow extends StatelessWidget {
  const _SeekRow({required this.mediaItem});

  final MediaItem? mediaItem;

>>>>>>> theirs
  // Time runs left to right in right-to-left layouts too.
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: _buildRow(context),
    ),
  );

  Widget _buildRow(BuildContext context) {
    final item = mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    final mosix = context.isMosix;
    final kind = mediaKindOf(item);
    // A station has no length to seek in.
    // The LCD keeps its on-air line alone.
    if (kind.isLive) return const SizedBox.shrink();
    // Room for the bar alone; Now Playing shows the times.
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        activeTrackColor: mosix
            ? colorScheme.onSurface.withValues(alpha: 0.85)
            : colorScheme.primary,
        inactiveTrackColor: mosix
            ? colorScheme.onSurface.withValues(alpha: 0.16)
            : colorScheme.secondaryContainer,
        thumbColor: colorScheme.onSurface,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
      ),
      child: playerSeekSlider(
        mediaId: item?.id,
        duration: item?.duration ?? Duration.zero,
        hairline: true,
      ),
    );
<<<<<<< HEAD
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
=======
  }
}

/// The Mosix center display: artwork, then the title and artist aligned
/// over a thin progress bar. Clicking the artwork or text opens Now
/// Playing. With nothing loaded it shows a music glyph.
class _MosixLcd extends StatefulWidget {
  const _MosixLcd({required this.mediaItem});

  static const double _artworkSize = 34;

  final MediaItem? mediaItem;

  @override
  State<_MosixLcd> createState() => _MosixLcdState();
}

class _MosixLcdState extends State<_MosixLcd> {
  /// The pointer over the LCD shows the title's favorite star.
  final _hovered = ValueNotifier(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PlayerTrackCrossfade(
    // The first song fades in over the idle glyph.
    trackKey: widget.mediaItem == null,
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    final item = widget.mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    if (item == null) {
      return Semantics(
        label: context.l10n.desktopPlayerIdle,
        excludeSemantics: true,
        child: Center(
          child: AppIcon(
            CupertinoIcons.music_note,
            size: 22,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    // Made outside the LayoutBuilder, so a resize frame only lays them out.
    final lines = _MosixLcdLines(mediaItem: item, hovered: _hovered);
    // Artwork and left-aligned lines centered on the capsule, as the
    // reference app's, with a hairline progress track under them from the
    // artwork's edge.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: MouseRegion(
            // The arrow, as over the reference's LCD and Mac buttons.
            cursor: SystemMouseCursors.basic,
            onEnter: (_) => _hovered.value = true,
            onExit: (_) => _hovered.value = false,
            // Only the cover opens Now Playing; a click on the lines does
            // nothing in the reference.
            child: Row(
              children: [
                _MosixLcdArtwork(
                  child: _Artwork(
                    mediaItem: item,
                    size: _MosixLcd._artworkSize,
                    radius: 5,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  // Larger text sizes shrink the lines to the capsule
                  // rather than clip them.
                  child: LayoutBuilder(
                    builder: (context, constraints) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: lines,
                      ),
                    ),
                  ),
                ),
                _MosixLcdTrailing(mediaItem: item),
              ],
            ),
          ),
        ),
        // The hairline's center sits 21.5 pt under the capsule's.
        Positioned(
          left: 0,
          right: 0,
          bottom: -1.5,
          height: 6,
          child: OverflowBox(maxHeight: 10, child: _SeekRow(mediaItem: item)),
        ),
      ],
    );
  }
}

/// The LCD's end, as measured on the reference app: the lossless mark (ink
/// 21.5 by 11.5pt, white at 26%) while the song is lossless, then More,
/// whose dots end 10pt before the progress track. More holds the song's
/// actions and the bar's own: downloads, the mini player and, while paused,
/// dismiss.
class _MosixLcdTrailing extends ConsumerStatefulWidget {
  const _MosixLcdTrailing({required this.mediaItem});

  final MediaItem mediaItem;

  @override
  ConsumerState<_MosixLcdTrailing> createState() => _MosixLcdTrailingState();
}

class _MosixLcdTrailingState extends ConsumerState<_MosixLcdTrailing> {
  final _metadata = PlayerMetadataController();

  /// The mark's word, kept from the last song until the next one's file is
  /// read, so it does not blink between two lossless songs.
  String? _lossless;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_MosixLcdTrailing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.id != widget.mediaItem.id) _load();
  }

  @override
  void dispose() {
    _metadata.dispose();
    super.dispose();
  }

  // A station or talk has no file quality to read.
  void _load() {
    final item = widget.mediaItem;
    unawaited(
      _metadata.load(
        mediaKindOf(item).isSong ? item : null,
        inspectUnresolvedContentUri: true,
      ),
    );
  }

  void _openMore(BuildContext button, {required bool canDismiss}) {
    final l10n = context.l10n;
    final box = mosixMenuAnchor(button);
    final cast = CastOutput.instance;
    unawaited(
      showDesktopPlayerMoreMenu(
        button,
        ref,
        // Measured: the reference app's menu ends 40pt above the button's
        // center, 13pt clear of the capsule.
        anchor: box == null
            ? null
            : Rect.fromLTWH(box.left, box.center.dy - 40, box.width, 0),
        mediaItem: widget.mediaItem,
        metadata: _metadata,
        colorScheme: Theme.of(context).colorScheme,
        extras: [
          // The capsule has no Cast button; the bar's own actions hold it.
          DesktopPlayerMenuExtra(
            cast.connected
                ? cast.deviceName ?? l10n.audioOutputCast
                : l10n.audioOutputCast,
            () => showCastDevicePicker(context, output: cast),
          ),
          DesktopPlayerMenuExtra(l10n.libraryDownloads, showDesktopDownloads),
          if (desktopMiniPlayerSupported)
            DesktopPlayerMenuExtra(
              l10n.desktopMenuMiniPlayer,
              toggleDesktopMiniPlayer,
            ),
          if (canDismiss)
            DesktopPlayerMenuExtra(
              l10n.actionDismiss,
              () => unawaited(_dismissDesktopPlayer(ref)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final canDismiss = _canDismissDesktopPlayer(ref);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListenableBuilder(
          listenable: _metadata,
          builder: (context, _) {
            final word = _metadata.simpleQualityLabel;
            if (word != null || !_metadata.loading) {
              _lossless =
                  word == simpleQualityLossless || word == simpleQualityHiRes
                  ? word
                  : null;
            }
            final label = playerQualityBadgeLabel(_lossless);
            final motion = playerTrackChangeMotion(context);
            return AnimatedSwitcher(
              duration: motion.duration,
              switchInCurve: motion.curve,
              switchOutCurve: motion.leaving,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  axis: Axis.horizontal,
                  alignment: AlignmentDirectional.centerEnd,
                  sizeFactor: animation,
                  child: child,
                ),
              ),
              child: label == null
                  ? const SizedBox.shrink()
                  : Tooltip(
                      message: label,
                      excludeFromSemantics: true,
                      child: Semantics(
                        label: label,
                        child: Padding(
                          // The top inset sets its ink 0.5pt lower, on the
                          // reference's rows.
                          padding: const EdgeInsetsDirectional.only(
                            top: 1,
                            end: 7.5,
                          ),
                          child: LosslessMark(
                            key: const ValueKey('desktop-player-lossless'),
                            size: 13,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.26,
                            ),
                          ),
                        ),
                      ),
                    ),
            );
          },
        ),
        // Unlike a toolbar's pull-down, the capsule's menu opens on release.
        Builder(
          builder: (button) => _CapsuleButton(
            key: const ValueKey('desktop-player-more'),
            icon: CupertinoIcons.ellipsis,
            label: MaterialLocalizations.of(context).moreButtonTooltip,
            color: colorScheme.onSurface,
            onPressed: () => _openMore(button, canDismiss: canDismiss),
          ),
        ),
      ],
    );
  }
}

/// The LCD's artwork, which grows by a tenth under the pointer and shows
/// that a click opens Now Playing.
class _MosixLcdArtwork extends StatefulWidget {
  const _MosixLcdArtwork({required this.child});

  final Widget child;

  @override
  State<_MosixLcdArtwork> createState() => _MosixLcdArtworkState();
}

class _MosixLcdArtworkState extends State<_MosixLcdArtwork> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // A hover: the fast spring for the lift. Measured on the reference, the
    // overlay comes in over 300ms and leaves over 250.
    final lift = MosixMotion.fast;
    final fade = reduceMotion
        ? const AppMotionSpec(Duration.zero, Curves.linear)
        : _hovered
        ? AppMotionSpec(
            MotionPace.duration(const Duration(milliseconds: 300)),
            Curves.easeOutCubic,
          )
        : AppMotionSpec(
            MotionPace.duration(const Duration(milliseconds: 250)),
            Curves.easeOut,
          );
    final cover = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && !reduceMotion ? 1.1 : 1,
        duration: reduceMotion ? Duration.zero : lift.duration,
        curve: lift.curve,
        child: Stack(
          alignment: Alignment.center,
          children: [
            widget.child,
            Positioned.fill(
              child: AnimatedOpacity(
                key: const ValueKey('desktop-player-artwork-overlay'),
                opacity: _hovered ? 1 : 0,
                duration: fade.duration,
                curve: fade.curve,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(
                      context.tokens.radiusThumb - 4,
                    ),
                  ),
                  // Measured: the reference's arrows point up right and down
                  // left over 17pt; mirrored, as the font has no such glyph.
                  child: Transform.translate(
                    offset: const Offset(0.25, 0.5),
                    child: Transform.flip(
                      flipX: true,
                      child: const Icon(
                        CupertinoIcons.arrow_up_left_arrow_down_right,
                        size: 18.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // Held, the reference's cover does not change; the release opens.
    return Semantics(
      button: true,
      label: context.l10n.nowPlayingTitle,
      child: GestureDetector(
        key: const ValueKey('desktop-player-artwork'),
        behavior: HitTestBehavior.opaque,
        onTap: _toggleNowPlaying,
        child: cover,
      ),
    );
  }
}

/// The display's title and "artist · album" line, both left-aligned.
/// A line too long for the capsule scrolls twice, then rests at its start.
/// When Linux renders on the CPU, reveal the full text on hover instead.
class _MosixLcdLines extends ConsumerWidget {
  const _MosixLcdLines({required this.mediaItem, required this.hovered});

  final MediaItem mediaItem;
  final ValueListenable<bool> hovered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    // A station shows what is on air; a book or episode its author or show.
    final subtitle = mediaKindOf(mediaItem).isSong
        ? [
            mediaItem.artist,
            mediaItem.album,
          ].where((part) => part != null && part.trim().isNotEmpty).join(' · ')
        : playerSubtitle(context, ref, mediaItem);
    final software = desktopSoftwareRenderingFor(context);
    final playing = !software && ref.watch(playbackPlayingProvider);
    Widget line(String text, {required Widget child}) => software
        ? Tooltip(message: text, excludeFromSemantics: true, child: child)
        : OverflowMarquee(
            resetKey: (mediaItem.id, text),
            playing: playing,
            maxCycles: 2,
            child: child,
          );

    final style = textTheme.bodyMedium?.copyWith(fontSize: 13, height: 1.25);
    return PlayerTrackCrossfade(
      trackKey: mediaItem.id,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: line(
                  mediaItem.title,
                  child: ExplicitTrackTitle(
                    title: mediaItem.title,
                    explicit:
                        parseExplicitFlag(mediaItem.extras?['explicit']) ==
                        true,
                    style: style?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    // The library's square; its look in the capsule is
                    // unmeasured.
                    badge: const LibraryExplicitBadge(
                      content: null,
                      album: true,
                    ),
                  ),
                ),
              ),
              if (mediaKindOf(mediaItem).isSong)
                _MosixLcdFavorite(mediaItem: mediaItem, hovered: hovered),
            ],
          ),
          // The capsule has two lines: while the desktop follows a phone,
          // the second names it instead.
          if (ref.watch(
            activeRemotePlaybackProvider.select((remote) => remote != null),
          ))
            LinkPlayingOnText(
              color: colorScheme.primary,
              style: style?.copyWith(fontWeight: FontWeight.w600),
              glyphSize: 12,
            )
          else if (subtitle.isNotEmpty)
            line(
              subtitle,
              child: Text(
                subtitle,
                // As white as the title, as the reference app's measures.
                style: style?.copyWith(color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}

/// The title's favorite star, as the reference app's LCD: a dim outline
/// that shows at once while the pointer is over the LCD. A loved song keeps
/// a filled star.
class _MosixLcdFavorite extends ConsumerWidget {
  const _MosixLcdFavorite({required this.mediaItem, required this.hovered});

  final MediaItem mediaItem;
  final ValueListenable<bool> hovered;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PlayerItemLoved(
    item: mediaItem,
    builder: (context, loved) {
      final l10n = context.l10n;
      return ValueListenableBuilder<bool>(
        valueListenable: hovered,
        builder: (context, hovered, _) {
          if (!hovered && !loved) return const SizedBox.shrink();
          return Semantics(
            button: true,
            toggled: loved,
            label: loved
                ? l10n.trackOptionRemoveFromLoved
                : l10n.trackOptionAddToLoved,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('desktop-player-favorite'),
              behavior: HitTestBehavior.opaque,
              onTap: () => togglePlayerItemLoved(context, ref, mediaItem),
              child: Padding(
                // Measured: 10pt of ink, 4pt after the title's, its foot on
                // the baseline.
                padding: const EdgeInsetsDirectional.only(start: 3.5),
                child: Icon(
                  loved ? CupertinoIcons.star_fill : CupertinoIcons.star,
                  size: 11,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.25),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// The Mosix capsule's trailing controls: phones,
/// lyrics, Up Next and a volume button whose slider grows in a pill over
/// lyrics and Up Next; downloads, the mini player, dismiss and Cast are in
/// the LCD's More.
>>>>>>> theirs
/// The phones button shows only while a phone is connected over Mosix Link.
class _TrailingControls extends ConsumerWidget {
  const _TrailingControls({required this.enabled});

  final bool enabled;

  @override
<<<<<<< HEAD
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
=======
  Widget build(BuildContext context, WidgetRef ref) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const DesktopLinkDevicesButton(),
      _MosixVolume(
        covered: ValueListenableBuilder<DesktopInspectorPanel?>(
>>>>>>> theirs
          valueListenable: desktopInspectorPanel,
          builder: (context, panel, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: _inspectorToggles(
              context,
              panel,
              kind: ref.watch(playerMediaKindProvider),
<<<<<<< HEAD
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
=======
              enabled: enabled,
            ),
          ),
        ),
>>>>>>> theirs
      ),
    ],
  );
}

/// Lyrics and Up Next, which toggle the trailing inspector.
List<Widget> _inspectorToggles(
  BuildContext context,
  DesktopInspectorPanel? panel, {
  required MediaKind kind,
  required bool enabled,
  bool lyrics = true,
  bool upNext = true,
}) {
  final mosix = context.isMosix;
  final l10n = context.l10n;
  return [
    if (!kind.isLive && lyrics)
      _InspectorToggle(
        key: const ValueKey('desktop-player-lyrics'),
        panel: DesktopInspectorPanel.lyrics,
        selected: panel == DesktopInspectorPanel.lyrics,
        enabled: enabled,
        tooltip: desktopTooltip(
          context,
          kind.isSpoken ? l10n.nowPlayingTranscript : l10n.nowPlayingTabLyrics,
          DesktopCommand.lyrics,
        ),
        icon: mosix ? CupertinoIcons.quote_bubble : Icons.lyrics_outlined,
      ),
    if (upNext)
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

/// What the Material island's More menu can hold, in the menu's order.
enum _BarExtra {
  shuffle,
  repeat,
  stepPrevious,
  stepNext,
  lyrics,
  upNext,
  sleep,
  miniPlayer,
  link,
  downloads,
  airPlay,
  cast,
  dismiss,
}

/// The Material island's More button, for the rarer controls and the ones a
/// narrow window has no room for. The menu reads their state as it opens.
class _BarMoreButton extends ConsumerWidget {
  const _BarMoreButton({
    required this.extras,
    required this.enabled,
    required this.color,
    required this.airPlay,
    required this.onMenu,
  });

  final List<_BarExtra> extras;

  /// Opens the AirPlay speakers over this button.
  final DesktopAirPlayMenu airPlay;

  /// Whether a song is loaded, which the playback controls need.
  final bool enabled;

  /// The glyph's colour; the menu takes the theme around the button.
  final Color color;

  /// Called as the menu opens and closes.
  final ValueChanged<bool> onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppIconButton(
    key: const ValueKey('desktop-player-more'),
    tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
    color: color,
    iconSize: 22,
    icon: const AppIcon(Icons.more_vert),
    onPressed: () => _open(context, ref),
  );

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final kind = ref.read(playerMediaKindProvider);
    final state = ref.read(playbackStateProvider).value;
    final shuffle = state?.shuffleMode == AudioServiceShuffleMode.all;
    final repeat = state?.repeatMode ?? AudioServiceRepeatMode.none;
    final chapters = ref.read(playerChaptersProvider).isNotEmpty;
    final panel = desktopInspectorPanel.value;
    final cast = CastOutput.instance;
    // Toggles show a check while on.
    AppMenuItem<_BarExtra> item(
      _BarExtra extra,
      String label,
      IconData icon, {
      String? subtitle,
      bool on = false,
    }) => AppMenuItem(
      value: extra,
      label: label,
      subtitle: subtitle,
      leading: AppIcon(icon),
      selected: on ? true : null,
    );
    final items = [
      for (final extra in extras)
        ?switch (extra) {
          _BarExtra.shuffle when enabled => item(
            extra,
            l10n.actionShuffle,
            Icons.shuffle,
            on: shuffle,
          ),
          _BarExtra.repeat when enabled => item(
            extra,
            switch (repeat) {
              AudioServiceRepeatMode.one => l10n.nowPlayingRepeatOne,
              AudioServiceRepeatMode.none => l10n.nowPlayingRepeatOff,
              _ => l10n.nowPlayingRepeatAll,
            },
            repeat == AudioServiceRepeatMode.one
                ? Icons.repeat_one
                : Icons.repeat,
            on: repeat != AudioServiceRepeatMode.none,
          ),
          _BarExtra.stepPrevious when enabled => item(
            extra,
            playerPreviousTooltip(l10n, kind, chapters: chapters),
            Icons.skip_previous,
          ),
          _BarExtra.stepNext when enabled => item(
            extra,
            playerNextTooltip(l10n, kind, chapters: chapters),
            Icons.skip_next,
          ),
          _BarExtra.lyrics
              when enabled || panel == DesktopInspectorPanel.lyrics =>
            item(
              extra,
              kind.isSpoken
                  ? l10n.nowPlayingTranscript
                  : l10n.nowPlayingTabLyrics,
              Icons.lyrics_outlined,
              on: panel == DesktopInspectorPanel.lyrics,
            ),
          _BarExtra.upNext
              when enabled || panel == DesktopInspectorPanel.upNext =>
            item(
              extra,
              l10n.nowPlayingUpNext,
              Icons.queue_music,
              on: panel == DesktopInspectorPanel.upNext,
            ),
          _BarExtra.sleep when ref.read(sleepTimerAvailableProvider) => item(
            extra,
            l10n.nowPlayingSleepTimer,
            Icons.bedtime_outlined,
            subtitle: playerSleepTimerSubtitle(
              context,
              ref.read(musicPlayerControllerProvider),
              kind: kind,
            ),
          ),
          _BarExtra.miniPlayer => item(
            extra,
            l10n.desktopMenuMiniPlayer,
            Icons.picture_in_picture_alt_outlined,
          ),
          _BarExtra.link => item(extra, l10n.linkDevicesTitle, Icons.phonelink),
          _BarExtra.downloads => item(
            extra,
            l10n.libraryDownloads,
            Icons.download_rounded,
          ),
          _BarExtra.airPlay => AppMenuItem(
            value: extra,
            label: desktopAirPlayLabel,
            leading: const OutputWavesGlyph(),
          ),
          _BarExtra.cast => item(
            extra,
            cast.connected
                ? cast.deviceName ?? l10n.audioOutputCast
                : l10n.audioOutputCast,
            cast.connected ? Icons.cast_connected : Icons.cast,
          ),
          _BarExtra.dismiss => item(extra, l10n.actionDismiss, Icons.close),
          _ => null,
        },
    ];
    onMenu(true);
    final picked = await showAppMenuPopup<_BarExtra>(
      context: context,
      items: items,
      preferAbove: true,
    ).whenComplete(() => onMenu(false));
    if (picked == null || !context.mounted) return;
    final controller = ref.read(musicPlayerControllerProvider);
    switch (picked) {
      case _BarExtra.shuffle:
        controller.setShuffle(!shuffle);
      case _BarExtra.repeat:
        controller.setRepeatMode(switch (repeat) {
          AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
          AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
          _ => AudioServiceRepeatMode.none,
        });
      case _BarExtra.stepPrevious:
        controller.previous();
      case _BarExtra.stepNext:
        controller.next();
      case _BarExtra.lyrics:
        toggleDesktopInspector(DesktopInspectorPanel.lyrics);
      case _BarExtra.upNext:
        toggleDesktopInspector(DesktopInspectorPanel.upNext);
      case _BarExtra.sleep:
        desktopSleepCard.value = SleepCardOrigin.more;
      case _BarExtra.miniPlayer:
        toggleDesktopMiniPlayer();
      case _BarExtra.link:
        showDesktopLinkDevicesSheet(context);
      case _BarExtra.downloads:
        showDesktopDownloads();
      case _BarExtra.airPlay:
        airPlay.open();
      case _BarExtra.cast:
        showCastDevicePicker(context, output: cast);
      case _BarExtra.dismiss:
        _dismissDesktopPlayer(ref);
    }
  }
}

/// Whether the bar offers to dismiss: local playback that is paused.
bool _canDismissDesktopPlayer(WidgetRef ref) =>
    !ref.watch(playbackPlayingProvider) &&
    !ref.watch(playbackLoadingProvider) &&
    ref.watch(activeRemotePlaybackProvider) == null;

/// Ends paused playback and hides the bar with its panels.
Future<void> _dismissDesktopPlayer(WidgetRef ref) async {
  final controller = ref.read(musicPlayerControllerProvider);
  // Set first: the bar leaves with its song, not after it.
  desktopPlayerDismissed.value = true;
  await controller.dismiss();
  desktopInspectorPanel.value = null;
  closeDesktopNowPlaying();
}

/// The volume the capsule's speaker muted and its level; unmuting restores it.
({DesktopVolume volume, double level})? _volumeBeforeMute;

<<<<<<< HEAD
=======
/// An exponential ease-out with a 67 ms time constant over 400 ms, fitted
/// to the reference app's volume pill at 60 fps.
class _ExpoOut extends Curve {
  const _ExpoOut();

  @override
  double transformInternal(double t) =>
      (1 - math.exp(-6 * t)) / (1 - math.exp(-6));
}

/// The Mosix capsule's volume, as the reference app's: pressing the
/// speaker grows a glass pill with the slider leftward over [covered],
/// which fades out under it, and the pill folds once the pointer leaves.
/// A click on the speaker while the pill is open mutes or unmutes.
class _MosixVolume extends ConsumerStatefulWidget {
  const _MosixVolume({required this.covered});

  /// The buttons the open pill covers.
  final Widget covered;

  @override
  ConsumerState<_MosixVolume> createState() => _MosixVolumeState();
}

class _MosixVolumeState extends ConsumerState<_MosixVolume>
    with TickerProviderStateMixin {
  // Measured on the reference app: a 40pt pill, 113pt wide when open, grows
  // from a disc around the speaker, 1pt past the row's end. Its 54pt track
  // ends 22.5pt and starts 76.5pt before the button's center.
  static const _pillHeight = 40.0;
  static const _openWidth = 113.0;
  static const _speakerCenter = 18.5;
  static const _trackEnd = 22.5;
  static const _trackStart = 76.5;
  static const _buttonSize = Size(37, 32);

  final _cast = CastOutput.instance;
  late final _pill = AnimationController(vsync: this);
  late final _covers = AnimationController(vsync: this, value: 1);
  bool _open = false;
  bool _openedOnPress = false;
  bool _hovered = false;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _cast.addListener(_castChanged);
  }

  @override
  void dispose() {
    _cast.removeListener(_castChanged);
    _pill.dispose();
    _covers.dispose();
    super.dispose();
  }

  void _castChanged() {
    if (mounted) setState(() {});
  }

  Duration _paced(int milliseconds) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : MotionPace.duration(Duration(milliseconds: milliseconds));

  // Measured: the pill opens in about 400ms as the buttons under it fade
  // in 120; it folds in 100 and they come back over 300 after 50.
  void _show() {
    if (_open) return;
    setState(() => _open = true);
    _pill.animateTo(1, duration: _paced(400), curve: const _ExpoOut());
    _covers.animateTo(0, duration: _paced(120));
  }

  void _hide() {
    if (!_open) return;
    setState(() => _open = false);
    _pill.animateTo(0, duration: _paced(100));
    _covers.animateTo(
      1,
      duration: _paced(350),
      curve: const Interval(1 / 7, 1, curve: Curves.easeOutCubic),
    );
  }

  void _endDrag() {
    _dragging = false;
    if (!_hovered) _hide();
  }

  /// A level raised since the mute counts as unmuted.
  void _toggleMute() {
    final volume = ref.read(desktopVolumeProvider);
    final muted = _volumeBeforeMute;
    final level = volume.level ?? 0;
    if (muted != null &&
        identical(muted.volume.remote, volume.remote) &&
        level <= 0) {
      _volumeBeforeMute = null;
      unawaited(volume.set(muted.level));
      return;
    }
    if (level <= 0) return;
    _volumeBeforeMute = (volume: volume, level: level);
    unawaited(volume.set(0));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => _hovered = true,
      onExit: (_) {
        _hovered = false;
        if (!_dragging) _hide();
      },
      child: Padding(
        // The pill's full height counts as over it.
        padding: EdgeInsets.symmetric(
          vertical: (_pillHeight - _buttonSize.height) / 2,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A station or a book has one toggle; two buttons' room
                // stays so the open pill never reaches the song's More.
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: _buttonSize.width * 2),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    heightFactor: 1,
                    child: FadeTransition(
                      opacity: _covers,
                      child: IgnorePointer(
                        ignoring: _open,
                        child: widget.covered,
                      ),
                    ),
                  ),
                ),
                SizedBox.fromSize(size: _buttonSize),
              ],
            ),
            _pillLayer(),
            _trackLayer(colorScheme),
            PositionedDirectional(
              end: 0,
              top: 0,
              width: _buttonSize.width,
              height: _buttonSize.height,
              child: _speaker(colorScheme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillLayer() => AnimatedBuilder(
    animation: _pill,
    builder: (context, _) {
      final t = _pill.value;
      return PositionedDirectional(
        end: -1,
        top: (_buttonSize.height - _pillHeight) / 2,
        width: _pillHeight + (_openWidth - _pillHeight) * t,
        height: _pillHeight,
        child: t == 0
            ? const SizedBox.shrink()
            : IgnorePointer(
                child: MosixGlassPanel(
                  radius: _pillHeight / 2,
                  highlightBorder: true,
                  // About 40 levels lighter than the capsule, as measured,
                  // and lighter at the top.
                  tintColor: Colors.white,
                  tintOpacity: 0.39,
                  // It shows at once and fades as it folds.
                  glassProgress: _open ? (t * 4).clamp(0.0, 1.0) : t,
                  child: Opacity(
                    opacity: _open ? 1 : t,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(
                          Radius.circular(_pillHeight / 2),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0, 0.5, 0.5, 1],
                          colors: [
                            Color(0x1BFFFFFF),
                            Color(0x00FFFFFF),
                            Color(0x00000000),
                            Color(0x30000000),
                          ],
                        ),
                      ),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
      );
    },
  );

  Widget _trackLayer(ColorScheme colorScheme) => AnimatedBuilder(
    animation: _pill,
    child: Listener(
      onPointerDown: (_) => _dragging = true,
      onPointerUp: (_) => _endDrag(),
      onPointerCancel: (_) => _endDrag(),
      child: PlayerVolumeControl(
        key: const ValueKey('desktop-player-volume-track'),
        foreground: colorScheme.onSurface,
        trackOnly: true,
      ),
    ),
    builder: (context, track) {
      final t = _pill.value;
      // Both ends travel out from the speaker's center.
      final end = _speakerCenter + _trackEnd * t;
      final start = _speakerCenter + _trackStart * t;
      return PositionedDirectional(
        end: end,
        top: (_buttonSize.height - 24) / 2,
        width: start - end,
        height: 24,
        // The track leaves at once as the pill folds.
        child: Visibility(
          visible: _open && start - end >= 8,
          maintainState: true,
          child: track!,
        ),
      );
    },
  );

  Widget _speaker(ColorScheme colorScheme) {
    final remote = ref.watch(
      desktopVolumeProvider.select((volume) => volume.remote != null),
    );
    IconData glyph(AsyncValue<double> state) => switch (state.value) {
      null => CupertinoIcons.speaker_2_fill,
      <= 0 => CupertinoIcons.speaker_slash_fill,
      < 0.34 => CupertinoIcons.speaker_1_fill,
      < 0.67 => CupertinoIcons.speaker_2_fill,
      _ => CupertinoIcons.speaker_3_fill,
    };
    final icon = ref.watch(
      remote
          ? activeRemoteVolumeProvider.select(glyph)
          : systemVolumeProvider.select(glyph),
    );
    final cast = _cast;
    return Listener(
      // The pill opens as the speaker is pressed, as the reference's.
      onPointerDown: (event) {
        if (_open ||
            event.kind != PointerDeviceKind.mouse ||
            event.buttons != kPrimaryMouseButton) {
          return;
        }
        _openedOnPress = true;
        _show();
      },
      // The button's click lands after this callback.
      onPointerUp: (_) => scheduleMicrotask(() => _openedOnPress = false),
      onPointerCancel: (_) => _openedOnPress = false,
      child: DesktopVolumeScroll(
        child: _CapsuleButton(
          key: const ValueKey('desktop-player-volume'),
          label: context.l10n.nowPlayingVolume,
          color: cast.connected ? colorScheme.primary : colorScheme.onSurface,
          icon: cast.connected ? mosixIconFor(Icons.cast_connected) : icon,
          // The level's glyph changes as the volume moves, with no bounce.
          animateSwap: false,
          // Unlike the other buttons, the speaker greys while held, and a
          // quick click still darkens its disc fully before it leaves fast.
          pressDim: 0.22,
          pressCompletes: true,
          pressRelease: const Duration(milliseconds: 120),
          // Measured: the reference's speaker is 23pt wide and 15.5 tall,
          // its ink a little left of and above the button's center.
          iconSize: 23,
          glyphOffset: const Offset(-0.5, -0.5),
          onPressed: () {
            if (_openedOnPress) return;
            // A key or screen reader, with no pointer to leave, closes it.
            if (!_open) {
              _show();
            } else if (_hovered) {
              _toggleMute();
            } else {
              _hide();
            }
          },
        ),
      ),
    );
  }
}

>>>>>>> theirs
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
    return AppIconButton(
      tooltip: tooltip,
      isSelected: selected,
      color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
      iconSize: 22,
      icon: AppIcon(icon),
      onPressed: onPressed,
    );
  }
}
