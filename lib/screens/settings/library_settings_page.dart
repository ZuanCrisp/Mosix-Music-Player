import 'package:material_ui/material_ui.dart';
import 'package:mosix/widgets/app_alert_dialog.dart';
import 'package:mosix/widgets/app_switch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
<<<<<<< HEAD
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
=======
import 'package:intl/intl.dart' show DateFormat;
>>>>>>> theirs
import 'package:mosix/controllers/library_re_enrich_all.dart';
import 'package:mosix/controllers/track_redownload.dart';
import 'package:mosix/models/library_database_models.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/library_artist_grouping.dart';
import 'package:mosix/models/library_scan_failure.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/models/album_track_time.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/download_history_provider.dart';
import 'package:mosix/providers/library_album_artwork_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/local_library_provider.dart';
import 'package:mosix/services/library_database.dart';
import 'package:mosix/services/link/link_source_names.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/nav_bar_inset.dart';
import 'package:mosix/widgets/add_library_folder.dart';
import 'package:mosix/widgets/duplicate_review_sheet.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/settings_form.dart';
import 'package:mosix/widgets/settings_form_choice.dart';
import 'package:mosix/widgets/settings_choice_item.dart';
import 'package:mosix/widgets/settings_group.dart';
import 'package:mosix/widgets/settings_page_frame.dart';
import 'package:mosix/widgets/settings_part_scope.dart';
import 'package:mosix/widgets/settings_reveal_group.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_progress_indicator.dart';
import 'package:mosix/widgets/app_snack_bar.dart';
import 'package:mosix/utils/reveal_in_file_manager.dart';
import 'package:mosix/widgets/desktop/reveal_action.dart';
import 'package:mosix/widgets/expressive_button.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/paged_sheet.dart';
import 'package:mosix/widgets/queue_swipe.dart';

part 'library_settings_page_widgets.dart';

class LibrarySettingsPage extends ConsumerStatefulWidget {
  const LibrarySettingsPage({super.key});

  @override
  ConsumerState<LibrarySettingsPage> createState() =>
      _LibrarySettingsPageState();
}

class _LibrarySettingsPageState extends ConsumerState<LibrarySettingsPage> {
  bool _isCleaningMissingFiles = false;
  bool _isFindingMovedDownloads = false;
  bool _isLoadingReEnrich = false;

<<<<<<< HEAD
  String _getDisplayPath(String path) {
    if (!path.startsWith('content://')) return path;
    try {
      final uri = Uri.parse(path);
      final treePath = uri.pathSegments.last;
      final decoded = Uri.decodeComponent(treePath);
      if (decoded.startsWith('primary:')) {
        return '/storage/emulated/0/${decoded.substring('primary:'.length)}';
      }
      return decoded;
    } catch (_) {
      return path;
    }
  }

  @override
  void initState() {
    super.initState();
    _initDeviceInfo();
  }

  Future<void> _initDeviceInfo() async {
    if (Platform.isAndroid) {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      final sdkVersion = androidInfo.version.sdkInt;

      if (mounted) {
        setState(() {
          _androidSdkVersion = sdkVersion;
          _hasStoragePermission = sdkVersion >= 29 ? true : false;
        });
        if (sdkVersion < 29) {
          final hasPermission = await Permission.storage.isGranted;
          if (mounted) {
            setState(() => _hasStoragePermission = hasPermission);
          }
        }
      }
    } else if (Platform.isIOS) {
      setState(() => _hasStoragePermission = true);
    } else {
      setState(() => _hasStoragePermission = true);
    }
  }

  Future<bool> _requestStoragePermission() async {
    if (!Platform.isAndroid) return true;
    if (_androidSdkVersion >= 29) return true;

    final status = await Permission.storage.request();

    if (status.isGranted) {
      setState(() => _hasStoragePermission = true);
      return true;
    } else if (status.isPermanentlyDenied && mounted) {
      final shouldOpen = await showAppConfirmDialog(
        context,
        title: context.l10n.libraryStorageAccessRequired,
        message: context.l10n.libraryStorageAccessMessage,
        confirmLabel: context.l10n.setupOpenSettings,
        confirmIsDefault: true,
      );
      if (shouldOpen) await openAppSettings();
    }
    return false;
  }

  Future<void> _pickLibraryFolder() async {
    if (Platform.isAndroid && _androidSdkVersion >= 29) {
      // Use SAF tree picker - no MANAGE_EXTERNAL_STORAGE needed
      final result = await PlatformBridge.pickSafTree();
      if (result != null) {
        final treeUri = result['tree_uri'] as String? ?? '';
        if (treeUri.isNotEmpty) {
          final source = await ref
              .read(localLibraryProvider.notifier)
              .addSource(
                path: treeUri,
                displayName:
                    result['display_name'] as String? ??
                    _getDisplayPath(treeUri),
                volumeId: result['volume_id'] as String?,
                isRemovable: result['is_removable'] == true,
              );
          await ref
              .read(localLibraryProvider.notifier)
              .startSourceScan(source.id);
        }
      }
    } else {
      // Older Android needs storage permission; iOS chooses internal or Files.
      if (!_hasStoragePermission) {
        final granted = await _requestStoragePermission();
        if (!granted) return;
      }
      if (Platform.isIOS) {
        if (!mounted) return;
        IosPickedDirectory? picked;
        try {
          picked = await showIosLibraryFolderSheet(context);
        } catch (e) {
          if (mounted) {
            showAppSnackBar(
              context,
              content: Text(
                context.l10n.snackbarFolderPickerFailed(
                  context.friendlyError(e),
                ),
              ),
            );
          }
          return;
        }
        if (picked != null && mounted) {
          final library = ref.read(localLibraryProvider.notifier);
          final source = await library.addSource(
            path: picked.path,
            displayName: picked.bookmark.isEmpty
                ? context.l10n.setupAppDocumentsFolder
                : picked.path,
            bookmark: picked.bookmark,
          );
          await library.startSourceScan(source.id);
        }
        return;
      }
      String? result;
      try {
        result = Platform.isAndroid
            // Android 9 and older scan by path; pickDirectory gives a tree URI.
            // ignore: deprecated_member_use
            ? await FilePicker.getDirectoryPath()
            : await pickDesktopDirectoryPath();
      } catch (e) {
        // Linux reaches the picker through the desktop portal, which a
        // session may not run.
        if (mounted) {
          showAppSnackBar(
            context,
            content: Text(
              context.l10n.snackbarFolderPickerFailed(context.friendlyError(e)),
            ),
          );
        }
        return;
      }
      if (result != null) {
        final source = await ref
            .read(localLibraryProvider.notifier)
            .addSource(path: result, displayName: result);
        await ref
            .read(localLibraryProvider.notifier)
            .startSourceScan(source.id);
      }
    }
  }

  Future<void> _createPlaylistFromFolder() async {
    if (!mounted) return;
    String? folderPath;
    String? bookmark;
    String? volumeId;
    var isRemovable = false;
    var displayName = '';

    try {
      if (Platform.isAndroid && _androidSdkVersion >= 29) {
        final result = await PlatformBridge.pickSafTree();
        if (result == null) return;
        folderPath = result['tree_uri'] as String?;
        displayName = result['display_name'] as String? ?? '';
        volumeId = result['volume_id'] as String?;
        isRemovable = result['is_removable'] == true;
      } else if (Platform.isIOS) {
        final picked = await showIosLibraryFolderSheet(context);
        if (picked == null) return;
        folderPath = picked.path;
        bookmark = picked.bookmark;
        displayName = p.basename(folderPath);
      } else {
        if (Platform.isAndroid && !_hasStoragePermission) {
          if (!await _requestStoragePermission()) return;
        }
        // ignore: deprecated_member_use
        folderPath = await FilePicker.getDirectoryPath();
        if (folderPath == null) return;
        displayName = p.basename(folderPath);
      }

      if (folderPath == null || folderPath.trim().isEmpty) return;
      if (displayName.trim().isEmpty) displayName = _getDisplayPath(folderPath);
      final library = ref.read(localLibraryProvider.notifier);
      final source = await library.addSource(
        path: folderPath,
        displayName: displayName,
        bookmark: bookmark,
        volumeId: volumeId,
        isRemovable: isRemovable,
      );
      await library.startSourceScan(source.id);
      if (!mounted) return;

      final folderPrefix = folderPath
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'/+$'), '');
      final rows = <Map<String, dynamic>>[];
      for (var offset = 0; ; offset += 500) {
        final page = await LibraryDatabase.instance.getPage(
          limit: 500,
          offset: offset,
        );
        rows.addAll(page);
        if (page.length < 500) break;
      }
      if (!mounted) return;
      final tracks = <Track>[];
      for (final row in rows) {
        final item = LocalLibraryItem.fromJson(row);
        final filePath = item.filePath.replaceAll('\\', '/');
        if (filePath == folderPrefix || filePath.startsWith('$folderPrefix/')) {
          tracks.add(UnifiedLibraryItem.fromLocalLibrary(item).toTrack());
        }
      }
      if (tracks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.libraryAutoPlaylistEmpty)),
        );
        return;
      }

      final collections = ref.read(libraryCollectionsProvider.notifier);
      final playlistName = playlistNameForFolder(
        displayName.trim().isEmpty ? folderPath : displayName,
      );
      final playlistId = await collections.createPlaylist(playlistName);
      final result = await collections.addTracksToPlaylist(playlistId, tracks);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.libraryAutoPlaylistCreated(
              playlistName,
              result.addedCount,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.snackbarFolderPickerFailed(
              context.friendlyError(error),
            ),
          ),
        ),
      );
    }
  }

