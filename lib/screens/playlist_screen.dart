import 'package:material_ui/material_ui.dart';
import 'package:mosix/controllers/catalog_track_selection.dart';
import 'package:mosix/controllers/track_history_snapshot.dart';
import 'package:mosix/widgets/desktop/context_menu.dart';
import 'package:mosix/widgets/device_transfer_sheet.dart';
import 'package:mosix/widgets/song_share_sheet.dart';
import 'package:mosix/widgets/album_detail_header.dart';
import 'package:mosix/widgets/header_toolbar_actions.dart';
import 'package:mosix/widgets/collection_find.dart';
import 'package:mosix/widgets/collection_header_actions.dart';
import 'package:mosix/widgets/collection_hero/collection_hero.dart';
import 'package:mosix/controllers/selection_mode_mixin.dart';
import 'package:mosix/widgets/collection_scaffold.dart';
import 'package:mosix/widgets/selection_action_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/services/platform_bridge.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/extension_provider.dart';
import 'package:mosix/utils/image_cache_utils.dart';
import 'package:mosix/utils/cover_art_utils.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/provider_resource_ids.dart';
import 'package:mosix/widgets/playlist_picker_sheet.dart';
import 'package:mosix/widgets/animation_utils.dart';
import 'package:mosix/widgets/loaded_sliver_fade_in.dart';
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/cover_stand_in.dart';
import 'package:mosix/widgets/cover_viewer.dart';
import 'package:mosix/widgets/link/link_actions.dart';
import 'package:mosix/widgets/motion_header_banner.dart';
import 'package:mosix/widgets/row_player.dart' show RowPlayerHeroes;
import 'package:mosix/widgets/track_card.dart';
import 'package:mosix/widgets/track_list_tile.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/desktop/desktop_selection.dart';
import 'package:mosix/widgets/desktop/track_list_table.dart';
import 'package:mosix/widgets/track_detail_actions.dart';
import 'package:mosix/controllers/collapsing_header_scroll_mixin.dart';
import 'package:mosix/widgets/error_card.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/collection_suggestions_section.dart';
import 'package:mosix/widgets/downloadable_cover.dart';
import 'package:mosix/theme/mosix_icons.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/mosix_artist_header.dart';
import 'package:mosix/widgets/playlist_filter_field.dart';

class PlaylistScreen extends ConsumerStatefulWidget implements WideContentPage {
  final String playlistName;
  final String? coverUrl;
  final String? headerVideoUrl;
  final List<Track> tracks;
  final String? playlistId;
  final String? metadataProviderId;
  final String? recommendedService;

  const PlaylistScreen({
    super.key,
    required this.playlistName,
    this.coverUrl,
    this.headerVideoUrl,
    required this.tracks,
    this.playlistId,
    this.metadataProviderId,
    this.recommendedService,
  });

