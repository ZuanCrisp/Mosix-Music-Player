import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/controllers/clickable_metadata.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/album_related_provider.dart';
import 'package:mosix/providers/library_browse_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/local_library_provider.dart';
import 'package:mosix/providers/track_provider.dart' show ArtistAlbum;
import 'package:mosix/routes/mosix_zoom_route.dart';
import 'package:mosix/screens/downloaded_album_screen.dart';
import 'package:mosix/screens/extension_collection_screens.dart'
    show ExtensionAlbumScreen;
import 'package:mosix/screens/library_artist_screen.dart';
import 'package:mosix/screens/library_mix_screen.dart';
import 'package:mosix/screens/library_tracks_folder_screen.dart';
import 'package:mosix/screens/local_album_screen.dart';
import 'package:mosix/screens/mosix_library_screen.dart'
    show LibraryBrowseArtwork;
import 'package:mosix/services/library_database.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/mosix_icons.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/artist_utils.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/provider_resource_ids.dart';
import 'package:mosix/widgets/animation_utils.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/cover_caption.dart';
import 'package:mosix/widgets/desktop/desktop_scroll_arrows.dart';
import 'package:mosix/widgets/desktop/hover_play_button.dart';
import 'package:mosix/widgets/expressive_button.dart';
import 'package:mosix/widgets/track_card.dart' show connectedRunTitleInset;

/// "More by" shelf under a catalog album's songs: the artist's other albums
/// from the album's metadata provider, read only once the shelf is built
/// near the end of the page. Nothing shows while loading, on failure, or
/// without an artist ID to read.
class CatalogAlbumRelatedShelves extends ConsumerWidget {
  const CatalogAlbumRelatedShelves({
    super.key,
    required this.albumId,
    required this.albumName,
    required this.providerId,
    required this.artistId,
    required this.artistName,
    this.extensionId,
  });

  final String albumId;
  final String albumName;

  /// The provider the album page reads from.
  final String? providerId;

  /// The album's artist IDs, comma separated as providers send them.
  final String? artistId;
  final String? artistName;

  /// The album page's own extension, which the artist page link keeps.
  final String? extensionId;

