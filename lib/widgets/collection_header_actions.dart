import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/collection_track_files_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/services/playable_media.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/album_detail_header.dart';
import 'package:mosix/widgets/collection_hero/hero_buttons.dart';
import 'package:mosix/widgets/collection_hero/hero_scope.dart';
import 'package:mosix/widgets/collection_queue_actions.dart';
import 'package:mosix/widgets/desktop/context_menu.dart';
import 'package:mosix/widgets/expressive_button_group.dart';
import 'package:mosix/widgets/header_toolbar_actions.dart';

/// A selection, a scroll or the More menu can rebuild the same header.
/// Recheck its immutable track list only when the loved songs change.
final _allLoved = Provider.autoDispose.family<bool, List<Track>>((ref, tracks) {
  if (tracks.isEmpty) return false;
  ref.watch(libraryCollectionsProvider.select((state) => state.loved));
  return tracks.every(ref.read(libraryCollectionsProvider).isLoved);
});

/// Love all, download all and add to playlist buttons of a track collection
/// header, laid out for desktop, Mosix or Material. All three are disabled
/// while [tracks] is empty.
class CollectionHeaderActions extends StatelessWidget {
  const CollectionHeaderActions({
    super.key,
    required this.tracks,
    required this.onLoveAll,
    required this.downloadIcon,
    required this.onDownloadAll,
    required this.addToPlaylistIcon,
    required this.onAddToPlaylist,
    this.tonalDownload = false,
    this.trailing,
  });

  final List<Track> tracks;
  final VoidCallback onLoveAll;

  /// The Material download glyph; Mosix uses its filled arrow.
  final IconData downloadIcon;

  /// Hands back the future of its question or picker, which the menu holds.
  final Future<void> Function() onDownloadAll;
  final bool tonalDownload;
  final IconData addToPlaylistIcon;
  final VoidCallback onAddToPlaylist;

<<<<<<< HEAD
  /// An extra circular button after add to playlist, such as sort and filter.
  final Widget? trailing;
=======
  /// The phone menu uses the header's actions, including confirmation and
  /// playlist-specific options. Queue actions require a playable file. With
  /// [shareAsks] the ways to share are the menu's next page.
  Future<void> showMore(
    BuildContext button,
    WidgetRef ref, {
    required VoidCallback? onShare,
    bool shareAsks = false,
    required List<ContextMenuAction> Function() otherActions,
    ContextMenuAction? find,
    MenuSubject? subject,
  }) async {
    final page = ref.context;
    final enabled = tracks.isNotEmpty;
    final media = enabled && ref.read(playerUiEnabledProvider)
        ? await resolveCollectionTrackFiles(
            ref.read(playbackProvider.notifier),
            tracks,
          ).catchError((Object _) => <PlayableMedia>[])
        : const <PlayableMedia>[];
    if (!page.mounted || !button.mounted) return;
    final l10n = page.l10n;
    final allLoved = ref.read(_allLoved(tracks));
    await showHeaderMenu(
      button,
      subject: subject,
      quickActions: [
        ContextMenuAction(
          icon: downloadIcon,
          label: l10n.dialogDownload,
          kind: MenuKind.download,
          hosted: true,
          onSelected: enabled ? onDownloadAll : null,
        ),
        ContextMenuAction(
          icon: allLoved ? Icons.favorite : Icons.favorite_border,
          label: allLoved ? l10n.mosixFavorited : l10n.mosixFavorite,
          kind: MenuKind.love,
          checked: allLoved,
          onSelected: enabled ? onLoveAll : null,
        ),
        ContextMenuAction(
          icon: Icons.ios_share,
          label: l10n.trackMetadataShare,
          kind: MenuKind.share,
          hosted: shareAsks,
          onSelected: onShare,
        ),
      ],
      groups: [
        [
          ?find,
          ContextMenuAction(
            icon: Icons.playlist_add,
            label: l10n.collectionAddToPlaylist,
            kind: MenuKind.addToPlaylist,
            onSelected: enabled ? onAddToPlaylist : null,
          ),
        ],
        if (media.isNotEmpty)
          queuePlacementActions(l10n, ({required playNext}) async {
            if (page.mounted) {
              await ref
                  .read(musicPlayerControllerProvider)
                  .enqueueMedia(media, playNext: playNext);
            }
          }),
        otherActions(),
      ],
    );
  }
>>>>>>> theirs

  @override
  Widget build(BuildContext context) {
    final enabled = tracks.isNotEmpty;
    final mosix = context.isMosix;
    final place = HeroScope.placeOf(context);
    if (place == HeroPlace.corner) {
      return HeroMainButton(
        icon: downloadIcon,
        label: context.l10n.downloadAllCount(tracks.length),
        onPressed: enabled ? onDownloadAll : null,
      );
    }
    final love = Consumer(
      builder: (context, ref, _) {
        final allLoved = ref.watch(_allLoved(tracks));
        if (place == HeroPlace.row) {
          return HeroRowButton(
            icon: allLoved ? Icons.favorite : Icons.favorite_border,
            selected: allLoved,
            iconColor: allLoved ? Theme.of(context).colorScheme.error : null,
            label: allLoved
                ? context.l10n.trackOptionRemoveFromLoved
                : context.l10n.tooltipLoveAll,
            onPressed: enabled ? onLoveAll : null,
          );
        }
        return HeaderCircleButton(
          icon: allLoved ? Icons.favorite : Icons.favorite_border,
          selected: allLoved,
          tonal: true,
          iconColor: allLoved ? Theme.of(context).colorScheme.error : null,
          tooltip: allLoved
              ? context.l10n.trackOptionRemoveFromLoved
              : context.l10n.tooltipLoveAll,
          onPressed: enabled ? onLoveAll : null,
        );
      },
    );
    if (place == HeroPlace.row) {
      return HeroActionRow(
        children: [
          HeroRowButton(
            icon: addToPlaylistIcon,
            label: context.l10n.tooltipAddToPlaylist,
            onPressed: enabled ? onAddToPlaylist : null,
          ),
          love,
        ],
      );
    }
    final download = HeaderFilledButton(
      icon: mosix ? CupertinoIcons.arrow_down_circle_fill : downloadIcon,
      tonal: tonalDownload,
      label: mosix
          ? context.l10n.dialogDownload
          : context.l10n.downloadAllCount(tracks.length),
      onPressed: enabled ? onDownloadAll : null,
    );
    final addToPlaylist = HeaderCircleButton(
      icon: addToPlaylistIcon,
      tonal: true,
      tooltip: context.l10n.tooltipAddToPlaylist,
      onPressed: enabled ? onAddToPlaylist : null,
    );
    if (isDesktopPlatform) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: mosix ? 12 : 10,
<<<<<<< HEAD
        children: [love, download, addToPlaylist, ?trailing],
=======
        // A narrow Material header shortens the download label rather than
        // pushing the last button out.
        children: [
          love,
          mosix ? download : Flexible(child: download),
          addToPlaylist,
        ],
>>>>>>> theirs
      );
    }
    if (mosix) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          love,
          const SizedBox(width: 16),
          Flexible(child: SizedBox(width: 172, child: download)),
          const SizedBox(width: 16),
          addToPlaylist,
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      );
    }
    return ExpressiveButtonGroup(
      flexible: const {1},
      children: [love, download, addToPlaylist, ?trailing],
    );
  }
}