  @override
  ConsumerState<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends ConsumerState<PlaylistScreen>
    with
        SelectionModeMixin<PlaylistScreen>,
        CollapsingHeaderScrollMixin<PlaylistScreen> {
  late final _historySnapshot = TrackHistorySnapshot(ref);
  final _backdrop = CollectionBackdrop();

  late final _selection = CatalogTrackSelection(_trackSelectionId);

  /// Find narrows the rows; the header and Play keep every song.
  final _find = CollectionTrackFind();

  /// Runs the desktop row of a song by its place in [_tracks].
  ValueChanged<int>? _activateDesktopRow;
  List<Track>? _fetchedTracks;
  bool _isLoading = false;
  String? _error;
  String? _resolvedPlaylistName;
  String? _resolvedCoverUrl;
  String? _resolvedHeaderVideoUrl;
  String _sortMode = 'playlist';
  String _filterQuery = '';

  List<Track> get _tracks => _fetchedTracks ?? widget.tracks;
  List<Track> get _displayTracks {
    final query = _filterQuery.trim().toLowerCase();
    final indexed = _tracks.indexed.where((entry) {
      if (query.isEmpty) return true;
      final track = entry.$2;
      return track.name.toLowerCase().contains(query) ||
          track.artistName.toLowerCase().contains(query) ||
          track.albumName.toLowerCase().contains(query);
    }).toList();
    int compareText(String first, String second) =>
        first.trim().toLowerCase().compareTo(second.trim().toLowerCase());
    indexed.sort((a, b) {
      final left = a.$2;
      final right = b.$2;
      final compared = switch (_sortMode) {
        'title-asc' => compareText(left.name, right.name),
        'title-desc' => compareText(right.name, left.name),
        'artist-asc' => compareText(left.artistName, right.artistName),
        'artist-desc' => compareText(right.artistName, left.artistName),
        'album-asc' => compareText(left.albumName, right.albumName),
        'album-desc' => compareText(right.albumName, left.albumName),
        _ => a.$1.compareTo(b.$1),
      };
      return compared == 0 ? a.$1.compareTo(b.$1) : compared;
    });
    return indexed.map((entry) => entry.$2).toList(growable: false);
  }

  String get _playlistName => _resolvedPlaylistName ?? widget.playlistName;
  String? get _coverUrl => _resolvedCoverUrl ?? widget.coverUrl;
  String? get _headerVideoUrl =>
      _resolvedHeaderVideoUrl ?? widget.headerVideoUrl;

  /// Playlists can legitimately contain the same track twice, so selection is
  /// keyed by position as well as id (matching the album screen).
  String _trackSelectionId(Track track, int index) => '${track.id}#$index';

<<<<<<< HEAD
  List<Track> get _selectedTracks => [
    for (var index = 0; index < _displayTracks.length; index++)
      if (selectedIds.contains(_trackSelectionId(_displayTracks[index], index)))
        _displayTracks[index],
  ];
=======
  List<Track> get _selectedTracks =>
      _selection.selectedInOrder(_tracks, selectedIds);
>>>>>>> theirs

  CollectionSelectionBarBuilder _selectionBarBuilder(
    BuildContext context,
    ColorScheme colorScheme,
    List<String> ids,
  ) {
    final selectedCount = selectedIds.length;
    final transfer = selectedTracksTransferButton(
      context,
      ref,
      _selectedTracks,
      exitSelectionMode,
    );
    final download = SelectionActionButton(
      id: SelectionActionId.download,
      icon: Icons.download_rounded,
      label: '${context.l10n.dialogDownload} ($selectedCount)',
      onPressed: selectedCount == 0 ? null : _downloadSelected,
      colorScheme: colorScheme,
    );
    return (bottomPadding) => buildSelectionBar(
      ids: ids,
      bottomPadding: bottomPadding,
      // A Mosix computer keeps the capsule at its own width.
      children: [
        if (context.isMosix && isDesktopPlatform)
          SelectionActionGrid(children: [?transfer, download])
        else ...[
          if (transfer != null) ...[
            SizedBox(width: double.infinity, child: transfer),
            const SizedBox(height: 8),
          ],
          SizedBox(width: double.infinity, child: download),
        ],
      ],
    );
  }

  Future<void> _downloadSelected() async {
    final selected = _selectedTracks;
    if (selected.isEmpty) return;
    await queueTracksSkippingDownloaded(
      context,
      ref,
      selected,
      artistNameForPicker: _playlistName,
      recommendedService: _recommendedDownloadService(),
      playlistName: _playlistName,
      forceQualityPicker: true,
      onQueued: exitSelectionMode,
    );
  }

  String? _metadataProviderId(String playlistId) {
    final providerId = resolvePreferredMetadataProviderId(
      widget.metadataProviderId,
      playlistId,
    );
    if (providerId == null) return null;
    final effective = resolveEffectiveMetadataProvider(
      providerId,
      ref.read(extensionProvider),
    );
    return effective.isEmpty ? null : effective;
  }

  String _metadataResourceId(String providerId, String playlistId) {
    return stripPrefixedResourceId(playlistId);
  }

  String? _recommendedDownloadService() {
    final explicit = widget.recommendedService;
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }

    final playlistId = widget.playlistId;
    if (playlistId != null) {
      final providerId = resolvePreferredMetadataProviderId(
        widget.metadataProviderId,
        playlistId,
      );
      if (providerId != null && providerId.isNotEmpty) {
        return providerId;
      }
    }

    final source = _tracks.firstOrNull?.source;
    if (source != null && source.isNotEmpty) {
      return source;
    }

    final trackId = _tracks.firstOrNull?.id ?? '';
    return legacyProviderIdFromResourceId(trackId);
  }

