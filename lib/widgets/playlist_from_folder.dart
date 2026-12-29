import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/widgets/add_library_folder.dart';
import 'package:mosix/widgets/app_snack_bar.dart';

/// Asks for a music folder, adds it to the Library and builds a playlist,
/// named after the folder, from the songs in it.
Future<void> createPlaylistFromFolder(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final folder = await addLibraryFolder(context, ref);
    if (folder == null || !context.mounted) return;

    final prefix = folder.path
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+$'), '');
    final tracks = <Track>[];
    const pageSize = 500;
    for (var offset = 0; ; offset += pageSize) {
      final page = await LibraryDatabase.instance.getPage(
        limit: pageSize,
        offset: offset,
      );
      for (final row in page) {
        final item = LocalLibraryItem.fromJson(row);
        final path = item.filePath.replaceAll('\\', '/');
        if (path == prefix || path.startsWith('$prefix/')) {
          tracks.add(UnifiedLibraryItem.fromLocalLibrary(item).toTrack());
        }
      }
      if (page.length < pageSize) break;
    }
    if (!context.mounted) return;
    if (tracks.isEmpty) {
      showAppSnackBar(
        context,
        content: Text(context.l10n.libraryAutoPlaylistEmpty),
      );
      return;
    }

    final collections = ref.read(libraryCollectionsProvider.notifier);
    final name = playlistNameForFolder(
      folder.displayName.trim().isEmpty ? folder.path : folder.displayName,
    );
    final playlistId = await collections.createPlaylist(name);
    final result = await collections.addTracksToPlaylist(playlistId, tracks);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      content: Text(
        context.l10n.libraryAutoPlaylistCreated(name, result.addedCount),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      content: Text(
        context.l10n.snackbarFolderPickerFailed(context.friendlyError(error)),
      ),
    );
  }
}

/// The last folder of [path], as a playlist name: `LaguKeren` for
/// `/storage/emulated/0/Music/LaguKeren`, and for a storage access tree such
/// as `content://…/tree/primary%3AMusic%2FLaguKeren` or `primary:Music/LaguKeren`.
@visibleForTesting
String playlistNameForFolder(String path) {
  var value = path.trim();
  try {
    value = Uri.decodeComponent(value);
  } catch (_) {}
  value = value.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
  final slash = value.lastIndexOf('/');
  if (slash >= 0) value = value.substring(slash + 1);
  final colon = value.lastIndexOf(':');
  if (colon >= 0) value = value.substring(colon + 1);
  value = value.trim();
  return value.isEmpty ? path.trim() : value;
}
