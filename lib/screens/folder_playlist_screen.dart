import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/folder_playlists_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/services/folder_playlists.dart';
import 'package:mosix/services/playable_media.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/collection_scaffold.dart';
import 'package:mosix/widgets/error_card.dart';
import 'package:mosix/widgets/track_card.dart';
import 'package:mosix/widgets/app_snack_bar.dart';

class FolderPlaylistScreen extends ConsumerStatefulWidget {
  const FolderPlaylistScreen({super.key, required this.playlist});
  final FolderPlaylist playlist;

  @override
  ConsumerState<FolderPlaylistScreen> createState() =>
      _FolderPlaylistScreenState();
}

class _FolderPlaylistScreenState extends ConsumerState<FolderPlaylistScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.playlist;
    final contents = ref.watch(
      folderPlaylistContentsProvider((
        sourceId: file.source.id,
        relativePath: file.relativePath,
      )),
    );
    final tracks = contents.value?.tracks ?? const <PlayableMedia>[];
    Future<void> play(int index) async {
      try {
        await ref
            .read(playbackProvider.notifier)
            .playMediaQueue(
              tracks,
              startIndex: index,
              externalPath: tracks[index].source,
            );
      } catch (error) {
        if (context.mounted) {
          showAppSnackBar(context, content: Text(error.toString()));
        }
      }
    }

    return CollectionScaffold(
      scrollController: _scroll,
      isSelectionMode: false,
      onExitSelectionMode: () {},
      appBar: AppSliverHeader.page(
        title: file.name,
        actions: [
          AppIconButton(
            icon: const Icon(Icons.play_arrow_rounded),
            tooltip: context.l10n.tooltipPlay,
            onPressed: tracks.isEmpty ? null : () => play(0),
          ),
        ],
      ),
      slivers: [
        if (contents.isLoading)
          const SliverToBoxAdapter(child: Center(child: AppLoadingIndicator()))
        else if (contents.hasError)
          SliverToBoxAdapter(
            child: ErrorCard(
              error: context.l10n.folderPlaylistReadFailed,
              colorScheme: Theme.of(context).colorScheme,
              onRetry: () => ref.invalidate(folderPlaylistsProvider),
            ),
          )
        else if (contents.value case final data?)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                [
                  context.l10n.tracksCount(tracks.length),
                  if (data.missing > 0)
                    context.l10n.folderPlaylistMissing(data.missing),
                  if (data.ambiguous > 0)
                    context.l10n.folderPlaylistAmbiguous(data.ambiguous),
                ].join(' · '),
              ),
            ),
          ),
        SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (context, index) {
            final track = tracks[index];
            return TrackCardSegment.at(
              index: index,
              count: tracks.length,
              child: TrackCard(
                leading: Text('${index + 1}'),
                title: track.title,
                subtitle: Text(track.artist),
                style: collectionTrackCardStyle(context),
                onTap: () => play(index),
              ),
            );
          },
        ),
      ],
    );
  }
}
