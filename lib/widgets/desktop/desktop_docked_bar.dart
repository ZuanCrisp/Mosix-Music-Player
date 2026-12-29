part of 'desktop_player_bar.dart';

// Mosix's own player bar for a wide window. It lives in a file of its own so
// upstream changes to the floating capsule never conflict with it.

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
                  mode: PlayerPlaybackMode.shuffle,
                  enabled: loaded,
                ),
              ),
              const SizedBox(width: 10),
              _DockedTransport(enabled: loaded),
              const SizedBox(width: 10),
              _KindStepButton(
                next: true,
                enabled: loaded,
                song: _MosixModeButton(
                  mode: PlayerPlaybackMode.repeat,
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
            child: _DockedSeekRow(mediaItem: mediaItem),
          ),
        ),
      ],
    );
    final trailing = _DockedTrailing(enabled: loaded);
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
  Widget build(BuildContext context, WidgetRef ref) => PlayerItemLoved(
    item: mediaItem,
    builder: (context, loved) {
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
    },
  );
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
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    IconData glyph(AsyncValue<double> state) => switch (state.value) {
      null => CupertinoIcons.speaker_2_fill,
      <= 0 => CupertinoIcons.speaker_slash_fill,
      < 0.34 => CupertinoIcons.speaker_1_fill,
      < 0.67 => CupertinoIcons.speaker_2_fill,
      _ => CupertinoIcons.speaker_3_fill,
    };
    // A paired device that plays in this computer's place has its own level.
    final remote = ref.watch(
      desktopVolumeProvider.select((volume) => volume.remote != null),
    );
    final icon = ref.watch(
      remote
          ? activeRemoteVolumeProvider.select(glyph)
          : systemVolumeProvider.select(glyph),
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

/// The docked bar's previous, play and next, with play on a solid disc.
class _DockedTransport extends ConsumerWidget {
  const _DockedTransport({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = Theme.of(context).colorScheme.onSurface;
    final transport = _watchTransport(context, ref, enabled: enabled);
    final skip = transport.skip;
    Widget step({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) => MosixPlaybackButton(
      icon: icon,
      tooltip: tooltip,
      color: color,
      iconSize: 20.5,
      padding: const EdgeInsets.symmetric(horizontal: 4.75, vertical: 5.75),
      pointerPress: true,
      pressDiameter: 31,
      onPressed: onPressed,
    );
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
          step(
            icon: skip != null
                ? SkipSecondsIcon.cupertinoGlyph(skip.back, forward: false)
                : CupertinoIcons.backward_fill,
            tooltip: transport.previousTooltip,
            onPressed: transport.onPrevious,
          ),
          const SizedBox(width: 8),
          _DockedPlayButton(
            playing: transport.playing,
            loading: transport.loading,
            tooltip: transport.playTooltip,
            onPressed: transport.onPlayPause,
          ),
          const SizedBox(width: 8),
          step(
            icon: skip != null
                ? SkipSecondsIcon.cupertinoGlyph(skip.forward, forward: true)
                : CupertinoIcons.forward_fill,
            tooltip: transport.nextTooltip,
            onPressed: transport.onNext,
          ),
        ],
      ),
    );
  }
}

/// Elapsed time, seek bar and length. Only the times follow the position, so
/// the rest of the bar does not rebuild every tick.
class _DockedSeekRow extends StatelessWidget {
  const _DockedSeekRow({required this.mediaItem});

  final MediaItem? mediaItem;

  @override
  Widget build(BuildContext context) {
    final item = mediaItem;
    final colorScheme = Theme.of(context).colorScheme;
    final kind = mediaKindOf(item);
    // A station has no length to seek in.
    if (kind.isLive) {
      return Center(child: PlayerLiveMark(color: colorScheme.onSurfaceVariant));
    }
    final clock = kind.isSpoken ? formatPlayerClock : formatClock;
    final duration = item?.duration ?? Duration.zero;
    final timeStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Time runs left to right in right-to-left layouts too.
    return RepaintBoundary(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            Consumer(
              builder: (context, ref, _) {
                final position = item == null
                    ? Duration.zero
                    : TickerMode.valuesOf(context).enabled
                    ? ref.watch(playbackPositionProvider)
                    : ref.read(playbackPositionProvider);
                return Text(
                  clock(position.inSeconds.clamp(0, duration.inSeconds)),
                  style: timeStyle,
                );
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: colorScheme.onSurface.withValues(
                    alpha: 0.85,
                  ),
                  inactiveTrackColor: colorScheme.onSurface.withValues(
                    alpha: 0.16,
                  ),
                  thumbColor: colorScheme.primary,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 12,
                  ),
                ),
                child: playerSeekSlider(mediaId: item?.id, duration: duration),
              ),
            ),
            const SizedBox(width: 8),
            Text(clock(duration.inSeconds), style: timeStyle),
          ],
        ),
      ),
    );
  }
}

/// The docked bar's trailing controls: lyrics, Up Next, phones, downloads,
/// Cast or AirPlay, volume, the mini player, Now Playing and dismiss.
class _DockedTrailing extends ConsumerWidget {
  const _DockedTrailing({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final kind = ref.watch(playerMediaKindProvider);
    final airPlay = ref.watch(desktopAirPlayPlayerProvider);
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
              kind: kind,
              enabled: enabled,
            ),
          ),
        ),
        const DesktopLinkDevicesButton(),
        const DesktopDownloadsButton(),
        const DesktopCastButton(),
        if (airPlay != null) DesktopAirPlayButton(playerId: airPlay),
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
}
