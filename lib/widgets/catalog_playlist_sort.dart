import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/services/library_directory_index.dart'
    show compareNaturally;
import 'package:mosix/widgets/album_detail_header.dart';
import 'package:mosix/widgets/desktop/context_menu.dart';
import 'package:mosix/widgets/header_toolbar_actions.dart';

/// How an online playlist lists its songs. [playlist] is the order it came in.
enum CatalogPlaylistSort {
  playlist,
  titleAscending,
  titleDescending,
  artistAscending,
  artistDescending,
  albumAscending,
  albumDescending,
}

/// [tracks] as [sort] lists them; ties keep the playlist's order.
List<Track> sortCatalogPlaylist(List<Track> tracks, CatalogPlaylistSort sort) {
  if (sort == CatalogPlaylistSort.playlist || tracks.length < 2) return tracks;
  int by(String Function(Track track) text, Track a, Track b) =>
      compareNaturally(text(a).trim(), text(b).trim());
  int compare(Track a, Track b) => switch (sort) {
    CatalogPlaylistSort.playlist => 0,
    CatalogPlaylistSort.titleAscending => by((t) => t.name, a, b),
    CatalogPlaylistSort.titleDescending => by((t) => t.name, b, a),
    CatalogPlaylistSort.artistAscending => by((t) => t.artistName, a, b),
    CatalogPlaylistSort.artistDescending => by((t) => t.artistName, b, a),
    CatalogPlaylistSort.albumAscending => by((t) => t.albumName, a, b),
    CatalogPlaylistSort.albumDescending => by((t) => t.albumName, b, a),
  };
  final indexed = tracks.indexed.toList()
    ..sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, track) in indexed) track];
}

/// The sort button of a computer's playlist header.
class CatalogPlaylistSortButton extends StatelessWidget {
  const CatalogPlaylistSortButton({
    super.key,
    required this.sort,
    required this.onChanged,
  });

  final CatalogPlaylistSort sort;
  final ValueChanged<CatalogPlaylistSort> onChanged;

  @override
  Widget build(BuildContext context) => HeaderCircleButton(
    key: const ValueKey('catalog-playlist-sort'),
    icon: Icons.sort,
    tooltip: context.l10n.albumSortSongs,
    onPressed: () => showCatalogPlaylistSortMenu(context, sort, onChanged),
  );
}

/// The Sort row of a phone playlist's More menu, which opens the choices out
/// of [button], the More button itself.
ContextMenuAction catalogPlaylistSortAction(
  BuildContext button,
  CatalogPlaylistSort sort,
  ValueChanged<CatalogPlaylistSort> onChanged,
) => ContextMenuAction(
  icon: Icons.sort,
  label: button.l10n.albumSortSongs,
  kind: MenuKind.hostedValue,
  value: _label(button.l10n, sort),
  onSelected: () => showCatalogPlaylistSortMenu(button, sort, onChanged),
);

/// The choices of how an online playlist lists its songs, under [button].
Future<void> showCatalogPlaylistSortMenu(
  BuildContext button,
  CatalogPlaylistSort current,
  ValueChanged<CatalogPlaylistSort> onChanged,
) async {
  if (!button.mounted) return;
  final l10n = button.l10n;
  ContextMenuAction action(CatalogPlaylistSort sort, IconData icon) =>
      ContextMenuAction(
        icon: icon,
        label: _label(l10n, sort),
        checked: current == sort,
        onSelected: () => onChanged(sort),
      );
  await showHeaderMenu(
    button,
    choiceTitle: l10n.albumSortSongs,
    groups: [
      [action(CatalogPlaylistSort.playlist, Icons.swap_vert)],
      [
        action(CatalogPlaylistSort.titleAscending, Icons.sort_by_alpha),
        action(CatalogPlaylistSort.titleDescending, Icons.sort_by_alpha),
        action(CatalogPlaylistSort.artistAscending, Icons.person_outline),
        action(CatalogPlaylistSort.artistDescending, Icons.person_outline),
        action(CatalogPlaylistSort.albumAscending, Icons.album_outlined),
        action(CatalogPlaylistSort.albumDescending, Icons.album_outlined),
      ],
    ],
  );
}

String _label(AppLocalizations l10n, CatalogPlaylistSort sort) =>
    switch (sort) {
      CatalogPlaylistSort.playlist => l10n.playlistTrackOrder,
      CatalogPlaylistSort.titleAscending => l10n.searchSortTitleAZ,
      CatalogPlaylistSort.titleDescending => l10n.searchSortTitleZA,
      CatalogPlaylistSort.artistAscending => l10n.searchSortArtistAZ,
      CatalogPlaylistSort.artistDescending => l10n.searchSortArtistZA,
      CatalogPlaylistSort.albumAscending => l10n.libraryFilterSortAlbumAsc,
      CatalogPlaylistSort.albumDescending => l10n.libraryFilterSortAlbumDesc,
    };
