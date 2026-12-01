import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoButton, CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/controllers/clickable_metadata.dart' show pushPage;
import 'package:mosix/controllers/player_metadata_controller.dart';
import 'package:mosix/controllers/player_track_navigation.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/lyrics_translation_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/equalizer_screen.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/theme/player_artwork_theme.dart';
import 'package:mosix/utils/playback_seek_preview.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/desktop/desktop_inspector.dart';
import 'package:mosix/widgets/desktop/desktop_window.dart';
import 'package:mosix/widgets/lyrics_options_button.dart';
import 'package:mosix/widgets/material_player_backdrop.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';
import 'package:mosix/widgets/mosix_playback_button.dart';
import 'package:mosix/widgets/mosix_player_background.dart';
import 'package:mosix/widgets/mosix_player_favorite_button.dart';
import 'package:mosix/widgets/mosix_player_queue.dart';
import 'package:mosix/widgets/no_scrollbars.dart';
import 'package:mosix/widgets/player_artwork.dart';
import 'package:mosix/widgets/player_details_sheet.dart';
import 'package:mosix/widgets/player_lyrics_section.dart';
import 'package:mosix/widgets/player_metadata_title.dart';
import 'package:mosix/widgets/playback_source_label.dart';
import 'package:mosix/widgets/playback_tempo_sheet.dart';
import 'package:mosix/widgets/player_playback_controls.dart';
import 'package:mosix/widgets/player_track_crossfade.dart';
import 'package:mosix/widgets/player_volume_control.dart';
import 'package:mosix/widgets/playlist_picker_sheet.dart';
import 'package:mosix/widgets/song_share_sheet.dart';

/// Now Playing covers the desktop window: cover, title and transport on the
/// leading side, lyrics or Up Next ([desktopInspectorPanel]) on the trailing
/// side, the volume at the top and the panel toggles at the bottom. With no
/// panel the cover column
/// stands alone in the middle. Close or Escape return to the shell
/// ([desktopNowPlayingOpen]).
class DesktopNowPlaying extends ConsumerStatefulWidget {
  const DesktopNowPlaying({super.key, this.metadataControllerFactory});

  final PlayerMetadataController Function()? metadataControllerFactory;

  @override
  ConsumerState<DesktopNowPlaying> createState() => _DesktopNowPlayingState();
}

class _DesktopNowPlayingState extends ConsumerState<DesktopNowPlaying> {
  late final _metadata =
      widget.metadataControllerFactory?.call() ?? PlayerMetadataController();
  final _seekPreview = PlaybackSeekPreview();
  ProviderSubscription<AsyncValue<MediaItem?>>? _mediaItemSub;
  late final LyricsTranslationController _lyricsTranslation;

  /// The panel on the trailing side, kept while it animates closed.
  DesktopInspectorPanel? _lastPanel;

  /// The panel motion's value on its last frame, from 0 closed to 1 open.
  double? _panelProgress;

  _PlayerColumn? _column;