=======
>>>>>>> theirs
  Future<void> _startScan({bool forceFullScan = false}) async {
    final sources = ref.read(localLibraryProvider).sources;
    if (sources.isEmpty) {
      showAppSnackBar(
        context,
        content: Text(context.l10n.libraryScanSelectFolderFirst),
      );
      return;
    }
    await ref
        .read(localLibraryProvider.notifier)
        .scanAllSources(forceFullScan: forceFullScan);
  }

  Future<void> _cancelScan() async {
    await ref.read(localLibraryProvider.notifier).cancelScan();
  }

  Future<void> _pauseScan() async {
    await ref.read(localLibraryProvider.notifier).pauseScan();
  }

  Future<void> _resumeScan() async {
    await ref.read(localLibraryProvider.notifier).resumeScan();
  }

  Future<void> _clearLibrary() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.libraryClearConfirmTitle,
      message: context.l10n.libraryClearConfirmMessage,
      confirmLabel: context.l10n.dialogClear,
      cancelIsDefault: true,
      destructive: true,
      errorConfirm: true,
    );

    if (confirmed) {
      await ref.read(localLibraryProvider.notifier).clearLibrary();
      if (mounted) {
        showAppSnackBar(context, content: Text(context.l10n.libraryCleared));
      }
    }
  }

  /// True to remove the entries of [songs], null when they are downloaded
  /// again, which asks its own questions, or when the sheet was closed.
  Future<bool?> _askAboutMissingFiles(List<LocalLibraryItem> songs) =>
      showPagedBottomSheet<bool>(
        context: context,
        title: context.l10n.libraryCleanupMissingFiles,
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetOption(
              leading: const AppIcon(Icons.download_outlined),
              title: Text(sheet.l10n.downloadAgain),
              subtitle: Text(
                sheet.l10n.libraryCleanupDownloadAgainSubtitle(songs.length),
              ),
              onTap: () => continueInSheet(sheet, () async {
                if (mounted) await redownloadMissingSongs(context, songs);
              }),
            ),
            AppSheetOption(
              leading: const AppIcon(Icons.delete_outline),
              title: Text(sheet.l10n.libraryCleanupRemove),
              subtitle: Text(
                sheet.l10n.libraryCleanupRemoveSubtitle(songs.length),
              ),
              onTap: () => Navigator.pop(sheet, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );

  Future<void> _cleanupMissingFiles() async {
    if (_isCleaningMissingFiles ||
        _isFindingMovedDownloads ||
        ref.read(localLibraryProvider).isScanning) {
      return;
    }
    final library = ref.read(localLibraryProvider.notifier);
    final downloads = ref.read(downloadHistoryProvider.notifier);
    setState(() => _isCleaningMissingFiles = true);
    try {
      final missing = <String, LocalLibraryItem>{
        for (final song in await library.findMissingFiles())
          song.filePath: song,
        for (final song in await downloads.findOrphanedDownloads())
          song.filePath: ?redownloadSourceOf(
            UnifiedLibraryItem.fromDownloadHistory(song),
          ),
      };
      if (!mounted) return;
      if (missing.isNotEmpty) {
        // Nothing runs while the sheet waits for an answer.
        setState(() => _isCleaningMissingFiles = false);
        final remove = await _askAboutMissingFiles([...missing.values]);
        if (remove != true || !mounted) return;
        setState(() => _isCleaningMissingFiles = true);
      }
      final missingLibraryEntries = await library.cleanupMissingFiles();
      final orphanedDownloads = await downloads.cleanupOrphanedDownloads();
      if (!mounted) return;
      final removed = missingLibraryEntries + orphanedDownloads;
      showAppSnackBar(
        context,
        content: Text(
          removed == 0
              ? context.l10n.cacheCleanupNothing
              : context.l10n.libraryRemovedMissingFiles(removed),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        content: Text(context.l10n.snackbarError(context.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _isCleaningMissingFiles = false);
    }
  }

  Future<void> _reEnrichAll() async {
    if (_isLoadingReEnrich) return;
    setState(() => _isLoadingReEnrich = true);
    try {
      await reEnrichWholeLibrary(context, ref, isActive: () => mounted);
    } finally {
      if (mounted) setState(() => _isLoadingReEnrich = false);
    }
  }

  Future<void> _findArtwork() async {
    if (ref.read(libraryAlbumArtworkProvider).running) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (!ref.read(libraryAlbumArtworkProvider.notifier).canLookUp()) {
      showAppSnackBar(
        context,
        content: Text(l10n.libraryFindArtworkNoProvider),
      );
      return;
    }
    var motion = false;
    // Both players can show animated covers. Keep the wider search opt-in
    // since it also checks albums that already have a still cover.
    if (ref.read(settingsProvider).motionArtworkEnabled) {
      final choice = await showAppBottomSheet<bool>(
        context: context,
        useRootNavigator: true,
        title: l10n.libraryFindArtwork,
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetOption(
              leading: const AppIcon(Icons.image_outlined),
              title: Text(context.l10n.libraryFindArtworkCovers),
              subtitle: Text(context.l10n.libraryFindArtworkCoversSubtitle),
              onTap: () => Navigator.pop(context, false),
            ),
            AppSheetOption(
              leading: const AppIcon(Icons.motion_photos_on_outlined),
              title: Text(context.l10n.libraryFindArtworkMotion),
              subtitle: Text(context.l10n.libraryFindArtworkMotionSubtitle),
              onTap: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      motion = choice;
    }
    try {
      final summary = await ref
          .read(libraryAlbumArtworkProvider.notifier)
          .findMissing(covers: true, motion: motion);
      if (summary == null) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            summary.albums == 0
                ? l10n.libraryFindArtworkNothing
                : l10n.libraryFindArtworkResult(
                    summary.covers,
                    summary.motion,
                    summary.failed,
                  ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        content: Text(l10n.snackbarError(context.friendlyError(error))),
      );
    }
  }

  Future<void> _findMovedDownloads() async {
    if (_isFindingMovedDownloads || _isCleaningMissingFiles) return;
    setState(() => _isFindingMovedDownloads = true);
    try {
      final result = await ref
          .read(downloadHistoryProvider.notifier)
          .findMovedDownloads();
      if (!mounted) return;
      showAppSnackBar(
        context,
        content: Text(
          context.l10n.libraryFindMovedDownloadsResult(
            result.relinked,
            result.missing,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        content: Text(context.l10n.snackbarError(context.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _isFindingMovedDownloads = false);
    }
  }

  Future<void> _removeSource(LocalLibrarySource source) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: context.l10n.libraryRemoveFolder,
      message: context.l10n.libraryRemoveFolderMessage,
      confirmLabel: context.l10n.dialogRemove,
      cancelIsDefault: true,
      destructive: true,
      errorConfirm: true,
    );
    if (!confirmed) return;
    await ref.read(localLibraryProvider.notifier).removeSource(source.id);
    final settings = ref.read(settingsProvider);
    if (settings.localLibraryPath == source.path) {
      ref
          .read(settingsProvider.notifier)
          .setLocalLibraryPathAndBookmark('', '');
    }
  }

  String _getAutoScanLabel(BuildContext context, String mode) {
    switch (mode) {
      case 'on_open':
        return context.l10n.libraryAutoScanOnOpen;
      case 'daily':
        return context.l10n.libraryAutoScanDaily;
      case 'weekly':
        return context.l10n.libraryAutoScanWeekly;
      default:
        return context.l10n.libraryAutoScanOff;
    }
  }

  List<AppChoice<String>> _autoScanChoices(BuildContext context) => [
    AppChoice('off', Icons.block, context.l10n.libraryAutoScanOff),
    AppChoice('on_open', Icons.open_in_new, context.l10n.libraryAutoScanOnOpen),
    AppChoice('daily', Icons.today, context.l10n.libraryAutoScanDaily),
    AppChoice('weekly', Icons.date_range, context.l10n.libraryAutoScanWeekly),
  ];

  String _getDefaultViewLabel(BuildContext context, String view) {
    switch (view) {
      case 'all':
        return context.l10n.searchSongs;
      case 'albums':
        return context.l10n.historyFilterAlbums;
      case 'singles':
        return context.l10n.historyFilterSingles;
      case 'artists':
        return context.l10n.searchArtists;
      case 'genres':
        return context.l10n.libraryGenres;
      case 'playlists':
        return context.l10n.searchPlaylists;
      case 'folders':
        return context.l10n.libraryFolders;
      default:
        return context.l10n.libraryDefaultViewLastUsed;
    }
  }

  List<AppChoice<String>> _defaultViewChoices(BuildContext context) => [
    for (final (value, icon) in const [
      ('last', Icons.history),
      ('all', Icons.music_note),
      ('albums', Icons.album),
      ('singles', Icons.audiotrack),
      ('artists', Icons.person),
      ('genres', Icons.category_outlined),
      ('playlists', Icons.queue_music),
      ('folders', Icons.folder_outlined),
    ])
      AppChoice(value, icon, _getDefaultViewLabel(context, value)),
  ];

  String _artistGroupingLabel(
    BuildContext context,
    LibraryArtistGrouping mode,
  ) => switch (mode) {
    LibraryArtistGrouping.album => context.l10n.trackAlbumArtist,
    LibraryArtistGrouping.track => context.l10n.libraryTrackArtist,
    LibraryArtistGrouping.all => context.l10n.libraryAllArtistCredits,
  };

  String _getQualityLabelModeLabel(BuildContext context, String mode) {
    if (mode == AppSettings.libraryQualityLabelFileFormat) {
      return context.l10n.libraryQualityLabelFileFormat;
    }
    if (mode == AppSettings.libraryQualityLabelSimple) {
      return context.l10n.libraryQualityLabelSimple;
    }
    if (mode == AppSettings.libraryQualityLabelBitDepthOnly) {
      return context.l10n.audioAnalysisBitDepth;
    }
    if (mode == AppSettings.libraryQualityLabelBitDepth) {
      return '${context.l10n.audioAnalysisBitDepth} & '
          '${context.l10n.audioAnalysisSampleRate}';
    }
    if (mode == AppSettings.libraryQualityLabelBitDepthBitrate) {
      return '${context.l10n.audioAnalysisBitDepth} & '
          '${context.l10n.trackConvertBitrate}';
    }
    return context.l10n.trackConvertBitrate;
  }

  List<AppChoice<String>> _qualityLabelModeChoices(BuildContext context) => [
    for (final (value, icon) in const [
      (AppSettings.libraryQualityLabelBitrate, Icons.speed_rounded),
      (AppSettings.libraryQualityLabelBitDepthOnly, Icons.tune_rounded),
      (AppSettings.libraryQualityLabelBitDepth, Icons.graphic_eq_rounded),
      (
        AppSettings.libraryQualityLabelBitDepthBitrate,
        Icons.multiline_chart_rounded,
      ),
      (AppSettings.libraryQualityLabelFileFormat, Icons.audio_file_rounded),
    ])
      AppChoice(value, icon, _getQualityLabelModeLabel(context, value)),
    AppChoice(
      AppSettings.libraryQualityLabelSimple,
      Icons.short_text_rounded,
      context.l10n.libraryQualityLabelSimple,
      subtitle: context.l10n.libraryQualityLabelSimpleSubtitle,
    ),
  ];

  /// The settings and folders of the current build. Rows read them, and so
  /// do their callbacks, which run outside build.
  late AppSettings _settings;
  AppSettings get settings => _settings;
  List<LocalLibrarySource> _librarySources = const [];
  List<LocalLibrarySource> get librarySources => _librarySources;
  ColorScheme get colorScheme => Theme.of(context).colorScheme;

  @override
  Widget build(BuildContext context) {
    _settings = ref.watch(settingsProvider);
    _librarySources = ref.watch(
      localLibraryProvider.select((state) => state.sources),
    );
    if (materialRefreshedLayout(context)) return _buildPart(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          AppSliverHeader.page(title: context.l10n.libraryTitle),
<<<<<<< HEAD

          // Scan snapshots land ~2.5x/s; keep the per-snapshot rebuild scoped
          // to the widgets that actually display scan state instead of the
          // whole settings page.
          SliverToBoxAdapter(
            child: Consumer(
              builder: (context, ref, _) {
                final libraryState = ref.watch(localLibraryProvider);
                return _LibraryHeroCard(
                  itemCount: libraryState.totalCount,
                  excludedDownloadedCount: libraryState.excludedDownloadedCount,
                  isScanning: libraryState.isScanning,
                  scanIsFinalizing: libraryState.scanIsFinalizing,
                  scanIsPaused: libraryState.scanIsPaused,
                  scanProgress: libraryState.scanProgress,
                  scanCurrentFile: libraryState.scanCurrentFile,
                  scanTotalFiles: libraryState.scanTotalFiles,
                  scannedFiles: libraryState.scannedFiles,
                  lastScannedAt: libraryState.lastScannedAt,
                );
              },
            ),
          ),

          SliverToBoxAdapter(
            child: SettingsGroup(
              connected: true,
              children: [
                SettingsChoiceItem<String>(
                  icon: Icons.grid_view_rounded,
                  title: context.l10n.libraryDefaultView,
                  subtitle: _getDefaultViewLabel(
                    context,
                    settings.defaultLibraryView,
                  ),
                  selected: settings.defaultLibraryView,
                  choices: _defaultViewChoices(context),
                  onSelected: ref
                      .read(settingsProvider.notifier)
                      .setDefaultLibraryView,
                ),
                SettingsChoiceItem<String>(
                  icon: Icons.graphic_eq_rounded,
                  title: context.l10n.trackAudioQuality,
                  subtitle: _getQualityLabelModeLabel(
                    context,
                    settings.libraryQualityLabelMode,
                  ),
                  selected: settings.libraryQualityLabelMode,
                  choices: _qualityLabelModeChoices(context),
                  onSelected: ref
                      .read(settingsProvider.notifier)
                      .setLibraryQualityLabelMode,
                ),
                SettingsSwitchItem(
                  icon: Icons.audio_file_outlined,
                  title: context.l10n.albumTrackFormatSetting,
                  value: settings.showAlbumTrackFormat,
                  onChanged: ref
                      .read(settingsProvider.notifier)
                      .setShowAlbumTrackFormat,
                ),
                SettingsSegmentedRow(
                  icon: Icons.timer_outlined,
                  title: context.l10n.albumTrackDurationSetting,
                  labels: {
                    for (final mode in AlbumTrackTime.values)
                      mode.name: mode.label(226) ?? context.l10n.audioInfoOff,
                  },
                  selected: settings.albumTrackTime.name,
                  onChanged: (name) => ref
                      .read(settingsProvider.notifier)
                      .setAlbumTrackTime(AlbumTrackTime.values.byName(name)),
                  showDivider: true,
                ),
                SettingsSwitchItem(
                  icon: Icons.account_circle_outlined,
                  title: context.l10n.libraryArtistPictures,
                  subtitle: context.l10n.libraryArtistPicturesDescription,
                  value: settings.libraryArtistPictures,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setLibraryArtistPictures(value),
                ),
                if (queueSwipeOffered && settings.usesBuiltInPlayer)
                  SettingsSwitchItem(
                    icon: Icons.queue_music,
                    title: context.l10n.swipeToQueue,
                    subtitle: context.l10n.swipeToQueueSubtitle,
                    value: settings.swipeToQueue,
                    onChanged: (value) => ref
                        .read(settingsProvider.notifier)
                        .setSwipeToQueue(value),
                  ),
                _LibrarySongTapChoice(
                  mode: settings.librarySongTap,
                  onChanged: (mode) => ref
                      .read(settingsProvider.notifier)
                      .setLibrarySongTap(mode),
                ),
              ],
            ),
          ),

          SliverToBoxAdapter(
            child: SettingsSectionHeader(
              title: context.l10n.libraryScanSettings,
            ),
          ),
          SliverToBoxAdapter(
            child: Consumer(
              builder: (context, ref, _) {
                final status = ref.watch(
                  localLibraryProvider.select(
                    (state) =>
                        (loading: state.isLoading, failed: state.loadFailed),
                  ),
                );
                if (!status.loading && !status.failed) {
                  return const SizedBox.shrink();
                }
                if (MosixSettingsForm.of(context)) {
                  return SettingsFormGroup(
                    closed: false,
                    children: [
                      if (status.loading)
                        SettingsFormTextRow(
                          title: context.l10n.libraryLoading,
                          titleTrailing: const AppLoadingIndicator(
                            size: 12,
                            strokeWidth: 1.5,
                          ),
                        )
                      else
                        SettingsFormButtonRow(
                          title: context.l10n.dialogRetry,
                          note: context.l10n.libraryLoadFailed,
                          onPressed: () => ref
                              .read(localLibraryProvider.notifier)
                              .reloadFromStorage(),
                        ),
                    ],
                  );
                }
                return ListTile(
                  leading: status.loading
                      ? const AppLoadingIndicator(size: 24, strokeWidth: 2)
                      : AppIcon(Icons.error_outline, color: colorScheme.error),
                  title: Text(
                    status.loading
                        ? context.l10n.libraryLoading
                        : context.l10n.libraryLoadFailed,
                  ),
                  trailing: status.loading
                      ? null
                      : ExpressiveButton(
                          text: true,
                          onPressed: () => ref
                              .read(localLibraryProvider.notifier)
                              .reloadFromStorage(),
                          child: Text(context.l10n.dialogRetry),
                        ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: SettingsGroup(
              connected: true,
              children: [
                SettingsItem(
                  icon: Icons.playlist_add,
                  title: context.l10n.libraryAutoPlaylistTitle,
                  subtitle: context.l10n.libraryAutoPlaylistSubtitle,
                  onTap: _createPlaylistFromFolder,
                ),
                SettingsSwitchItem(
                  icon: Icons.library_music_outlined,
                  title: context.l10n.libraryEnableLocalLibrary,
                  subtitle: settings.localLibraryEnabled
                      ? context.l10n.libraryEnableLocalLibrarySubtitle
                      : context.l10n.extensionsDisabled,
                  value: settings.localLibraryEnabled,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setLocalLibraryEnabled(value),
                ),
                for (final source in librarySources)
                  Consumer(
                    builder: (context, ref, _) {
                      final scan = ref.watch(
                        localLibraryProvider.select((state) {
                          final active = state.scanningSourceId == source.id;
                          return (
                            active: active,
                            finalizing: active && state.scanIsFinalizing,
                            paused: active && state.scanIsPaused,
                            scanned: active ? state.scannedFiles : 0,
                            total: active ? state.scanTotalFiles : 0,
                            progress: active ? state.scanProgress : 0.0,
                            failures: state.scanFailures[source.id],
                          );
                        }),
                      );
                      return _LibrarySourceSettingsItem(
                        source: source,
                        link:
                            linkSourceName(
                              ref.watch(linkSourceNamesProvider),
                              source.path,
                            ) !=
                            null,
                        failures: scan.failures,
                        isScanning: scan.active,
                        isFinalizing: scan.finalizing,
                        isPaused: scan.paused,
                        scannedFiles: scan.scanned,
                        totalFiles: scan.total,
                        progress: scan.progress,
                        enabled: settings.localLibraryEnabled,
                        onEnabledChanged: (value) => ref
                            .read(localLibraryProvider.notifier)
                            .setSourceEnabled(source.id, value),
                        onScan: () => ref
                            .read(localLibraryProvider.notifier)
                            .startSourceScan(source.id),
                        onFullScan: () => ref
                            .read(localLibraryProvider.notifier)
                            .startSourceScan(source.id, forceFullScan: true),
                        onRemove: () => _removeSource(source),
                      );
                    },
                  ),
                SettingsDimmed(
                  enabled: settings.localLibraryEnabled,
                  child: SettingsItem(
                    icon: Icons.create_new_folder_outlined,
                    title: context.l10n.libraryAddFolder,
                    subtitle: librarySources.isEmpty
                        ? context.l10n.libraryFolderHint
                        : context.l10n.libraryAddFolderSubtitle,
                    onTap: settings.localLibraryEnabled
                        ? _pickLibraryFolder
                        : null,
                  ),
                ),
                SettingsSwitchItem(
                  icon: Icons.content_copy_outlined,
                  title: context.l10n.libraryShowDuplicateIndicator,
                  subtitle: settings.localLibraryShowDuplicates
                      ? context.l10n.libraryShowDuplicateIndicatorSubtitle
                      : context.l10n.extensionsDisabled,
                  value: settings.localLibraryShowDuplicates,
                  enabled: settings.localLibraryEnabled,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setLocalLibraryShowDuplicates(value),
                ),
                SettingsItem(
                  icon: Icons.difference_outlined,
                  title: context.l10n.libraryReviewDuplicates,
                  subtitle: context.l10n.libraryReviewDuplicatesSubtitle,
                  onTap: () => DuplicateReviewSheet.show(context),
                ),
                SettingsDimmed(
                  enabled: settings.localLibraryEnabled,
                  child: SettingsChoiceItem<String>(
                    icon: Icons.autorenew_rounded,
                    title: context.l10n.libraryAutoScan,
                    description: context.l10n.libraryAutoScanSubtitle,
                    subtitle: _getAutoScanLabel(
                      context,
                      settings.localLibraryAutoScan,
                    ),
                    selected: settings.localLibraryAutoScan,
                    choices: _autoScanChoices(context),
                    enabled: settings.localLibraryEnabled,
                    onSelected: ref
                        .read(settingsProvider.notifier)
                        .setLocalLibraryAutoScan,
                    showDivider: false,
                  ),
                ),
              ],
            ),
          ),

          if (settings.localLibraryEnabled) ...[
            SliverToBoxAdapter(
              child: SettingsSectionHeader(title: context.l10n.libraryActions),
            ),
            if (ref.watch(
              localLibraryProvider.select((s) => s.scanWasCancelled),
            ))
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16 + wideListInset(context),
                    8,
                    16 + wideListInset(context),
                    4,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.tertiaryContainer.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        AppIcon(
                          Icons.warning_amber_outlined,
                          color: colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.libraryScanCancelled,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: colorScheme.onTertiaryContainer,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.l10n.libraryScanCancelledSubtitle,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: colorScheme.onTertiaryContainer
                                          .withValues(alpha: 0.8),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        ExpressiveButton(
                          text: true,
                          onPressed: _startScan,
                          child: Text(context.l10n.dialogRetry),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Consumer(
                builder: (context, ref, _) {
                  final (:isScanning, :hasLibraryItems) = ref.watch(
                    localLibraryProvider.select(
                      (s) => (
                        isScanning: s.isScanning,
                        hasLibraryItems: s.totalCount > 0,
                      ),
                    ),
                  );
                  final hasDownloads = ref.watch(
                    downloadHistoryProvider.select(
                      (state) => state.totalCount > 0,
                    ),
                  );
                  final canFindMoved =
                      !_isFindingMovedDownloads &&
                      !_isCleaningMissingFiles &&
                      hasDownloads;
                  final canCleanup =
                      !_isCleaningMissingFiles &&
                      !_isFindingMovedDownloads &&
                      !isScanning &&
                      (hasLibraryItems ||
                          hasDownloads ||
                          librarySources.isNotEmpty);
                  final canReEnrich =
                      !_isLoadingReEnrich && (hasLibraryItems || hasDownloads);
                  final (:artworkRunning, :bulkArtworkRunning) = ref.watch(
                    libraryAlbumArtworkProvider.select(
                      (s) => (
                        artworkRunning: s.running,
                        bulkArtworkRunning: s.running && s.albumKey == null,
                      ),
                    ),
                  );
                  final canFindArtwork = !artworkRunning && hasLibraryItems;
                  return SettingsGroup(
                    connected: true,
                    children: [
                      if (isScanning)
                        Consumer(
                          builder: (context, ref, _) {
                            final scan = ref.watch(
                              localLibraryProvider.select(
                                (s) => (
                                  isFinalizing: s.scanIsFinalizing,
                                  isPaused: s.scanIsPaused,
                                  progress: s.scanProgress,
                                  currentFile: s.scanCurrentFile,
                                  scannedFiles: s.scannedFiles,
                                  totalFiles: s.scanTotalFiles,
                                ),
                              ),
                            );
                            return _ScanProgressTile(
                              isFinalizing: scan.isFinalizing,
                              isPaused: scan.isPaused,
                              progress: scan.progress,
                              currentFile: scan.currentFile,
                              scannedFiles: scan.scannedFiles,
                              totalFiles: scan.totalFiles,
                              onPause: _pauseScan,
                              onResume: _resumeScan,
                              onCancel: _cancelScan,
                            );
                          },
                        )
                      else ...[
                        SettingsDimmed(
                          enabled: librarySources.isNotEmpty,
                          child: SettingsItem(
                            icon: Icons.refresh,
                            title: context.l10n.libraryScan,
                            subtitle: librarySources.isEmpty
                                ? context.l10n.libraryScanSelectFolderFirst
                                : context.l10n.libraryScanSubtitle,
                            // Acts at once: no page arrow.
                            trailing: const SizedBox.shrink(),
                            onTap: librarySources.isNotEmpty
                                ? _startScan
                                : null,
                          ),
                        ),
                        SettingsDimmed(
                          enabled: librarySources.isNotEmpty,
                          child: SettingsItem(
                            icon: Icons.sync,
                            title: context.l10n.libraryForceFullScan,
                            subtitle: context.l10n.libraryForceFullScanSubtitle,
                            trailing: const SizedBox.shrink(),
                            onTap: librarySources.isNotEmpty
                                ? () => _startScan(forceFullScan: true)
                                : null,
                          ),
                        ),
                        SettingsDimmed(
                          enabled: canReEnrich || _isLoadingReEnrich,
                          child: SettingsItem(
                            icon: Icons.travel_explore,
                            title: context.l10n.libraryReEnrichAll,
                            subtitle: context.l10n.libraryReEnrichAllSubtitle,
                            trailing: _isLoadingReEnrich
                                ? const AppLoadingIndicator(
                                    size: 20,
                                    strokeWidth: 2,
                                  )
                                : null,
                            onTap: canReEnrich ? _reEnrichAll : null,
                          ),
                        ),
                        if (bulkArtworkRunning)
                          Consumer(
                            builder: (context, ref, _) {
                              final artwork = ref.watch(
                                libraryAlbumArtworkProvider.select(
                                  (s) => (
                                    done: s.done,
                                    total: s.total,
                                    cancelling: s.cancelling,
                                  ),
                                ),
                              );
                              return _ArtworkProgressTile(
                                done: artwork.done,
                                total: artwork.total,
                                stopping: artwork.cancelling,
                                onStop: ref
                                    .read(libraryAlbumArtworkProvider.notifier)
                                    .cancel,
                              );
                            },
                          )
                        else
                          SettingsDimmed(
                            enabled: canFindArtwork,
                            child: SettingsItem(
                              icon: Icons.image_search_outlined,
                              title: context.l10n.libraryFindArtwork,
                              subtitle: context.l10n.libraryFindArtworkSubtitle,
                              trailing: artworkRunning
                                  ? const AppLoadingIndicator(
                                      size: 20,
                                      strokeWidth: 2,
                                    )
                                  : null,
                              onTap: canFindArtwork ? _findArtwork : null,
                            ),
                          ),
                      ],
                      SettingsDimmed(
                        enabled: canFindMoved || _isFindingMovedDownloads,
                        child: SettingsItem(
                          icon: Icons.manage_search,
                          title: context.l10n.libraryFindMovedDownloads,
                          // Greyed out with no downloads: say why.
                          subtitle: hasDownloads
                              ? context.l10n.libraryFindMovedDownloadsSubtitle
                              : context.l10n.libraryFindMovedDownloadsNone,
                          trailing: _isFindingMovedDownloads
                              ? const AppLoadingIndicator(
                                  size: 20,
                                  strokeWidth: 2,
                                )
                              // The spinner's place, so the text keeps
                              // its lines when the spinner comes.
                              : const SizedBox(width: 20),
                          onTap: canFindMoved ? _findMovedDownloads : null,
                        ),
                      ),
                      SettingsDimmed(
                        enabled: canCleanup || _isCleaningMissingFiles,
                        child: SettingsItem(
                          icon: Icons.cleaning_services_outlined,
                          title: context.l10n.libraryCleanupMissingFiles,
                          subtitle:
                              context.l10n.libraryCleanupMissingFilesSubtitle,
                          trailing: _isCleaningMissingFiles
                              ? const AppLoadingIndicator(
                                  size: 20,
                                  strokeWidth: 2,
                                )
                              : const SizedBox(width: 20),
                          onTap: canCleanup ? _cleanupMissingFiles : null,
                        ),
                      ),
                      SettingsDimmed(
                        enabled: hasLibraryItems,
                        child: SettingsItem(
                          icon: Icons.delete_outline,
                          title: context.l10n.libraryClear,
                          subtitle: context.l10n.libraryClearSubtitle,
                          onTap: hasLibraryItems ? _clearLibrary : null,
                          showDivider: false,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],

          SliverToBoxAdapter(
            child: SettingsInfoCard(
              glass: true,
              icon: Icons.info_outline,
              title: context.l10n.libraryAbout,
              message: context.l10n.libraryAboutDescription,
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 32)),
          const NavBarSliverSpacer(),
=======
          ..._allSlivers(),
>>>>>>> theirs
        ],
      ),
    );
  }

  // Scan snapshots land ~2.5x/s; keep the per-snapshot rebuild scoped to the
  // widgets that actually display scan state instead of the whole page.
  Widget _hero() => Consumer(
    builder: (context, ref, _) {
      final libraryState = ref.watch(localLibraryProvider);
      return _LibraryHeroCard(
        itemCount: libraryState.totalCount,
        excludedDownloadedCount: libraryState.excludedDownloadedCount,
        isScanning: libraryState.isScanning,
        scanIsFinalizing: libraryState.scanIsFinalizing,
        scanIsPaused: libraryState.scanIsPaused,
        scanProgress: libraryState.scanProgress,
        scanCurrentFile: libraryState.scanCurrentFile,
        scanTotalFiles: libraryState.scanTotalFiles,
        scannedFiles: libraryState.scannedFiles,
        lastScannedAt: libraryState.lastScannedAt,
      );
    },
  );

  Widget _defaultViewRow() => SettingsChoiceItem<String>(
    icon: Icons.grid_view_rounded,
    title: context.l10n.libraryDefaultView,
    subtitle: _getDefaultViewLabel(context, settings.defaultLibraryView),
    selected: settings.defaultLibraryView,
    choices: _defaultViewChoices(context),
    onSelected: ref.read(settingsProvider.notifier).setDefaultLibraryView,
  );

  Widget _qualityRow() => SettingsChoiceItem<String>(
    icon: Icons.graphic_eq_rounded,
    title: context.l10n.trackAudioQuality,
    subtitle: _getQualityLabelModeLabel(
      context,
      settings.libraryQualityLabelMode,
    ),
    selected: settings.libraryQualityLabelMode,
    choices: _qualityLabelModeChoices(context),
    onSelected: ref.read(settingsProvider.notifier).setLibraryQualityLabelMode,
  );

  Widget _albumFormatRow() => SettingsSwitchItem(
    icon: Icons.audio_file_outlined,
    title: context.l10n.albumTrackFormatSetting,
    value: settings.showAlbumTrackFormat,
    onChanged: ref.read(settingsProvider.notifier).setShowAlbumTrackFormat,
  );

  Widget _albumTimeRow({bool showDivider = true}) => SettingsSegmentedRow(
    icon: Icons.timer_outlined,
    title: context.l10n.albumTrackDurationSetting,
    labels: {
      for (final mode in AlbumTrackTime.values)
        mode.name: mode.label(226) ?? context.l10n.audioInfoOff,
    },
    selected: settings.albumTrackTime.name,
    onChanged: (name) => ref
        .read(settingsProvider.notifier)
        .setAlbumTrackTime(AlbumTrackTime.values.byName(name)),
    showDivider: showDivider,
  );

  Widget _artistGroupingRow() => SettingsChoiceItem<LibraryArtistGrouping>(
    icon: Icons.groups_outlined,
    title: context.l10n.libraryArtistGrouping,
    subtitle: _artistGroupingLabel(context, settings.libraryArtistGrouping),
    selected: settings.libraryArtistGrouping,
    choices: [
      for (final (mode, icon) in const [
        (LibraryArtistGrouping.album, Icons.album_outlined),
        (LibraryArtistGrouping.track, Icons.music_note_outlined),
        (LibraryArtistGrouping.all, Icons.groups_outlined),
      ])
        AppChoice(mode, icon, _artistGroupingLabel(context, mode)),
    ],
    onSelected: ref.read(settingsProvider.notifier).setLibraryArtistGrouping,
  );

  Widget _artistPicturesRow({String? subtitle}) => SettingsSwitchItem(
    icon: Icons.account_circle_outlined,
    title: context.l10n.libraryArtistPictures,
    subtitle: subtitle ?? context.l10n.libraryArtistPicturesDescription,
    value: settings.libraryArtistPictures,
    onChanged: (value) =>
        ref.read(settingsProvider.notifier).setLibraryArtistPictures(value),
  );

  bool get _swipeOffered => queueSwipeOffered && settings.usesBuiltInPlayer;

  Widget _swipeRow() => SettingsSwitchItem(
    icon: Icons.queue_music,
    title: context.l10n.swipeToQueue,
    subtitle: context.l10n.swipeToQueueSubtitle,
    value: settings.swipeToQueue,
    onChanged: (value) =>
        ref.read(settingsProvider.notifier).setSwipeToQueue(value),
  );

  Widget _songTapRow() => SettingsRowLabel(
    label: context.l10n.librarySongTap,
    child: _LibrarySongTapChoice(
      mode: settings.librarySongTap,
      onChanged: (mode) =>
          ref.read(settingsProvider.notifier).setLibrarySongTap(mode),
    ),
  );

  /// The single page Mosix and the TV show.
  List<Widget> _allSlivers() => [
    SliverToBoxAdapter(child: _hero()),

    SliverToBoxAdapter(
      child: SettingsGroup(
        connected: true,
        children: [
          _defaultViewRow(),
          _qualityRow(),
          _albumFormatRow(),
          _albumTimeRow(),
          _artistGroupingRow(),
          _artistPicturesRow(),
          if (_swipeOffered) _swipeRow(),
          _songTapRow(),
        ],
      ),
    ),

    SliverToBoxAdapter(
      child: SettingsSectionHeader(title: context.l10n.libraryScanSettings),
    ),
    SliverToBoxAdapter(child: _loadStatus()),
    SliverToBoxAdapter(
      child: SettingsMovingGroup(
        connected: true,
        children: [
          _enableRow(),
          for (final source in librarySources) _sourceRow(source),
          _addFolderRow(),
          _duplicateIndicatorRow(),
          _reviewDuplicatesRow(),
          _autoScanRow(),
        ],
      ),
    ),

    SliverToBoxAdapter(
      child: SettingsRevealSlot(
        child: settings.localLibraryEnabled ? _actions() : null,
      ),
    ),

    SliverToBoxAdapter(
      child: SettingsInfoCard(
        glass: true,
        icon: Icons.info_outline,
        title: context.l10n.libraryAbout,
        message: context.l10n.libraryAboutDescription,
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      ),
    ),

    const SliverToBoxAdapter(child: SizedBox(height: 32)),
    const NavBarSliverSpacer(),
  ];

  Widget _actions() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingsSectionHeader(title: context.l10n.libraryActions),
      SettingsRevealSlot(
        child: ref.watch(localLibraryProvider.select((s) => s.scanWasCancelled))
            ? _scanCancelledBanner()
            : null,
      ),
      Consumer(
        builder: (context, ref, _) {
          final actions = _actionState(ref);
          return SettingsMovingGroup(
            connected: true,
            children: [
              if (actions.isScanning)
                _scanProgress()
              else ...[
                _scanRow(),
                _forceFullScanRow(),
                _reEnrichRow(actions),
                if (actions.bulkArtworkRunning)
                  _artworkProgress()
                else
                  _findArtworkRow(actions),
              ],
              _findMovedRow(actions),
              _cleanupRow(actions),
              _clearRow(actions),
            ],
          );
        },
      ),
    ],
  );

  Widget _loadStatus() => Consumer(
    builder: (context, ref, _) {
      final status = ref.watch(
        localLibraryProvider.select(
          (state) => (loading: state.isLoading, failed: state.loadFailed),
        ),
      );
      return SettingsRevealSlot(
        child: status.loading || status.failed
            ? _loadStatusRow(context, ref, status)
            : null,
      );
    },
  );

  Widget _loadStatusRow(
    BuildContext context,
    WidgetRef ref,
    ({bool loading, bool failed}) status,
  ) {
    if (MosixSettingsForm.of(context)) {
      return SettingsFormGroup(
        closed: false,
        children: [
          if (status.loading)
            SettingsFormTextRow(
              title: context.l10n.libraryLoading,
              titleTrailing: const AppLoadingIndicator(
                size: 12,
                strokeWidth: 1.5,
              ),
            )
          else
            SettingsFormButtonRow(
              title: context.l10n.dialogRetry,
              note: context.l10n.libraryLoadFailed,
              onPressed: () =>
                  ref.read(localLibraryProvider.notifier).reloadFromStorage(),
            ),
        ],
      );
    }
    // Material boxes it like the rows below it.
    if (materialRefreshedLayout(context)) {
      return SettingsGroup(
        children: [
          SettingsItem(
            icon: status.loading ? Icons.hourglass_empty : Icons.error_outline,
            iconColor: status.loading ? null : colorScheme.error,
            title: status.loading
                ? context.l10n.libraryLoading
                : context.l10n.libraryLoadFailed,
            trailing: status.loading
                ? const AppLoadingIndicator(size: 24, strokeWidth: 2)
                : ExpressiveButton(
                    text: true,
                    onPressed: () => ref
                        .read(localLibraryProvider.notifier)
                        .reloadFromStorage(),
                    child: Text(context.l10n.dialogRetry),
                  ),
            showDivider: false,
          ),
        ],
      );
    }
    return ListTile(
      leading: status.loading
          ? const AppLoadingIndicator(size: 24, strokeWidth: 2)
          : AppIcon(Icons.error_outline, color: colorScheme.error),
      title: Text(
        status.loading
            ? context.l10n.libraryLoading
            : context.l10n.libraryLoadFailed,
      ),
      trailing: status.loading
          ? null
          : ExpressiveButton(
              text: true,
              onPressed: () =>
                  ref.read(localLibraryProvider.notifier).reloadFromStorage(),
              child: Text(context.l10n.dialogRetry),
            ),
    );
  }

  Widget _enableRow() => SettingsSwitchItem(
    icon: Icons.library_music_outlined,
    title: context.l10n.libraryEnableLocalLibrary,
    subtitle: settings.localLibraryEnabled
        ? context.l10n.libraryEnableLocalLibrarySubtitle
        : context.l10n.extensionsDisabled,
    value: settings.localLibraryEnabled,
    onChanged: (value) =>
        ref.read(settingsProvider.notifier).setLocalLibraryEnabled(value),
  );

  Widget _sourceRow(LocalLibrarySource source) => Consumer(
    builder: (context, ref, _) {
      final scan = ref.watch(
        localLibraryProvider.select((state) {
          final active = state.scanningSourceId == source.id;
          return (
            active: active,
            finalizing: active && state.scanIsFinalizing,
            paused: active && state.scanIsPaused,
            scanned: active ? state.scannedFiles : 0,
            total: active ? state.scanTotalFiles : 0,
            progress: active ? state.scanProgress : 0.0,
            failures: state.scanFailures[source.id],
          );
        }),
      );
      return _LibrarySourceSettingsItem(
        source: source,
        link:
            linkSourceName(ref.watch(linkSourceNamesProvider), source.path) !=
            null,
        phone: ref
            .watch(linkPhoneSourcesProvider)
            .contains(Uri.tryParse(source.path)?.host),
        failures: scan.failures,
        isScanning: scan.active,
        isFinalizing: scan.finalizing,
        isPaused: scan.paused,
        scannedFiles: scan.scanned,
        totalFiles: scan.total,
        progress: scan.progress,
        enabled: settings.localLibraryEnabled,
        onEnabledChanged: (value) => ref
            .read(localLibraryProvider.notifier)
            .setSourceEnabled(source.id, value),
        onScan: () =>
            ref.read(localLibraryProvider.notifier).startSourceScan(source.id),
        onFullScan: () => ref
            .read(localLibraryProvider.notifier)
            .startSourceScan(source.id, forceFullScan: true),
        onRemove: () => _removeSource(source),
      );
    },
  );

  Widget _addFolderRow() => SettingsDimmed(
    enabled: settings.localLibraryEnabled,
    child: SettingsItem(
      icon: Icons.create_new_folder_outlined,
      title: context.l10n.libraryAddFolder,
      subtitle: librarySources.isEmpty
          ? context.l10n.libraryFolderHint
          : context.l10n.libraryAddFolderSubtitle,
      onTap: settings.localLibraryEnabled
          ? () => addLibraryFolder(context, ref)
          : null,
    ),
  );

  Widget _duplicateIndicatorRow() => SettingsSwitchItem(
    icon: Icons.content_copy_outlined,
    title: context.l10n.libraryShowDuplicateIndicator,
    subtitle: settings.localLibraryShowDuplicates
        ? context.l10n.libraryShowDuplicateIndicatorSubtitle
        : context.l10n.extensionsDisabled,
    value: settings.localLibraryShowDuplicates,
    enabled: settings.localLibraryEnabled,
    onChanged: (value) => ref
        .read(settingsProvider.notifier)
        .setLocalLibraryShowDuplicates(value),
  );

  Widget _reviewDuplicatesRow() => SettingsItem(
    icon: Icons.difference_outlined,
    title: context.l10n.libraryReviewDuplicates,
    subtitle: context.l10n.libraryReviewDuplicatesSubtitle,
    onTap: () => DuplicateReviewSheet.show(context),
  );

  Widget _autoScanRow() => SettingsDimmed(
    enabled: settings.localLibraryEnabled,
    child: SettingsChoiceItem<String>(
      icon: Icons.autorenew_rounded,
      title: context.l10n.libraryAutoScan,
      description: context.l10n.libraryAutoScanSubtitle,
      subtitle: _getAutoScanLabel(context, settings.localLibraryAutoScan),
      selected: settings.localLibraryAutoScan,
      choices: _autoScanChoices(context),
      enabled: settings.localLibraryEnabled,
      onSelected: ref.read(settingsProvider.notifier).setLocalLibraryAutoScan,
      showDivider: false,
    ),
  );

  Widget _scanCancelledBanner() => Padding(
    padding: EdgeInsets.fromLTRB(
      16 + wideListInset(context),
      8,
      16 + wideListInset(context),
      4,
    ),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          AppIcon(
            Icons.warning_amber_outlined,
            color: colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.libraryScanCancelled,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.libraryScanCancelledSubtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onTertiaryContainer.withValues(
                      alpha: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ExpressiveButton(
            text: true,
            onPressed: _startScan,
            child: Text(context.l10n.dialogRetry),
          ),
        ],
      ),
    ),
  );

  /// What the library actions can do now, read inside a [Consumer] so scan
  /// snapshots rebuild only the rows that show them.
  _LibraryActions _actionState(WidgetRef ref) {
    final (:isScanning, :hasLibraryItems) = ref.watch(
      localLibraryProvider.select(
        (s) => (isScanning: s.isScanning, hasLibraryItems: s.totalCount > 0),
      ),
    );
    final hasDownloads = ref.watch(
      downloadHistoryProvider.select((state) => state.totalCount > 0),
    );
    final (:artworkRunning, :bulkArtworkRunning) = ref.watch(
      libraryAlbumArtworkProvider.select(
        (s) => (
          artworkRunning: s.running,
          bulkArtworkRunning: s.running && s.albumKey == null,
        ),
      ),
    );
    return (
      isScanning: isScanning,
      hasLibraryItems: hasLibraryItems,
      hasDownloads: hasDownloads,
      canFindMoved:
          !_isFindingMovedDownloads && !_isCleaningMissingFiles && hasDownloads,
      canCleanup:
          !_isCleaningMissingFiles &&
          !_isFindingMovedDownloads &&
          !isScanning &&
          (hasLibraryItems || hasDownloads || librarySources.isNotEmpty),
      canReEnrich: !_isLoadingReEnrich && (hasLibraryItems || hasDownloads),
      artworkRunning: artworkRunning,
      bulkArtworkRunning: bulkArtworkRunning,
      canFindArtwork: !artworkRunning && hasLibraryItems,
    );
  }

  Widget _scanProgress() => Consumer(
    builder: (context, ref, _) {
      final scan = ref.watch(
        localLibraryProvider.select(
          (s) => (
            isFinalizing: s.scanIsFinalizing,
            isPaused: s.scanIsPaused,
            progress: s.scanProgress,
            currentFile: s.scanCurrentFile,
            scannedFiles: s.scannedFiles,
            totalFiles: s.scanTotalFiles,
          ),
        ),
      );
      return _ScanProgressTile(
        isFinalizing: scan.isFinalizing,
        isPaused: scan.isPaused,
        progress: scan.progress,
        currentFile: scan.currentFile,
        scannedFiles: scan.scannedFiles,
        totalFiles: scan.totalFiles,
        onPause: _pauseScan,
        onResume: _resumeScan,
        onCancel: _cancelScan,
      );
    },
  );

  Widget _scanRow() => SettingsDimmed(
    enabled: librarySources.isNotEmpty,
    child: SettingsItem(
      icon: Icons.refresh,
      title: context.l10n.libraryScan,
      subtitle: librarySources.isEmpty
          ? context.l10n.libraryScanSelectFolderFirst
          : materialRefreshedLayout(context)
          ? context.l10n.libraryLastScanned(
              _lastScanned(
                context.l10n,
                ref.watch(
                  localLibraryProvider.select((state) => state.lastScannedAt),
                ),
              ),
            )
          : context.l10n.libraryScanSubtitle,
      // Acts at once: no page arrow.
      trailing: const SizedBox.shrink(),
      onTap: librarySources.isNotEmpty ? _startScan : null,
    ),
  );

  Widget _forceFullScanRow() => SettingsDimmed(
    enabled: librarySources.isNotEmpty,
    child: SettingsItem(
      icon: Icons.sync,
      title: context.l10n.libraryForceFullScan,
      subtitle: context.l10n.libraryForceFullScanSubtitle,
      trailing: const SizedBox.shrink(),
      onTap: librarySources.isNotEmpty
          ? () => _startScan(forceFullScan: true)
          : null,
    ),
  );

  Widget _reEnrichRow(_LibraryActions actions) => SettingsDimmed(
    enabled: actions.canReEnrich || _isLoadingReEnrich,
    child: SettingsItem(
      icon: Icons.travel_explore,
      title: context.l10n.libraryReEnrichAll,
      subtitle: context.l10n.libraryReEnrichAllSubtitle,
      trailing: _isLoadingReEnrich
          ? const AppLoadingIndicator(size: 20, strokeWidth: 2)
          : null,
      onTap: actions.canReEnrich ? _reEnrichAll : null,
    ),
  );

  Widget _artworkProgress() => Consumer(
    builder: (context, ref, _) {
      final artwork = ref.watch(
        libraryAlbumArtworkProvider.select(
          (s) => (done: s.done, total: s.total, cancelling: s.cancelling),
        ),
      );
      return _ArtworkProgressTile(
        done: artwork.done,
        total: artwork.total,
        stopping: artwork.cancelling,
        onStop: ref.read(libraryAlbumArtworkProvider.notifier).cancel,
      );
    },
  );

  Widget _findArtworkRow(_LibraryActions actions) => SettingsDimmed(
    enabled: actions.canFindArtwork,
    child: SettingsItem(
      icon: Icons.image_search_outlined,
      title: context.l10n.libraryFindArtwork,
      subtitle: context.l10n.libraryFindArtworkSubtitle,
      trailing: actions.artworkRunning
          ? const AppLoadingIndicator(size: 20, strokeWidth: 2)
          : null,
      onTap: actions.canFindArtwork ? _findArtwork : null,
    ),
  );

  Widget _findMovedRow(_LibraryActions actions) => SettingsDimmed(
    enabled: actions.canFindMoved || _isFindingMovedDownloads,
    child: SettingsItem(
      icon: Icons.manage_search,
      title: context.l10n.libraryFindMovedDownloads,
      subtitle: actions.hasDownloads
          ? context.l10n.libraryFindMovedDownloadsSubtitle
          : context.l10n.libraryFindMovedDownloadsNone,
      trailing: _isFindingMovedDownloads
          ? const AppLoadingIndicator(size: 20, strokeWidth: 2)
          // The spinner's place, so the text keeps its lines when the
          // spinner comes.
          : const SizedBox(width: 20),
      onTap: actions.canFindMoved ? _findMovedDownloads : null,
    ),
  );

  Widget _cleanupRow(_LibraryActions actions) => SettingsDimmed(
    enabled: actions.canCleanup || _isCleaningMissingFiles,
    child: SettingsItem(
      icon: Icons.cleaning_services_outlined,
      title: context.l10n.libraryCleanupMissingFiles,
      subtitle: context.l10n.libraryCleanupMissingFilesSubtitle,
      trailing: _isCleaningMissingFiles
          ? const AppLoadingIndicator(size: 20, strokeWidth: 2)
          : const SizedBox(width: 20),
      onTap: actions.canCleanup ? _cleanupMissingFiles : null,
    ),
  );

  /// Clear Library; a phone marks it destructive in the error colour.
  Widget _clearRow(_LibraryActions actions, {bool destructive = false}) =>
      SettingsDimmed(
        enabled: actions.hasLibraryItems,
        child: SettingsItem(
          icon: Icons.delete_outline,
          iconColor: destructive ? colorScheme.error : null,
          title: context.l10n.libraryClear,
          titleColor: destructive ? colorScheme.error : null,
          subtitle: context.l10n.libraryClearSubtitle,
          onTap: actions.hasLibraryItems ? _clearLibrary : null,
          showDivider: false,
        ),
      );

  /// Material's page: the folders and their scans, how the Library looks and
  /// what keeps it in order, under each other in one part of its place.
  Widget _buildPart(BuildContext context) => SettingsPageFrame(
    title: context.l10n.libraryTitle,
    slivers: [..._folderSlivers(), ..._displaySlivers(), ..._toolSlivers()],
  );

  List<Widget> _folderSlivers() {
    final l10n = context.l10n;
    final on = settings.localLibraryEnabled;
    return [
      // Boxed in, so a search does not take the note for a row.
      SliverToBoxAdapter(child: KeyedSubtree(child: _loadStatus())),
      SliverToBoxAdapter(
        child: Consumer(
          builder: (context, ref, _) {
            final (:scanning, :cancelled) = ref.watch(
              localLibraryProvider.select(
                (s) => (scanning: s.isScanning, cancelled: s.scanWasCancelled),
              ),
            );
            return SettingsRevealGroup(
              children: [
                _enableRow(),
                for (final source in librarySources)
                  SettingsReveal(
                    key: ValueKey('source:${source.id}'),
                    visible: on,
                    child: _sourceRow(source),
                  ),
                SettingsReveal(
                  key: const ValueKey('add-folder'),
                  visible: on,
                  label: l10n.libraryAddFolder,
                  child: _addFolderRow(),
                ),
                SettingsReveal(
                  key: const ValueKey('scan-cancelled'),
                  visible: on && cancelled && !scanning,
                  child: _scanCancelledRow(),
                ),
                SettingsReveal(
                  key: const ValueKey('scan'),
                  visible: on,
                  label: l10n.libraryScan,
                  child: scanning ? _scanProgress() : _scanRow(),
                ),
                SettingsReveal(
                  key: const ValueKey('auto-scan'),
                  visible: on,
                  label: l10n.libraryAutoScan,
                  child: _autoScanRow(),
                ),
              ],
            );
          },
        ),
      ),
      if (SettingsPartScope.maybeOf(context)?.only == null)
        SliverToBoxAdapter(
          child: SettingsRowEntrance.of(context, _aboutNote()),
        ),
    ];
  }

  /// The cancelled scan as a row of the folders, with its retry.
  Widget _scanCancelledRow() => SettingsItem(
    icon: Icons.warning_amber_outlined,
    iconColor: colorScheme.tertiary,
    title: context.l10n.libraryScanCancelled,
    subtitle: context.l10n.libraryScanCancelledSubtitle,
    trailing: ExpressiveButton(
      text: true,
      onPressed: _startScan,
      child: Text(context.l10n.dialogRetry),
    ),
  );

  /// What the library reads, as a plain note under the rows.
  Widget _aboutNote() {
    final tokens = context.tokens;
    final start = 16 + wideListInset(context) + tokens.rowPaddingH;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(start, 16, start, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            Icons.info_outline,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          SizedBox(width: tokens.rowIconGap),
          Expanded(
            child: Text(
              context.l10n.libraryAboutDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// How the Library looks, then what a tap and a swipe on a song do.
  List<Widget> _displaySlivers() => [
    ...settingsSectionSlivers(
      title: context.l10n.librarySectionDisplay,
      connected: true,
      children: [
        _defaultViewRow(),
        _qualityRow(),
        _albumFormatRow(),
        _albumTimeRow(),
        _artistPicturesRow(subtitle: context.l10n.libraryArtistPicturesShort),
        _artistGroupingRow(),
      ],
    ),
    ...settingsSectionSlivers(
      title: context.l10n.librarySectionGestures,
      connected: true,
      children: [_songTapRow(), if (_swipeOffered) _swipeRow()],
    ),
  ];

  List<Widget> _toolSlivers() {
    final l10n = context.l10n;
    final on = settings.localLibraryEnabled;
    return [
      SliverToBoxAdapter(
        child: SettingsSectionHeader(title: l10n.librarySectionTools),
      ),
      SliverToBoxAdapter(
        child: Consumer(
          builder: (context, ref, _) {
            final actions = _actionState(ref);
            // A running scan stands in for the scan tools.
            final idle = on && !actions.isScanning;
            return SettingsRevealGroup(
              children: [
                SettingsReveal(
                  key: const ValueKey('mark'),
                  visible: on,
                  child: _duplicateIndicatorRow(),
                ),
                // Downloads have duplicates with the library off too.
                KeyedSubtree(
                  key: const ValueKey('review-duplicates'),
                  child: _reviewDuplicatesRow(),
                ),
                SettingsReveal(
                  key: const ValueKey('full-scan'),
                  visible: on,
                  label: l10n.libraryForceFullScan,
                  child: actions.isScanning
                      ? _scanProgress()
                      : _forceFullScanRow(),
                ),
                SettingsReveal(
                  key: const ValueKey('re-enrich'),
                  visible: idle,
                  label: l10n.libraryReEnrichAll,
                  child: _reEnrichRow(actions),
                ),
                SettingsReveal(
                  key: const ValueKey('artwork'),
                  visible: idle,
                  label: l10n.libraryFindArtwork,
                  child: actions.bulkArtworkRunning
                      ? _artworkProgress()
                      : _findArtworkRow(actions),
                ),
                SettingsReveal(
                  key: const ValueKey('moved'),
                  visible: on,
                  label: l10n.libraryFindMovedDownloads,
                  child: _findMovedRow(actions),
                ),
                SettingsReveal(
                  key: const ValueKey('cleanup'),
                  visible: on,
                  label: l10n.libraryCleanupMissingFiles,
                  child: _cleanupRow(actions),
                ),
              ],
            );
          },
        ),
      ),
      // Clearing stands apart from the tools that keep the library.
      SliverToBoxAdapter(
        child: Consumer(
          builder: (context, ref, _) => SettingsRevealGroup(
            children: [
              SettingsReveal(
                visible: on,
                label: l10n.libraryClear,
                child: _clearRow(_actionState(ref), destructive: true),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

typedef _LibraryActions = ({
  bool isScanning,
  bool hasLibraryItems,
  bool hasDownloads,
  bool canFindMoved,
  bool canCleanup,
  bool canReEnrich,
  bool artworkRunning,
  bool bulkArtworkRunning,
  bool canFindArtwork,
});

/// What a tap on a Library song row does ([AppSettings.librarySongTap]): a
/// two-way choice under its title and the current choice's description.
class _LibrarySongTapChoice extends StatelessWidget {
  const _LibrarySongTapChoice({required this.mode, required this.onChanged});

  final String mode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = l10n.librarySongTap;
    final details = mode != AppSettings.librarySongTapPlay;
    final selected = details
        ? AppSettings.librarySongTapDetails
        : AppSettings.librarySongTapPlay;
    // The default comes first. Each names what the tap does: a bare
    // "Details" or "Play" read as the button on the row, which holds the
    // other action.
    final labels = {
      AppSettings.librarySongTapDetails: l10n.librarySongTapOpenDetails,
      AppSettings.librarySongTapPlay: l10n.librarySongTapPlaySong,
    };
    final description = details
        ? l10n.librarySongTapDetailsDescription
        : l10n.librarySongTapPlayDescription;
    if (MosixSettingsForm.of(context)) {
      return SettingsSearchTarget(
        label: title,
        child: SettingsFormChoiceRow(
          title: title,
          labels: labels.values.toList(),
          selectedIndex: labels.keys.toList().indexOf(selected),
          onChanged: (index) => onChanged(labels.keys.elementAt(index)),
          note: description,
        ),
      );
    }
    final choice = context.isMosix
        ? MosixSegmentedControl(
            labels: labels.values.toList(),
            selectedIndex: labels.keys.toList().indexOf(selected),
            onChanged: (index) => onChanged(labels.keys.elementAt(index)),
            samplesBackdrop: false,
          )
        : SettingsSegmentedChoice<String>(
            selected: selected,
            onChanged: onChanged,
            semanticLabel: title,
            options: [
              for (final MapEntry(:key, :value) in labels.entries)
                SettingsSegmentOption(value: key, label: value),
            ],
          );
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.tokens.rowPaddingH,
        vertical: context.tokens.rowPaddingVCompact,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!context.isMosix) ...[
                AppIcon(
                  Icons.play_circle_outline,
                  color: colorScheme.onSurfaceVariant,
                  size: 24,
                ),
                SizedBox(width: context.tokens.rowIconGap),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.bodyLarge),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          choice,
        ],
      ),
    );
    return SettingsSearchTarget(label: title, child: content);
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