  /// The first credited artist, as the header link opens it.
  ({String id, String name})? _artist() {
    final ids = (artistId ?? '')
        .split(',')
        .map((id) => id.trim())
        .toList(growable: false);
    final id = ids.firstOrNull ?? '';
    final lower = id.toLowerCase();
    if (id.isEmpty || lower == 'unknown' || lower.endsWith(':unknown')) {
      return null;
    }
    final names = splitArtistNames(
      artistName ?? '',
      creditedArtistCount: ids.length,
    );
    final name = names.firstOrNull?.trim() ?? '';
    return name.isEmpty ? null : (id: id, name: name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = providerId?.trim() ?? '';
    final artist = _artist();
    if (provider.isEmpty || artist == null) return const _NoShelves();
    // The artist page this header opens reads the same resource, so the
    // bridge's metadata cache serves both.
    final request = CatalogArtistAlbumsRequest(
      providerId: provider,
      artistId: extensionId != null
          ? artist.id
          : stripPrefixedResourceId(artist.id),
      albumId: albumId,
      albumName: albumName,
    );
    final albums = ref
        .watch(catalogArtistAlbumsProvider(request))
        .maybeWhen(data: (value) => value, orElse: () => const <ArtistAlbum>[]);
    if (albums.isEmpty) return const _NoShelves();
    final l10n = context.l10n;
    return _ShelvesSliver(
      shelves: [
        _AlbumShelf(
          key: const ValueKey('album-more-by'),
          title: l10n.albumMoreByArtist(artist.name),
          showAllLabel: artist.name,
          onShowAll: () => navigateToArtist(
            context,
            artistName: artist.name,
            artistId: artist.id,
            extensionId: extensionId,
          ),
          items: [
            for (final album in albums)
              _ShelfItem(
                id: album.id,
                title: album.name,
                subtitle: _catalogSubtitle(context, album),
                semanticLabel: l10n.a11yOpenAlbum(album.name),
                cover: (context, size) => _CatalogCover(album: album),
                onTap: () => _openCatalogAlbum(context, album, provider),
              ),
          ],
        ),
      ],
    );
  }

  static String? _catalogSubtitle(BuildContext context, ArtistAlbum album) {
    final date = album.releaseDate.trim();
    final year = date.length >= 4 && int.tryParse(date.substring(0, 4)) != null
        ? date.substring(0, 4)
        : null;
    final type = switch (album.albumType.toLowerCase()) {
      'single' => context.l10n.releaseTypeSingle,
      'ep' => context.l10n.releaseTypeEp,
      _ => null,
    };
    final parts = [?type, ?year];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static void _openCatalogAlbum(
    BuildContext context,
    ArtistAlbum album,
    String fallbackProvider,
  ) {
    pushCardPage<void>(
      context,
      (_) => ExtensionAlbumScreen(
        extensionId: album.providerId ?? fallbackProvider,
        albumId: album.id,
        albumName: album.name,
        coverUrl: album.coverUrl,
        initialAlbumType: album.albumType,
        initialTotalTracks: album.totalTracks,
      ),
    );
  }
}

/// Shelves under a Library album's songs, all from this device: the
/// artist's other Library albums, the user's playlists holding the album's
/// songs, and other artists' albums in the album's genre. A shelf without
/// albums is left out.
class LibraryAlbumRelatedShelves extends ConsumerWidget {
  const LibraryAlbumRelatedShelves({
    super.key,
    required this.albumName,
    required this.artistName,
    required this.tracks,
    this.genres = const [],
  });

  final String albumName;

  /// The album artist, as the Library groups albums.
  final String artistName;

  /// The album's songs, as they are added to playlists.
  final List<Track> tracks;

  /// The genre tags of the album's songs; the most common one picks the
  /// genre shelf.
  final Iterable<String?> genres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final artist = artistName.trim();
    final moreBy = artist.isEmpty
        ? const <LibraryBrowseEntry>[]
        : ref
              .watch(libraryBrowseProvider(libraryArtistAlbumsRequest(artist)))
              .maybeWhen(
                data: (state) => otherLibraryAlbums(
                  state.entries,
                  albumName: albumName,
                  artist: artist,
                ),
                orElse: () => const <LibraryBrowseEntry>[],
              );
    final playlists = playlistsWithTracks(
      ref.watch(libraryCollectionsProvider.select((state) => state.playlists)),
      {for (final track in tracks) trackCollectionKey(track)},
    );
    final genre = mostCommonGenre(genres) ?? '';
    final similar = genre.isEmpty
        ? const <LibraryBrowseEntry>[]
        : ref
              .watch(
                libraryGenreAlbumsProvider(
                  LibraryGenreAlbumsRequest(
                    genre: genre,
                    albumName: albumName,
                    artist: artist,
                  ),
                ),
              )
              .maybeWhen(
                data: (value) => value,
                orElse: () => const <LibraryBrowseEntry>[],
              );
    return _ShelvesSliver(
      shelves: [
        if (moreBy.isNotEmpty)
          _AlbumShelf(
            key: const ValueKey('album-more-by'),
            title: l10n.albumMoreByArtist(artist),
            showAllLabel: artist,
            onShowAll: () => pushPage<void>(
              context,
              (_) => LibraryArtistScreen(artist: artist),
            ),
            items: [
              for (final album in moreBy)
                _libraryAlbumItem(context, album, subtitle: album.year),
            ],
          ),
        if (playlists.isNotEmpty)
          _AlbumShelf(
            key: const ValueKey('album-featured-on'),
            title: l10n.albumFeaturedOn,
            items: [
              for (final playlist in playlists)
                _ShelfItem(
                  id: playlist.id,
                  title: playlist.name,
                  subtitle: l10n.tracksCount(playlist.trackCount),
                  semanticLabel: playlist.name,
                  cover: (context, size) =>
                      _PlaylistCover(playlist: playlist, size: size),
                  onTap: () => pushCardPage<void>(
                    context,
                    (_) => LibraryTracksFolderScreen(
                      mode: LibraryTracksFolderMode.playlist,
                      playlistId: playlist.id,
                    ),
                  ),
                ),
            ],
          ),
        if (similar.isNotEmpty)
          _AlbumShelf(
            key: const ValueKey('album-you-might-also-like'),
            title: l10n.albumYouMightAlsoLike,
            items: [
              for (final album in similar)
                _libraryAlbumItem(context, album, artist: true),
            ],
          ),
      ],
    );
  }

  static _ShelfItem _libraryAlbumItem(
    BuildContext context,
    LibraryBrowseEntry album, {
    int? subtitle,
    bool artist = false,
  }) => _ShelfItem(
    id: '${album.source}:${album.key}',
    title: album.name,
    subtitle: artist ? album.artist : subtitle?.toString(),
    semanticLabel: context.l10n.a11yOpenAlbum(album.name),
    cover: (context, size) => LibraryBrowseArtwork(
      entry: album,
      cacheWidth: _decodeWidth(context, size),
    ),
    onTap: () => openLibraryAlbum(context, album),
  );
}

/// Opens a Library album as the Library's album grid does.
Future<void> openLibraryAlbum(
  BuildContext context,
  LibraryBrowseEntry album,
) async {
  await pushCardPage<void>(
    context,
    (_) => album.source == 'mixed'
        ? LibraryMixScreen.album(album: album)
        : album.source == 'local'
        ? LocalAlbumScreen(
            albumName: album.name,
            artistName: album.artist,
            coverPath: album.cover,
            loadTracks: () async => [
              for (final row
                  in await LibraryDatabase.instance
                      .getQueueLocalAlbumTracksByKey(album.key))
                LocalLibraryItem.fromJson(row),
            ],
          )
        : DownloadedAlbumScreen(
            albumName: album.name,
            artistName: album.artist,
            coverUrl: album.cover,
          ),
  );
}

int _decodeWidth(BuildContext context, double size) {
  final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
  return ((pixels + 63) ~/ 64) * 64;
}

class _NoShelves extends StatelessWidget {
  const _NoShelves();