  @override
  void initState() {
    super.initState();
    _find.addListener(_findChanged);
    _fetchTracksIfNeeded();
  }

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  void _findChanged() => setState(() {});

  /// A phone's Find bar takes the header's place, over the list's start.
  void _openFind() {
    if (scrollController.hasClients) scrollController.jumpTo(0);
    _find.open();
  }

  /// The header and every song come back, from the top.
  void _closeFind() {
    if (scrollController.hasClients) scrollController.jumpTo(0);
    _find.close();
  }

  Future<void> _fetchTracksIfNeeded() async {
    if (widget.tracks.isNotEmpty || widget.playlistId == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      String playlistId = widget.playlistId!;
      late final Map<String, dynamic> result;
      final providerId = _metadataProviderId(playlistId);
      if (providerId != null) {
        result = await PlatformBridge.getProviderMetadata(
          providerId,
          'playlist',
          _metadataResourceId(providerId, playlistId),
        );
      } else {
        result = await PlatformBridge.getProviderMetadata(
          'deezer',
          'playlist',
          playlistId,
        );
      }
      if (!mounted) return;

      final playlistInfo = result['playlist_info'] as Map<String, dynamic>?;
      final owner = playlistInfo?['owner'] as Map<String, dynamic>?;
      final resolvedPlaylistName =
          (playlistInfo?['name'] ?? owner?['name'])?.toString() ??
          _playlistName;

      final trackList = result['track_list'] as List<dynamic>? ?? [];
      final tracks = trackList
          .map(
            (t) => Track.fromBackendMap(
              t as Map<String, dynamic>,
              playlistName: resolvedPlaylistName,
            ),
          )
          .toList();

      final headerVideo = playlistInfo?['header_video']?.toString();

      setState(() {
        // Like an online album: an empty list gets the card with Retry.
        if (tracks.isEmpty) _error = context.l10n.errorNoTracksFound;
        _fetchedTracks = tracks;
        _resolvedPlaylistName = resolvedPlaylistName;
        _resolvedCoverUrl = (playlistInfo?['images'] ?? owner?['images'])
            ?.toString();
        _resolvedHeaderVideoUrl =
            (headerVideo != null && headerVideo.isNotEmpty)
            ? headerVideo
            : _resolvedHeaderVideoUrl;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = context.friendlyError(e);
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.isMosix) {
      return MosixArtistSurface(
        imageSource: _coverUrl,
        neutralActions: true,
        child: Builder(builder: _buildPage),
      );
    }
    return _buildPage(context);
  }

  Widget _buildPage(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
<<<<<<< HEAD
    _selection.update(_displayTracks);
    final ids = _selection.ids;
    slideSelectIds = ids;
    pruneSelection(_selection.validIds);
=======
    _selection.update(_tracks);
    if (_find.update(
      _tracks,
      _selection.ids,
      enabled: !_isLoading && _error == null,
    )) {
      slideSelectIds = _find.ids;
      if (isSelectionMode) pruneSelection(_find.keys);
    }
    final ids = slideSelectIds;
>>>>>>> theirs
    _activateDesktopRow = null;

    return PopScope(
      canPop: !_find.isOpen,
      onPopInvokedWithResult: (didPop, _) {
        // Registered before the scaffold's, so a selection ends first.
        if (!didPop && _find.isOpen && !isSelectionMode) _closeFind();
      },
      child: DesktopListScope(
        onSelectAll: ids.isEmpty ? null : () => selectAll(ids),
        onClearSelection: isSelectionMode ? exitSelectionMode : null,
        onActivate: () {
          final anchor = selectionAnchorId;
          if (anchor == null) return;
          final index = _selection.positionsFor(_tracks)[anchor];
          if (index != null) _activateDesktopRow?.call(index);
        },
        child: CollectionScaffold(
          scrollController: scrollController,
          isSelectionMode: isSelectionMode,
          onExitSelectionMode: exitSelectionMode,
          rowsHoldPlayer: true,
          selectionBarBuilder: isSelectionMode
              ? _selectionBarBuilder(context, colorScheme, ids)
              : null,
          appBar: _find.isOpen && !isDesktopPlatform
              ? CollectionFindBar(
                  find: _find,
                  title: _playlistName,
                  onClose: _closeFind,
                )
              : _buildAppBar(context, colorScheme),
          slivers: [
            // The songs fade in once over their skeleton's place, a Material
            // phone's while they rise.
            LoadedSliverFadeIn(
              loading: _isLoading,
              sliver: RowPlayerHeroes(
                child: _buildTrackList(context, colorScheme),
              ),
            ),
            if (!_isLoading && _tracks.isNotEmpty && !_find.active)
              CollectionEndSliver(
                key: ValueKey((
                  widget.metadataProviderId,
                  widget.playlistId ?? widget.playlistName,
                )),
                builder: (context) => [
                  _buildPlaylistFooter(context, colorScheme),
                  if (!isSelectionMode)
                    CollectionSuggestionsSliver(
                      collectionKey:
                          'playlist:${widget.metadataProviderId}:'
                          '${widget.playlistId ?? widget.playlistName}',
                      tracks: _tracks,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, ColorScheme colorScheme) {
    final expandedHeight = calculateExpandedHeight(context);
    final cacheWidth = detailHeaderCoverCacheWidth(context);
    final motionUrl = _headerVideoUrl;
    final hasMotion =
        motionUrl != null &&
        motionUrl.trim().isNotEmpty &&
        Uri.tryParse(motionUrl)?.hasAuthority == true;
    final bgCacheWidth = context.isMosix
        ? cacheWidth
        : hasMotion
        ? coverCacheWidthForViewport(context)
        : metadataBackdropCacheExtent(context);
    // A Mosix computer sets this header as the album pages': the style's
    // own glyph on an empty cover, a plain song count, and Download as the
    // one bright capsule.
    final plain = isDesktopPlatform && context.isMosix;
    Widget playlistPlaceholder({double? size}) {
      return Container(
        color: colorScheme.surfaceContainerHighest,
        child: Icon(
          plain ? mosixIconFor(Icons.queue_music_rounded) : Icons.playlist_play,
          size: size ?? 80,
          color: colorScheme.onSurfaceVariant,
        ),
      );
    }

    Widget buildCover() => _coverUrl != null
        ? CachedCoverImage(
            imageUrl: highResCoverUrl(_coverUrl) ?? _coverUrl!,
            fit: BoxFit.cover,
            memCacheWidth: bgCacheWidth,
            placeholder: (_, _) => CoverStandIn([
              _coverUrl,
              widget.coverUrl,
            ], orElse: Container(color: colorScheme.surface)),
            errorWidget: (_, _, _) => Container(color: colorScheme.surface),
          )
        : playlistPlaceholder();
    final coverImage = _backdrop.resolve(context, (
      _coverUrl,
      bgCacheWidth,
      colorScheme,
      plain,
    ), buildCover);
    final tracks = _tracks;
    final actions = CollectionHeaderActions(
      tracks: tracks,
      onLoveAll: () => loveAllTracks(this.context, ref, tracks),
      downloadIcon: Icons.download_rounded,
      tonalDownload: !plain,
      onDownloadAll: () => confirmDownloadAll(
        context,
        ref,
        tracks.length,
        () => _downloadAll(context),
      ),
      addToPlaylistIcon: plain ? Icons.add : Icons.playlist_add,
      onAddToPlaylist: () => showAddTracksToPlaylistSheet(
        context,
        ref,
        tracks,
        playlistNamePrefill: _playlistName,
        preserveOccurrences: true,
      ),
    );

    return AlbumDetailHeader(
      title: _playlistName,
      immersive: context.isMosix,
      squareArtwork: !hasMotion,
      expandedHeight: expandedHeight,
      showTitleInAppBar: false,
      showTitleListenable: showTitleNotifier,
      background: hasMotion
          ? MotionHeaderBanner(videoUrl: motionUrl, fallback: coverImage)
          // A Mosix phone shows the cover across the top instead.
          : context.isMosix && !isDesktopPlatform
          ? CoverViewerTap(
              cover: highResCoverUrl(_coverUrl) ?? _coverUrl,
              title: _playlistName,
              child: coverImage,
            )
          : coverImage,
      paletteSource: _coverUrl,
      blurAndScrimBackground: !hasMotion && _coverUrl != null,
      columnNames: isDesktopPlatform && _error == null,
      hero: HeroPictureKind.cover,
      coverBuilder: hasMotion
          ? null
          : (context, coverSize) => _coverUrl != null
                ? CoverViewerTap(
                    cover: highResCoverUrl(_coverUrl) ?? _coverUrl,
                    title: _playlistName,
                    child: DownloadableCover(
                      coverUrl: highResCoverUrl(_coverUrl) ?? _coverUrl,
                      baseName: _playlistName,
                      child: CachedCoverImage(
                        imageUrl: highResCoverUrl(_coverUrl) ?? _coverUrl!,
                        fit: BoxFit.cover,
                        memCacheWidth: cacheWidth,
                        placeholder: (_, _) => CoverStandIn([
                          _coverUrl,
                          widget.coverUrl,
                        ], orElse: playlistPlaceholder(size: 48)),
                        errorWidget: (_, _, _) => playlistPlaceholder(size: 48),
                      ),
                    ),
                  )
                : playlistPlaceholder(size: 48),
      meta: HeaderLateLine(
        loading: _isLoading,
        width: 76,
        minHeight: 20,
        child: HeaderMetaRow(
          items: [
            // No "0 tracks" while the songs load or after they failed to.
            if (!_isLoading && _error == null)
              HeaderMetaItem(
                context.l10n.tracksCount(_tracks.length),
                icon: plain ? null : Icons.playlist_play,
              ),
          ],
        ),
      ),
      appBarActions: [
        if (isDesktopPlatform)
          HeaderToolbarActions(
            actions: (context, ref) => [
              ?_transferPlaylist(),
              ?linkDownloadOnDesktopAction(
                context,
                ref,
                _tracks,
                service: _recommendedDownloadService(),
                playlistName: _playlistName,
              ),
            ],
          )
        else
          // Share stays a button; the playlist's other actions share More.
          Consumer(
            builder: (toolbar, ref, _) {
              final onDesktop = linkDownloadOnDesktopAction(
                toolbar,
                ref,
                _tracks,
                service: _recommendedDownloadService(),
                playlistName: _playlistName,
              );
              return HeaderShareMore(
                onShare: tracks.isEmpty ? null : () => _sharePlaylist(toolbar),
                onMore: (button) => actions.showMore(
                  button,
                  this.ref,
                  subject: MenuSubject(
                    title: _playlistName,
                    note: context.l10n.tracksCount(_tracks.length),
                    art: widget.coverUrl ?? _tracks.firstOrNull?.coverUrl,
                    icon: Icons.queue_music,
                  ),
                  onShare: tracks.isEmpty ? null : () => _sharePlaylist(button),
                  find: _findable
                      ? collectionFindAction(context, _openFind)
                      : null,
                  otherActions: () => [?onDesktop, ?_transferPlaylist()],
                ),
              );
            },
          ),
      ],
<<<<<<< HEAD
      actions: CollectionHeaderActions(
        tracks: _tracks,
        onLoveAll: () => loveAllTracks(this.context, ref, _tracks),
        downloadIcon: Icons.download_rounded,
        tonalDownload: !plain,
        onDownloadAll: () => confirmDownloadAllDialog(
          context,
          _tracks.length,
          () => _downloadAll(context),
        ),
        addToPlaylistIcon: plain ? Icons.add : Icons.playlist_add,
        onAddToPlaylist: () => showAddTracksToPlaylistSheet(
          context,
          ref,
          _tracks,
          playlistNamePrefill: widget.playlistName,
          preserveOccurrences: true,
        ),
        trailing: _buildSortButton(context),
      ),
    );
  }

  Widget _buildSortButton(BuildContext context) => HeaderCircleButton(
    icon: Icons.sort,
    tooltip: context.l10n.playlistSortAndFilter,
    onPressed: _tracks.length < 2 ? null : () => _showSortOptions(context),
  );

  Future<void> _showSortOptions(BuildContext context) async {
    var temporaryFilter = _filterQuery;
    final options = <(String, String)>[
      ('playlist', context.l10n.playlistTrackOrder),
      ('title-asc', context.l10n.searchSortTitleAZ),
      ('title-desc', context.l10n.searchSortTitleZA),
      ('artist-asc', context.l10n.searchSortArtistAZ),
      ('artist-desc', context.l10n.searchSortArtistZA),
      ('album-asc', context.l10n.libraryFilterSortAlbumAsc),
      ('album-desc', context.l10n.libraryFilterSortAlbumDesc),
    ];
    await showAppBottomSheet<void>(
      context: context,
      title: context.l10n.playlistSortAndFilter,
      builder: (sheetContext) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: PlaylistFilterField(
                initialValue: temporaryFilter,
                onChanged: (value) => temporaryFilter = value,
              ),
            ),
            for (final (mode, label) in options)
              ListTile(
                title: Text(label),
                trailing: _sortMode == mode ? const Icon(Icons.check) : null,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (!mounted) return;
                  exitSelectionMode();
                  setState(() {
                    _sortMode = mode;
                    _filterQuery = temporaryFilter;
                  });
                },
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    if (!mounted) return;
                    exitSelectionMode();
                    setState(() => _filterQuery = temporaryFilter);
                  },
                  child: Text(context.l10n.libraryFilterApply),
                ),
              ),
            ),
          ],
        ),
      ),
=======
      toolbarSearch: isDesktopPlatform && _findable
          ? CollectionFindField(find: _find, title: _playlistName)
          : null,
      actions: actions,
>>>>>>> theirs
    );
  }

  /// Whether the loaded songs are enough to look one up.
  bool get _findable => !_isLoading && _error == null && _tracks.length > 1;

  ContextMenuAction?
  _transferPlaylist() => collectionDeviceTransferAction(context, ref, _tracks, (
    title: _playlistName,
    id: 'catalog-playlist:${widget.metadataProviderId}:${widget.playlistId ?? _playlistName}',
  ));

  void _sharePlaylist(BuildContext button) =>
      sharePlaylist(button, name: _playlistName, tracks: _tracks);

  Widget _buildPlaylistFooter(BuildContext context, ColorScheme colorScheme) =>
      buildTrackListFooter(
        context,
        colorScheme,
        _tracks,
        excludeEpochReleaseDate: true,
      );

  Widget _buildTrackList(BuildContext context, ColorScheme colorScheme) {
    if (_isLoading) {
      // The skeleton rows carry the list's own inset.
      return const SliverToBoxAdapter(child: TrackListSkeleton(itemCount: 8));
    }

    if (_error != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ErrorCard(
            title: _error == context.l10n.errorNoTracksFound
                ? null
                : context.l10n.collectionPlaylistLoadError,
            error: _error!,
            colorScheme: colorScheme,
            onRetry: _fetchTracksIfNeeded,
          ),
        ),
      );
    }

<<<<<<< HEAD
    final tracks = _displayTracks;
    if (tracks.isEmpty) {
=======
    if (_tracks.isEmpty && materialRefreshedLayout(context)) {
      return SliverToBoxAdapter(
        child: EmptyState(
          icon: Icons.queue_music,
          title: context.l10n.errorNoTracksFound,
        ),
      );
    }
    if (_tracks.isEmpty) {
>>>>>>> theirs
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              context.l10n.errorNoTracksFound,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }

    final ids = _selection.ids;
    // Found songs play on through the whole list from their own place.
    final findRows = _find.rows;
    if (findRows != null && findRows.isEmpty) {
      return const CollectionFindNoMatch();
    }
    final shown = findRows?.length ?? tracks.length;
    int whole(int index) => findRows?[index] ?? index;
    final history = _historySnapshot.pagedHistoryFor(tracks);
    if (isDesktopPlatform) {
      void activate(int index) => TrackListTile.activate(
        context,
        ref,
        tracks[index],
        isInHistory: ref.read(history(index)),
        queue: tracks,
        queueIndex: index,
        onDownload: ({bool forceQualityPicker = false}) => _downloadTrack(
          context,
          tracks[index],
          playlistPosition: index + 1,
          forceQualityPicker: forceQualityPicker,
        ),
      );
      _activateDesktopRow = activate;
      return TrackListTable(
        tracks: _find.tracks,
        ids: slideSelectIds,
        historyForRow: history,
        sourceIndexes: findRows,
        historyAnchorId: selectionAnchorId,
        selectedIds: selectedIds,
        onSelect: applyDesktopClick,
        onActivate: (index) => activate(whole(index)),
        showArtwork: true,
        showAlbum: true,
        showQuality: _find.showQuality,
      );
    }
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        // Under the find bar the rows have the page to themselves.
        horizontal: _find.isOpen
            ? wideListInset(context)
            : collectionListInset(context),
      ).copyWith(top: _find.isOpen ? 0 : collectionSongsTopGap(context)),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, row) {
          final index = whole(row);
          final track = tracks[index];
          final selectionId = ids[index];
          // Material joins the rows into one connected list.
          return TrackCardSegment.at(
            key: ValueKey(selectionId),
            index: row,
            count: shown,
            child: slideSelectRow(
              selectionId,
              StaggeredListItem(
                index: row,
                // Found rows show at once, without the reveal.
                animate: !_find.active,
                child: TrackListTile(
                  track: track,
                  history: history(index),
                  queue: tracks,
                  queueIndex: index,
                  isSelectionMode: isSelectionMode,
                  isSelected: selectedIds.contains(selectionId),
                  onToggleSelection: () => toggleSelection(selectionId),
                  onEnterSelectionMode: () => holdToSelect(selectionId),
                  onDownload: ({bool forceQualityPicker = false}) =>
                      _downloadTrack(
                        context,
                        track,
                        playlistPosition: index + 1,
                        forceQualityPicker: forceQualityPicker,
                      ),
                  leadingArtwork: true,
                  leadingWidth: 48,
                  leading: DownloadableCover(
                    coverUrl: track.coverUrl,
                    baseName: '${track.artistName} - ${track.name}',
                    enabled: !isSelectionMode && track.coverUrl != null,
                    child: LocalOrNetworkCoverImage(
                      url: track.coverUrl ?? '',
                      width: 48,
                      height: 48,
                      borderRadius: BorderRadius.circular(8),
                      placeholder: (_) => const TrackCoverPlaceholder(size: 48),
                    ),
                  ),
                ),
              ),
            ),
          );
        }, childCount: shown),
      ),
    );
  }

  void _downloadTrack(
    BuildContext context,
    Track track, {
    int? playlistPosition,
    bool forceQualityPicker = false,
  }) {
    downloadSingleTrack(
      context,
      ref,
      track,
      recommendedService: _recommendedDownloadService(),
      playlistName: _playlistName,
      playlistPosition: playlistPosition,
      forceQualityPicker: forceQualityPicker,
    );
  }

  Future<void> _downloadAll(BuildContext context) async {
    await queueTracksSkippingDownloaded(
      context,
      ref,
      _tracks,
      artistNameForPicker: _playlistName,
      recommendedService: _recommendedDownloadService(),
      playlistName: _playlistName,
    );
  }
}