  @override
  void initState() {
    super.initState();
    _lyricsTranslation = ref.read(lyricsTranslationProvider.notifier);
    _mediaItemSub = ref.listenManual<AsyncValue<MediaItem?>>(
      currentMediaItemProvider,
      (previous, next) {
        if (previous?.value?.id != next.value?.id) _seekPreview.reset();
        if (previous?.value?.id == next.value?.id && previous != null) return;
        unawaited(
          _metadata.load(next.value, inspectUnresolvedContentUri: true),
        );
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _mediaItemSub?.close();
    _lyricsTranslation.cancel(owner: this);
    _metadata.dispose();
    _seekPreview.dispose();
    super.dispose();
  }

  /// Centers the top buttons on the traffic lights' row.
  static double _controlsTop(BuildContext context) =>
      (desktopTitleBarHeightFor(context) - 36) / 2;

  @override
  Widget build(BuildContext context) {
    final mediaItem = ref.watch(currentMediaItemProvider).value;
    if (context.isMosix) return _buildPlayer(context, mediaItem);
    // Material takes the track's artwork scheme. Providers are read above,
    // so the scoped builder reads none. The scheme swaps in one step and
    // only the page background moves, as on the phone player.
    return PlayerArtworkTheme(
      artUri: mediaItem?.artUri?.toString(),
      fadesSurfaceOnly: true,
      child: Builder(builder: (context) => _buildPlayer(context, mediaItem)),
    );
  }

  Widget _buildPlayer(BuildContext context, MediaItem? mediaItem) {
    final mosix = context.isMosix;
    final theme = mosix
        ? MosixTheme.fromContext(context, brightness: Brightness.dark)
        : Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Theme(
      data: theme,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (mosix)
              MosixPlayerBackground(artUri: mediaItem?.artUri)
            else if (mediaItem != null)
              MaterialPlayerBackdrop(
                mediaItem: mediaItem,
                colorScheme: colorScheme,
                showArtwork: false,
              )
            else
              PlayerArtworkSurface(surface: colorScheme.surface),
            ValueListenableBuilder<DesktopInspectorPanel?>(
              valueListenable: desktopInspectorPanel,
              builder: (context, panel, _) => mediaItem == null
                  ? Center(
                      child: Text(
                        context.l10n.nowPlayingNothingPlaying,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : _layout(context, mediaItem, colorScheme, panel),
            ),
            // The player covers the title bar row, so it drags the window.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: desktopTitleBarHeightFor(context),
              child: const DesktopWindowDragArea(zoomOnDoubleClick: true),
            ),
            // The close button follows the traffic lights, which hide in
            // full screen.
            ValueListenableBuilder<bool>(
              valueListenable: desktopWindowFullScreen,
              builder: (context, fullScreen, button) => PositionedDirectional(
                top: _controlsTop(context),
                start: desktopTitleBarInContentFor(context) && !fullScreen
                    ? desktopWindowControlsWidthFor(context) + 12
                    : 20,
                child: button!,
              ),
              child: _RoundButton(
                key: const ValueKey('desktop-now-playing-close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: mosix ? CupertinoIcons.xmark : Icons.close,
                onPressed: closeDesktopNowPlaying,
              ),
            ),
            PositionedDirectional(
              top: _controlsTop(context),
              end: 20,
              width: 260,
              child: _Capsule(
                child: PlayerVolumeControl(
                  foreground: mosix ? Colors.white : colorScheme.onSurface,
                ),
              ),
            ),
            PositionedDirectional(
              bottom: 20,
              end: 20,
              child: ValueListenableBuilder<DesktopInspectorPanel?>(
                valueListenable: desktopInspectorPanel,
                builder: (context, panel, _) => _Capsule(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Mosix reaches Speed and pitch from its More menu;
                      // the Material player has no More menu.
                      if (!mosix) ...[
                        Consumer(
                          builder: (context, ref, _) => _RoundButton(
                            key: const ValueKey('desktop-now-playing-tempo'),
                            tooltip: context.l10n.playbackTempoTitle,
                            icon: Icons.speed,
                            selected: ref.watch(
                              settingsProvider.select(
                                (settings) =>
                                    settings.playbackSpeed != 1 ||
                                    settings.playbackPitch != 0,
                              ),
                            ),
                            onPressed: () => showPlaybackTempoSheet(context),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      _RoundButton(
                        tooltip: context.l10n.nowPlayingTabLyrics,
                        icon: mosix
                            ? CupertinoIcons.quote_bubble
                            : Icons.lyrics_outlined,
                        selected: panel == DesktopInspectorPanel.lyrics,
                        onPressed: () => toggleDesktopInspector(
                          DesktopInspectorPanel.lyrics,
                        ),
                      ),
                      const SizedBox(width: 4),
                      _RoundButton(
                        tooltip: context.l10n.nowPlayingUpNext,
                        icon: mosix
                            ? CupertinoIcons.list_bullet
                            : Icons.queue_music,
                        selected: panel == DesktopInspectorPanel.upNext,
                        onPressed: () => toggleDesktopInspector(
                          DesktopInspectorPanel.upNext,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context,
    MediaItem mediaItem,
    ColorScheme colorScheme,
    DesktopInspectorPanel? panel,
  ) {
    if (panel != null) _lastPanel = panel;
    final reduce = MediaQuery.disableAnimationsOf(context);
    // Opening follows the inspector's spring; closing matches its exit
    // (Apple's fast critically damped spring in Mosix, M3 accelerate in Material).
    final motion = panel != null
        ? desktopInspectorMotion(context)
        : context.isMosix
        ? MosixMotion.fast
        : AppMotionSpec(
            MotionPace.duration(const Duration(milliseconds: 220)),
            Easing.standardAccelerate,
          );
    final panels = _panels(
      context,
      colorScheme,
      _panelProgress ?? (panel != null ? 1 : 0),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final player = _playerColumn(
          mediaItem,
          colorScheme,
          // The cover decodes once at its largest size rather than on every
          // frame of the resize.
          _largestColumnWidth,
        );
        return TweenAnimationBuilder<double>(
          tween: Tween(end: panel != null ? 1 : 0),
          duration: reduce ? Duration.zero : motion.duration,
          curve: motion.curve,
          onEnd: () {
            if (panel == null && mounted) setState(() => _lastPanel = null);
          },
          builder: (context, progress, panels) {
            _panelProgress = progress;
            return _sideLayout(context, constraints, player, panels!, progress);
          },
          child: panels,
        );
      },
    );
  }

  /// The widest the cover column gets, in any window.
  static const _largestColumnWidth = 520.0;

  /// The cover column's width under [limit], leaving room for the title and
  /// transport below.
  static double _columnWidthFor(BoxConstraints constraints, double limit) =>
      math.max(240.0, math.min(limit, constraints.maxHeight - 340));

  /// The same column while its inputs stay the same, so the panel motion and
  /// a window resize do not build it again.
  _PlayerColumn _playerColumn(
    MediaItem mediaItem,
    ColorScheme colorScheme,
    double decodeSize,
  ) {
    final column = _column;
    if (column != null &&
        identical(column.mediaItem, mediaItem) &&
        column.colorScheme == colorScheme &&
        column.decodeSize == decodeSize) {
      return column;
    }
    return _column = _PlayerColumn(
      mediaItem: mediaItem,
      metadata: _metadata,
      seekPreview: _seekPreview,
      colorScheme: colorScheme,
      decodeSize: decodeSize,
    );
  }

  /// The cover column moves from the middle to the leading 5/11 of the
  /// window as [progress] goes from 0 to 1, while [panels] fade in on the
  /// trailing 6/11. Both are built once and only placed here.
  Widget _sideLayout(
    BuildContext context,
    BoxConstraints constraints,
    Widget player,
    Widget panels,
    double progress,
  ) {
    final width = constraints.maxWidth;
    final size = progress.clamp(0.0, 1.0);
    final columnWidth = lerpDouble(
      _columnWidthFor(constraints, _largestColumnWidth),
      _columnWidthFor(constraints, math.min(440.0, width * 0.34)),
      size,
    )!;
    final leading = width * 5 / 11;
    final centerX = lerpDouble(width / 2, leading / 2, progress)!;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Whole device pixels, so the fading lyrics never land between pixels
    // and shimmer as they slide.
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final slide = ((1 - size) * 48 * pixelRatio).roundToDouble() / pixelRatio;
    return Stack(
      children: [
        Positioned.directional(
          textDirection: Directionality.of(context),
          start: centerX - columnWidth / 2,
          top: 0,
          bottom: 0,
          width: columnWidth,
          child: Center(
            child: SizedBox(width: columnWidth, child: player),
          ),
        ),
        PositionedDirectional(
          start: leading,
          end: 0,
          top: 0,
          bottom: 0,
          // A leaving panel stops taking clicks once it is mostly gone.
          child: IgnorePointer(
            ignoring: size < 0.5,
            child: ExcludeFocus(
              excluding: size == 0,
              child: Opacity(
                opacity: size,
                child: Transform.translate(
                  offset: Offset(slide * (rtl ? -1 : 1), 0),
                  child: RepaintBoundary(child: panels),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Lyrics and Up Next for the last panel, built while the panel motion
  /// stands at [progress].
  Widget _panels(
    BuildContext context,
    ColorScheme colorScheme,
    double progress,
  ) {
    final panel = _lastPanel;
    final showsLyrics = panel == DesktopInspectorPanel.lyrics;
    // Panels cross-fade on the effects spring only when one replaces
    // another; a panel that opens shows at once and fades with the panel
    // side.
    final crossFade = progress < 0.5
        ? const AppMotionSpec(Duration.zero, Curves.linear)
        : AppMotion.effects(
            context,
            const AppMotionSpec(Duration.zero, Curves.linear),
            mosix: MosixMotion.effects,
          );
    final switchDuration = crossFade.duration;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 72, 48, 80),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Hidden lyrics follow line positions so they reopen centered,
          // without running word animations off screen.
          IgnorePointer(
            key: const ValueKey('desktop-now-playing-lyrics'),
            ignoring: !showsLyrics,
            child: ExcludeFocus(
              excluding: !showsLyrics,
              child: AnimatedOpacity(
                opacity: showsLyrics ? 1 : 0,
                duration: switchDuration,
                curve: crossFade.curve,
                child: NoScrollbars(
                  child: PlayerLyricsSection(
                    metadata: _metadata,
                    seekPreview: _seekPreview,
                    colorScheme: colorScheme,
                    isActive: true,
                    animateWords: showsLyrics,
                    options: LyricsOptionsButton(
                      metadata: _metadata,
                      colorScheme: colorScheme,
                      translationOwner: this,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // A closed panel drops the queue at once rather than fading it
          // out behind the panel side that already has.
          if (panel != null)
            AnimatedSwitcher(
              duration: switchDuration,
              switchInCurve: crossFade.curve,
              switchOutCurve: crossFade.leaving,
              child: panel == DesktopInspectorPanel.upNext
                  ? KeyedSubtree(
                      key: const ValueKey('desktop-now-playing-upNext'),
                      child: NoScrollbars(
                        child: context.isMosix
                            ? MosixPlayerQueue(colorScheme: colorScheme)
                            : DesktopMaterialQueue(colorScheme: colorScheme),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

class _PlayerColumn extends StatelessWidget {
  const _PlayerColumn({
    required this.mediaItem,
    required this.metadata,
    required this.seekPreview,
    required this.colorScheme,
    required this.decodeSize,
  });

  final MediaItem mediaItem;
  final PlayerMetadataController metadata;
  final PlaybackSeekPreview seekPreview;
  final ColorScheme colorScheme;

  /// The width the cover is decoded at, at least the column's width.
  final double decodeSize;

  @override
  Widget build(BuildContext context) {
    final mosix = context.isMosix;
    final textTheme = Theme.of(context).textTheme;
    final corners = BorderRadius.circular(mosix ? 12 : 28);
    final artwork = PlayerArtwork(
      artUri: mediaItem.artUri?.toString(),
      colorScheme: colorScheme,
      iconSize: 96,
      cacheWidth: (decodeSize * MediaQuery.devicePixelRatioOf(context)).round(),
      crossfade: playerTrackChangeMotion(context),
    );
    final subtitle = [
      mediaItem.artist,
      mediaItem.album,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // As wide as the column, which the panel motion resizes.
        AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: corners,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 28,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            child: mosix
                ? ClipRSuperellipse(borderRadius: corners, child: artwork)
                : ClipRRect(borderRadius: corners, child: artwork),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: PlayerTrackCrossfade(
                trackKey: mediaItem.id,
                alignment: AlignmentDirectional.topStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PlayerMetadataTitle(
                      mediaItem: mediaItem,
                      metadata: metadata,
                      style:
                          (mosix ? textTheme.titleMedium : textTheme.titleLarge)
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                      maxLines: 1,
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (mosix
                                    ? textTheme.bodyMedium
                                    : textTheme.titleSmall)
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    PlaybackSourceLabel(
                      item: mediaItem,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (mosix) ...[
              const SizedBox(width: 8),
              _ActionDisc(
                child: MosixPlayerFavoriteButton(
                  mediaItem: mediaItem,
                  color: colorScheme.onSurface,
                  iconSize: _actionIconSize,
                  padding: _actionPadding,
                ),
              ),
              const SizedBox(width: 8),
              _ActionDisc(
                child: _PlayerMoreButton(
                  mediaItem: mediaItem,
                  metadata: metadata,
                  colorScheme: colorScheme,
                ),
              ),
            ],
          ],
        ),
        PlayerPlaybackControls(
          key: ValueKey(mediaItem.id),
          mediaId: mediaItem.id,
          duration: mediaItem.duration ?? Duration.zero,
          seekPreview: seekPreview,
          colorScheme: colorScheme,
          metadata: metadata,
          compact: true,
          edgeAligned: true,
        ),
      ],
    );
  }
}

const _actionIconSize = 16.0;
const _actionPadding = EdgeInsets.all(8);

/// The translucent disc behind the Favorite and More buttons.
class _ActionDisc extends StatelessWidget {
  const _ActionDisc({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 32,
    child: ClipOval(
      child: ColoredBox(
        color: Colors.white.withValues(alpha: 0.14),
        child: child,
      ),
    ),
  );
}

/// Actions for the playing song, including the desktop Equalizer entry.
class _PlayerMoreButton extends ConsumerWidget {
  const _PlayerMoreButton({
    required this.mediaItem,
    required this.metadata,
    required this.colorScheme,
  });

  final MediaItem mediaItem;
  final PlayerMetadataController metadata;
  final ColorScheme colorScheme;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final track = ref.read(playerCollectionTrackProvider(mediaItem)).value;
    final loved =
        track != null && ref.read(libraryCollectionsProvider).isLoved(track);
    MosixMenuAction row(
      BuildContext menuContext,
      String value,
      String label, {
      IconData? icon,
      String? subtitle,
      bool disclosure = false,
      bool selected = false,
    }) => MosixMenuAction(
      icon: icon,
      label: label,
      subtitle: subtitle,
      disclosure: disclosure,
      selected: selected,
      onPressed: () => Navigator.of(menuContext).pop(value),
    );
    final anchor = mosixMenuAnchor(context);
    final action = await showMosixContextMenu<String>(
      context: context,
      anchor: anchor,
      preferAbove: true,
      maxWidth: 240,
      builder: (menuContext) => MosixContextMenu(
        dense: true,
        groups: [
          [
            row(
              menuContext,
              'playlist',
              l10n.collectionAddToPlaylist,
              disclosure: true,
            ),
          ],
          [
            row(menuContext, 'details', l10n.mosixGetInfo),
            row(
              menuContext,
              'favorite',
              loved ? l10n.mosixFavorited : l10n.mosixFavorite,
              selected: loved,
            ),
            row(menuContext, 'equalizer', l10n.equalizerTitle),
            row(
              menuContext,
              'tempo',
              l10n.playbackTempoTitle,
              subtitle: playbackTempoSettingsSummary(
                l10n,
                ref.read(settingsProvider),
              ),
            ),
          ],
          [
            if ((mediaItem.album ?? '').trim().isNotEmpty)
              row(menuContext, 'album', l10n.homeGoToAlbum),
            if ((mediaItem.artist ?? '').trim().isNotEmpty)
              row(menuContext, 'artist', l10n.mosixGoToArtist),
          ],
          [
            row(
              menuContext,
              'share',
              l10n.trackMetadataShare,
              icon: CupertinoIcons.share,
              disclosure: true,
            ),
          ],
        ],
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'playlist' || 'favorite':
        await _updateCollection(context, ref, favorite: action == 'favorite');
      case 'details':
        unawaited(
          showPlayerDetailsSheet(
            context,
            colorScheme,
            metadata: metadata,
            mediaItem: mediaItem,
          ),
        );
      case 'equalizer':
        await pushPage<void>(context, (_) => const EqualizerScreen());
      case 'tempo':
        await showPlaybackTempoSheet(context);
      case 'album':
        await openPlayingAlbum(
          context,
          ref,
          mediaItem: mediaItem,
          source: mediaItem.extras?['source']?.toString() ?? '',
        );
      case 'artist':
        await openPlayingArtist(context, ref, mediaItem);
      case 'share':
        await showSongShare(
          context,
          title: mediaItem.title,
          artist: mediaItem.artist ?? '',
        );
    }
  }

  Future<void> _updateCollection(
    BuildContext context,
    WidgetRef ref, {
    required bool favorite,
  }) async {
    try {
      final provider = playerCollectionTrackProvider(mediaItem);
      if (ref.read(provider).hasError) ref.invalidate(provider);
      final track = await ref.read(provider.future);
      if (!context.mounted) return;
      if (favorite) {
        await ref.read(libraryCollectionsProvider.notifier).toggleLoved(track);
      } else {
        await showAddTrackToPlaylistSheet(context, ref, track);
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.snackbarError(context.friendlyError(error)),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Builder(
    builder: (buttonContext) => MosixPlaybackButton(
      icon: CupertinoIcons.ellipsis,
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      color: colorScheme.onSurface,
      iconSize: _actionIconSize,
      padding: _actionPadding,
      onPressed: () => _open(buttonContext, ref),
    ),
  );
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = context.isMosix
        ? Colors.white.withValues(alpha: 0.12)
        : scheme.surfaceContainerHigh.withValues(alpha: 0.72);
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Padding(padding: const EdgeInsets.all(4), child: child),
    );
  }
}

/// A round icon button over the artwork backdrop; [selected] fills it.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.selected = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (context.isMosix) {
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          selected: selected,
          child: CupertinoButton(
            minimumSize: const Size.square(36),
            padding: EdgeInsets.zero,
            borderRadius: BorderRadius.circular(18),
            color: selected
                ? Colors.white.withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: 0.12),
            onPressed: onPressed,
            child: AppIcon(
              icon,
              size: 18,
              color: selected ? Colors.black : Colors.white,
            ),
          ),
        ),
      );
    }
    return IconButton(
      tooltip: tooltip,
      isSelected: selected,
      style: IconButton.styleFrom(
        backgroundColor: selected
            ? scheme.secondaryContainer
            : scheme.surfaceContainerHighest,
        foregroundColor: selected
            ? scheme.onSecondaryContainer
            : scheme.onSurfaceVariant,
      ),
      icon: AppIcon(icon),
      onPressed: onPressed,
    );
  }
}