  @override
  Widget build(BuildContext context) =>
      const SliverToBoxAdapter(child: SizedBox.shrink());
}

class _ShelfItem {
  const _ShelfItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.semanticLabel,
    required this.cover,
    required this.onTap,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String semanticLabel;
  final Widget Function(BuildContext context, double size) cover;
  final VoidCallback onTap;
}

class _ShelvesSliver extends StatelessWidget {
  const _ShelvesSliver({required this.shelves});

  final List<Widget> shelves;

  @override
  Widget build(BuildContext context) {
    if (shelves.isEmpty) return const _NoShelves();
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: shelves,
        ),
      ),
    );
  }
}

/// Cover geometry of the shelves: the artist page's album rows in Material,
/// Home's shelf covers in Mosix.
({double cover, double gap, double radius}) _geometry(BuildContext context) {
  if (!context.isMosix) {
    return (
      cover: artistAlbumTileSize(context),
      gap: 12,
      radius: context.tokens.radiusThumb,
    );
  }
  // Measured on the reference app's album page: 204pt covers 20pt apart,
  // as on its Home.
  if (isDesktopPlatform) return (cover: 204.0, gap: 20.0, radius: 10);
  return (cover: 160.0, gap: 16.0, radius: 10);
}

double _lineHeight(BuildContext context, TextStyle? style) =>
    MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) *
    (style?.height ?? 1.35);

/// A Mosix computer sets the caption's lines on their own 15pt pitch.
double _subtitleGap(BuildContext context) =>
    context.isMosix && isDesktopPlatform ? 0 : 2;

class _AlbumShelf extends StatelessWidget {
  const _AlbumShelf({
    super.key,
    required this.title,
    required this.items,
    this.onShowAll,
    this.showAllLabel,
  });

  final String title;
  final List<_ShelfItem> items;

  /// Opens the page the shelf is part of, such as the artist's.
  final VoidCallback? onShowAll;
  final String? showAllLabel;

  @override
  Widget build(BuildContext context) {
    final inset = wideListInset(context);
    final mosix = context.isMosix;
    // Headings line up with the footer and the suggestions heading; Mosix
    // covers with the heading, Material covers with the song cards' edge.
    final titleStart = inset + connectedRunTitleInset;
    final edge = mosix ? titleStart : inset + context.tokens.gapLg;
    final geometry = _geometry(context);
    final styles = _CaptionStyles.of(context);
    final hasSubtitle = items.any((item) => item.subtitle != null);
    final height =
        geometry.cover +
        coverCaptionGap(context) +
        2 * _lineHeight(context, styles.title) +
        (hasSubtitle
            ? _subtitleGap(context) + _lineHeight(context, styles.subtitle)
            : 0) +
        4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            titleStart,
            24,
            mosix ? titleStart : inset + 8,
            mosix ? 8 : 4,
          ),
          child: _ShelfHeading(
            title: title,
            onShowAll: onShowAll,
            showAllLabel: showAllLabel ?? title,
          ),
        ),
        SizedBox(
          height: height,
          child: DesktopScrollArrows(
            builder: (context, controller) => ListView.separated(
              controller: controller,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: edge),
              itemCount: items.length,
              separatorBuilder: (_, _) => SizedBox(width: geometry.gap),
              itemBuilder: (context, index) => _ShelfCard(
                key: ValueKey(items[index].id),
                item: items[index],
                size: geometry.cover,
                radius: BorderRadius.circular(geometry.radius),
                styles: styles,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CaptionStyles {
  const _CaptionStyles(this.title, this.subtitle);

  /// The artist page's album captions in Material, Home's in Mosix.
  factory _CaptionStyles.of(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mosix = context.isMosix;
    return _CaptionStyles(
      coverCaptionStyle(
        context,
        (mosix ? theme.textTheme.labelLarge : theme.textTheme.bodyMedium)
            ?.copyWith(
              color: colors.onSurface,
              // Small regular type under a cover in Mosix, as on Home.
              fontSize: mosix ? 13 : null,
              fontWeight: mosix ? FontWeight.w400 : FontWeight.w500,
            ),
      ),
      coverCaptionStyle(
        context,
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }

  final TextStyle? title;
  final TextStyle? subtitle;
}

/// The shelf's title in the page's section heading style. A link to the
/// page it belongs to is the Show all button in Material and a chevron
/// after the title in Mosix.
class _ShelfHeading extends StatelessWidget {
  const _ShelfHeading({
    required this.title,
    required this.onShowAll,
    required this.showAllLabel,
  });

  final String title;
  final VoidCallback? onShowAll;
  final String showAllLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.l10n;
    // A computer sets the heading as Home's, as the reference app does.
    final desktop = context.isMosix && isDesktopPlatform;
    final heading = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: desktop
          ? theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            )
          : theme.textTheme.titleLarge?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
    );
    final onShowAll = this.onShowAll;
    if (onShowAll == null) {
      return Semantics(header: true, child: heading);
    }
    if (!context.isMosix) {
      return Row(
        children: [
          Expanded(child: Semantics(header: true, child: heading)),
          ExpressiveButton(
            text: true,
            onPressed: onShowAll,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              l10n.searchShowAll,
              semanticsLabel: l10n.searchShowAllCategory(showAllLabel),
            ),
          ),
        ],
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        button: true,
        header: true,
        label: title,
        onTap: onShowAll,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onShowAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: desktop ? 1 : 4,
                children: [
                  Flexible(child: heading),
                  Icon(
                    mosixArrowForward,
                    size: desktop ? 16 : 17,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({
    super.key,
    required this.item,
    required this.size,
    required this.radius,
    required this.styles,
  });

  final _ShelfItem item;
  final double size;
  final BorderRadius radius;
  final _CaptionStyles styles;

  @override
  Widget build(BuildContext context) {
    final subtitle = item.subtitle;
    final body = SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: radius,
                  child: item.cover(context, size),
                ),
                DesktopCoverHover(borderRadius: radius),
              ],
            ),
          ),
          SizedBox(height: coverCaptionGap(context)),
          Flexible(
            child: Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: styles.title,
            ),
          ),
          if (subtitle != null) ...[
            SizedBox(height: _subtitleGap(context)),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: styles.subtitle,
            ),
          ],
        ],
      ),
    );
    return MosixZoomSource(
      radius: radius.topLeft.x,
      child: Semantics(
        button: true,
        label: item.semanticLabel,
        excludeSemantics: true,
        child: context.isMosix
            ? MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: item.onTap,
                  child: body,
                ),
              )
            : InkWell(onTap: item.onTap, borderRadius: radius, child: body),
      ),
    );
  }
}

class _CatalogCover extends StatelessWidget {
  const _CatalogCover({required this.album});

  final ArtistAlbum album;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: AppIcon.adaptive(
          Icons.album,
          size: 40,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
    final url = album.coverUrl;
    if (url == null || url.isEmpty) return fallback;
    return LayoutBuilder(
      builder: (context, constraints) => CachedCoverImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: _decodeWidth(context, constraints.maxWidth),
        placeholder: (context, _) => ShimmerLoading(
          child: ColoredBox(color: colors.surfaceContainerHighest),
        ),
        errorWidget: (context, _, _) => fallback,
      ),
    );
  }
}

/// A playlist's cover as the playlist picker draws it: its own picture,
/// else its first song's cover where this device can load it.
class _PlaylistCover extends ConsumerWidget {
  const _PlaylistCover({required this.playlist, required this.size});

  final UserPlaylistCollection playlist;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final cacheWidth = _decodeWidth(context, size);
    Widget fallback(BuildContext context) => ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: AppIcon.adaptive(
          Icons.queue_music,
          size: 40,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
    final custom = playlist.coverImagePath;
    if (custom != null && custom.isNotEmpty) {
      return Image.file(
        File(custom),
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, _, _) => fallback(context),
      );
    }
    final first = playlist.previewCover;
    final cover = collectionCoverIsPortable(first) || playlist.trackCount == 0
        ? first
        : ref
              .watch(
                playlistCoverProvider((
                  id: playlist.id,
                  cover: first,
                  updatedAt: null,
                )),
              )
              .maybeWhen(data: (cover) => cover, orElse: () => first);
    if (cover == null || cover.isEmpty) return fallback(context);
    return LocalOrNetworkCoverImage(
      url: cover,
      localCacheWidth: cacheWidth,
      networkCacheWidth: cacheWidth,
      placeholder: fallback,
    );
  }
}
