import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoButton, CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/widgets/app_snack_bar.dart';
import 'package:mosix/widgets/backup_restore_flow.dart'
    show pickAndRestoreBackup;
import 'package:mosix/widgets/create_playlist_sheet.dart'
    show importPlaylistFile;
import 'package:mosix/widgets/tv_navigation.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/cover_palette.dart';
import 'package:mosix/theme/material_motion.dart';
import 'package:mosix/theme/material_symbols.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/app_switch.dart';
import 'package:mosix/widgets/app_checkbox.dart';
import 'package:mosix/widgets/app_content_card.dart';
import 'package:mosix/widgets/app_choice_chip.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_progress_indicator.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/widgets/app_refresh_indicator.dart';
import 'package:mosix/widgets/app_shape.dart';
import 'package:mosix/widgets/expressive_actions.dart';
import 'package:mosix/widgets/expressive_button.dart';
import 'package:mosix/widgets/expressive_pressable.dart';
import 'package:mosix/widgets/mini_player_handoff.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/app_menu_button.dart';
import 'package:mosix/widgets/tool_button_group.dart';
import 'package:mosix/theme/mosix_icons.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';
import 'package:mosix/widgets/mosix_album_pick.dart';
import 'package:mosix/widgets/mosix_mix_banner.dart';
import 'package:mosix/widgets/mosix_radio_pick.dart';
import 'package:mosix/widgets/motion/arriving_row.dart' show moveListRows;
import 'package:mosix/widgets/motion/glyph_swap.dart';
import 'package:mosix/widgets/motion/leaving_rows.dart';
import 'package:mosix/widgets/motion/rolling_count_text.dart';
import 'package:mosix/widgets/motion/step_swap.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/decorative_phase.dart';
import 'package:mosix/widgets/on_screen_listener.dart';
import 'package:mosix/widgets/settings_group.dart';
import 'package:mosix/widgets/library_search_results.dart';
import 'package:mosix/screens/library_artist_screen.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:mosix/widgets/app_alert_dialog.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/sliver_layout_info_builder.dart';
import 'package:mosix/widgets/song_menu/lifted_cover.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassBackdropGroup;
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/models/download_item.dart' show DownloadStatus;
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/providers/track_provider.dart';
import 'package:mosix/providers/download_queue_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/app_crash_provider.dart';
import 'package:mosix/providers/extension_provider.dart';
import 'package:mosix/providers/recent_access_provider.dart';
import 'package:mosix/providers/explore_provider.dart';
import 'package:mosix/providers/home_context_provider.dart';
import 'package:mosix/providers/home_first_provider.dart';
import 'package:mosix/providers/home_recommendations_provider.dart';
import 'package:mosix/providers/home_status_provider.dart';
import 'package:mosix/providers/home_top_picks_provider.dart';
import 'package:mosix/providers/home_unfinished_provider.dart';
import 'package:mosix/providers/user_profile_provider.dart';
import 'package:mosix/providers/weekly_releases_provider.dart';
import 'package:mosix/screens/weekly_releases_screen.dart';
import 'package:mosix/services/weekly_releases.dart';
import 'package:mosix/screens/mosix_library_screen.dart'
    show LibraryBrowseArtwork;
import 'package:mosix/widgets/desktop/desktop_album_grid.dart';
import 'package:mosix/widgets/desktop/desktop_page_controls.dart'
    show DesktopCheckRow, DesktopGlyphButton, DesktopTextAction;
import 'package:mosix/widgets/desktop/desktop_scroll_arrows.dart';
import 'package:mosix/widgets/desktop/control_cursor.dart';
import 'package:mosix/widgets/desktop/desktop_top_row.dart';
import 'package:mosix/widgets/desktop/hover_play_button.dart';
import 'package:mosix/widgets/desktop/library_track_menu.dart';
import 'package:mosix/widgets/desktop/list_tab_stop.dart';
import 'package:mosix/widgets/desktop/row_action_reveal.dart';
import 'package:mosix/widgets/explore_featured_section.dart';
import 'package:mosix/providers/library_browse_provider.dart';
import 'package:mosix/providers/library_counts_provider.dart';
import 'package:mosix/providers/library_mixes_provider.dart';
import 'package:mosix/providers/local_library_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/playback_provider.dart';
import 'package:mosix/providers/played_songs_provider.dart';
import 'package:mosix/providers/playing_pick_provider.dart';
import 'package:mosix/providers/playing_playlist_provider.dart';
import 'package:mosix/providers/preview_player_provider.dart';
import 'package:mosix/providers/theme_provider.dart';
import 'package:mosix/providers/audiobook_provider.dart';
import 'package:mosix/providers/podcast_provider.dart';
import 'package:mosix/providers/radio_provider.dart';
import 'package:mosix/services/radio/radio_genres.dart';
import 'package:mosix/routes/mosix_zoom_route.dart';
import 'package:mosix/screens/podcasts/podcasts_screen.dart';
import 'package:mosix/widgets/audiobooks/audiobooks_view.dart'
    show showAudiobookMenu;
import 'package:mosix/widgets/podcasts/podcast_episode_row.dart'
    show showPodcastEpisodeMenu;
import 'package:mosix/widgets/podcasts/podcast_show_tiles.dart';
import 'package:mosix/widgets/radio/radio_services.dart'
    show radioStationPlaybackProvider;
import 'package:mosix/widgets/radio/radio_station_tile.dart'
    show showRadioStationMenu;
import 'package:mosix/screens/radio/radio_screen.dart';
import 'package:mosix/screens/radio_tab.dart';
import 'package:mosix/models/unified_library_item.dart';
import 'package:mosix/models/home_layout.dart';
import 'package:mosix/models/home_shortcut.dart';
import 'package:mosix/models/theme_settings.dart' show AppThemeStyle;
import 'package:mosix/screens/audiobooks/audiobooks_screen.dart';
import 'package:mosix/screens/equalizer_screen.dart';
import 'package:mosix/screens/favorite_artists_screen.dart';
import 'package:mosix/screens/home_first/desk/desk_stage.dart';
import 'package:mosix/screens/home_first/desk/home_first_desk.dart';
import 'package:mosix/screens/home_first/home_first_flow.dart';
import 'package:mosix/screens/home_first/home_first_scope.dart';
import 'package:mosix/screens/home_first/home_first_view.dart';
import 'package:mosix/screens/home_first/home_places.dart' show HomePlaceArt;
import 'package:mosix/screens/library_mix_screen.dart';
<<<<<<< HEAD
import 'package:mosix/widgets/album_related_shelves.dart' show openLibraryAlbum;
=======
import 'package:mosix/screens/onboarding/onboarding_motion.dart'
    show mix, segment;
import 'package:mosix/screens/onboarding/onboarding_shapes.dart'
    show SoftShape, placePath;
import 'package:mosix/theme/player_artwork_theme.dart'
    show PlayerArtworkSurface;
import 'package:mosix/utils/home_sections.dart';
import 'package:mosix/widgets/album_related_shelves.dart'
    show openLibraryAlbum;
>>>>>>> theirs
import 'package:mosix/screens/library_tracks_folder_screen.dart';
import 'package:mosix/screens/listening_statistics_screen.dart';
import 'package:mosix/screens/settings/extensions_page.dart';
import 'package:mosix/screens/settings/home_layout_page.dart';
import 'package:mosix/screens/settings/library_settings_page.dart';
import 'package:mosix/screens/settings/link_desktop_settings_page.dart';
import 'package:mosix/screens/settings/link_settings_page.dart';
import 'package:mosix/screens/settings/places/settings_place.dart';
import 'package:mosix/screens/settings/places/settings_place_route.dart';
import 'package:mosix/screens/recognition/recognition_route.dart';
import 'package:mosix/screens/network_storage_screen.dart';
import 'package:mosix/screens/now_playing_screen.dart';
import 'package:mosix/screens/queue_tab.dart';
import 'package:mosix/services/album_completeness.dart';
import 'package:mosix/services/history_database.dart';
import 'package:mosix/services/home_recommendations.dart'
    show homeRecommendationKey, homeRecommendationShelvesApart;
import 'package:mosix/services/library_database.dart';
import 'package:mosix/services/library_mixes.dart'
    show LibraryMix, LibraryMixKind, stableTextHash;
import 'package:mosix/services/listening_statistics.dart';
import 'package:mosix/services/media_kind.dart';
import 'package:mosix/services/playback_session_restore.dart'
    show PlaybackResumePreview;
import 'package:mosix/services/playable_media.dart'
    show PlayableMedia, playableFromLibrary;
import 'package:mosix/services/suggestion_outcomes.dart';
import 'package:mosix/screens/track_metadata_screen.dart';
import 'package:mosix/screens/album_screen.dart';
import 'package:mosix/screens/artist_screen.dart';
import 'package:mosix/screens/extension_collection_screens.dart';
import 'package:mosix/controllers/clickable_metadata.dart';
import 'package:mosix/controllers/home_search_logic.dart';
import 'package:mosix/controllers/local_playback.dart';
import 'package:mosix/controllers/track_history_snapshot.dart';
import 'package:mosix/services/csv_import_service.dart';
import 'package:mosix/services/cover_download_service.dart';
import 'package:mosix/services/downloaded_embedded_cover_resolver.dart';
import 'package:mosix/services/shell_navigation_service.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/arrival_day.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/nav_bar_inset.dart';
import 'package:mosix/utils/page_choices.dart';
import 'package:mosix/utils/string_utils.dart' show formatClock;
import 'package:mosix/widgets/desktop/desktop_commands.dart'
    show openDesktopNowPlaying;
import 'package:mosix/widgets/desktop/desktop_window.dart'
    show desktopTitleBarHeightFor, desktopTitleBarInContentFor;
import 'package:mosix/utils/file_access.dart';
import 'package:mosix/utils/home_greeting.dart';
import 'package:mosix/utils/user_facing_error.dart' show isRateLimitMessage;
import 'package:mosix/screens/playlist_screen.dart';
import 'package:mosix/screens/downloaded_album_screen.dart';
import 'package:mosix/screens/local_album_screen.dart';
import 'package:mosix/widgets/download_service_picker.dart';
import 'package:mosix/widgets/track_collection_quick_actions.dart';
import 'package:mosix/widgets/desktop/context_menu.dart';
import 'package:mosix/widgets/desktop/desktop_selection.dart'
    show applyDesktopClickTo;
import 'package:mosix/widgets/desktop/song_drag.dart';
import 'package:mosix/widgets/desktop/track_list_table.dart';
import 'package:mosix/widgets/mosix_squircle_border.dart';
import 'package:mosix/widgets/add_library_folder.dart';
import 'package:mosix/widgets/album_gap_fill_sheet.dart';
import 'package:mosix/widgets/animation_utils.dart';
import 'package:mosix/widgets/collection_hero/collection_collage.dart';
import 'package:mosix/widgets/collection_hero/collection_press.dart';
import 'package:mosix/widgets/collection_scaffold.dart' show CollectionTint;
import 'package:mosix/widgets/header_toolbar_actions.dart';
import 'package:mosix/widgets/home_feed/feed_art.dart';
import 'package:mosix/widgets/home_feed/feed_host.dart';
import 'package:mosix/widgets/home_feed/feed_moods.dart' show feedMoodColor;
import 'package:mosix/widgets/home_feed/feed_page.dart';
import 'package:mosix/widgets/home_feed/feed_picks.dart';
import 'package:mosix/widgets/home_feed/feed_plan.dart';
import 'package:mosix/widgets/home_feed/feed_sections.dart';
import 'package:mosix/widgets/home_feed/feed_skeleton.dart';
import 'package:mosix/widgets/home_feed/feed_tone.dart' show feedCoverOf;
import 'package:mosix/widgets/home_stage/cover_kick.dart';
import 'package:mosix/widgets/home_stage/home_stage.dart';
import 'package:mosix/widgets/home_stage/page_fold.dart';
import 'package:mosix/widgets/home_stage/playing_tile.dart';
import 'package:mosix/widgets/home_stage/shared_run.dart';
import 'package:mosix/widgets/home_stage/stage_layout.dart';
import 'package:mosix/widgets/home_stage/stage_songs.dart';
import 'package:mosix/widgets/loaded_sliver_fade_in.dart';
import 'package:mosix/widgets/audio_quality_badges.dart';
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/cover_caption.dart';
import 'package:mosix/widgets/shelf_tile_ink.dart';
import 'package:mosix/widgets/extension_icon_image.dart';
import 'package:mosix/widgets/motion/rolling_line.dart';
import 'package:mosix/widgets/opening/opening_places.dart' show OpeningCard;
import 'package:mosix/widgets/progress_wave.dart';
import 'package:mosix/widgets/home_pin_action.dart';
import 'package:mosix/widgets/library_mix_cover.dart';
import 'package:mosix/widgets/library_radio_art.dart';
import 'package:mosix/widgets/library_selection_playback_actions.dart'
    show enqueueLibraryItemsWithFeedback;
import 'package:mosix/widgets/local_library_artwork_builder.dart';
import 'package:mosix/widgets/playlist_picker_sheet.dart'
    show showAddTracksToPlaylistSheet;
import 'package:mosix/widgets/player_artwork.dart';
import 'package:mosix/widgets/error_card.dart';
import 'package:mosix/widgets/album_detail_header.dart' show HeaderFilledButton;
import 'package:mosix/widgets/in_library_badge.dart';
import 'package:mosix/widgets/preview_button.dart';
import 'package:mosix/widgets/app_search_field.dart';
import 'package:mosix/widgets/scroll_edge_fade.dart';
import 'package:mosix/widgets/search_sleeves/field_travel.dart';
import 'package:mosix/widgets/search_sleeves/sleeve_button.dart';
import 'package:mosix/widgets/search_sleeves/sleeve_face.dart';
import 'package:mosix/widgets/search_sleeves/sleeve_stack.dart';
import 'package:mosix/widgets/search_sleeves/sleeve_tone.dart';
import 'package:mosix/widgets/steady_sliver_box.dart';
import 'package:mosix/widgets/track_detail_actions.dart';
import 'package:mosix/widgets/track_card.dart'
    show materialRowCoverRadius, materialRowCoverSize;
import 'package:mosix/widgets/view_queue_snackbar_action.dart';
import 'package:mosix/widgets/profile_avatar.dart';
import 'package:mosix/widgets/downloadable_cover.dart';
import 'package:mosix/widgets/app_crash_banner.dart';
import 'package:mosix/widgets/desktop/desktop_link_devices_sheet.dart'
    show showDesktopLinkDevicesSheet;
import 'package:mosix/widgets/link/link_devices_sheet.dart'
    show showLinkDevicesSheet;
import 'package:mosix/models/home_pin.dart';
import 'package:mosix/providers/home_pins_provider.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/library_genres_provider.dart';
import 'package:mosix/providers/library_song_reads.dart';
import 'package:mosix/screens/library_directory_screen.dart';

export 'package:mosix/screens/extension_collection_screens.dart';

part 'home_tab_context.dart';
part 'home_tab_covers.dart';
part 'home_tab_desktop.dart';
part 'home_tab_edit.dart';
part 'home_tab_helpers.dart';
part 'home_tab_explore.dart';
part 'home_tab_feed.dart';
part 'home_tab_first.dart';
part 'home_tab_recent.dart';
part 'home_tab_import.dart';
part 'home_tab_intro.dart';
part 'home_tab_pins.dart';
part 'home_tab_quick.dart';
part 'home_tab_recommended.dart';
part 'home_tab_search_desktop.dart';
part 'home_tab_search_results.dart';
part 'home_tab_search_sleeves.dart';
part 'home_tab_search_wide.dart';
part 'home_tab_shelf_pages.dart';
part 'home_tab_spoken.dart';
part 'home_tab_stage.dart';
part 'home_tab_status.dart';
part 'home_tab_unfinished.dart';
part 'home_tab_widgets.dart';

// The field, live typing and submission all use the same enabled extension.
// A delayed search reads the latest choice, even if it changed mid-query.
final _searchExtensionProvider = Provider.autoDispose<Extension?>(
  (ref) => resolveSearchExtension(
    ref.watch(extensionProvider.select((s) => s.extensions)),
    ref.watch(settingsProvider.select((s) => s.searchProvider)),
  ),
);

// The toolbar and wide results agree on the active filter. Show the
// extension's original IDs; default labels are localized by _searchFilterLabel.
final _searchFiltersProvider = Provider.autoDispose((ref) {
  final extension = ref.watch(_searchExtensionProvider);
  final declared = extension?.id.isNotEmpty == true
      ? extension?.searchBehavior
      : null;
  final behavior = declared != null && declared.filters.isNotEmpty
      ? declared
      : const SearchBehavior(
          enabled: true,
          filters: [
            SearchFilter(id: 'track', icon: 'music'),
            SearchFilter(id: 'artist', icon: 'artist'),
            SearchFilter(id: 'album', icon: 'album'),
            SearchFilter(id: 'playlist', icon: 'playlist'),
          ],
        );
  final selected = HomeSearchProviderPolicy.displayFilterSelection(
    ref.watch(trackProvider.select((s) => s.selectedSearchFilter)),
    ref.watch(settingsProvider.select((s) => s.defaultSearchTab)),
    extension,
  );
  return (behavior: behavior, selected: selected);
});

/// Home is the person's own page ([browse]): the player, shortcuts and
/// Library shelves. Search ([search]) finds music and, before anything is
/// typed, shows the chosen extension's feed.
enum HomeTabMode { browse, search }

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key, this.mode = HomeTabMode.browse});

  final HomeTabMode mode;

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  bool get _showsSearch => widget.mode == HomeTabMode.search;
  bool get _showsHome => widget.mode == HomeTabMode.browse;
  late final _historySnapshot = TrackHistorySnapshot(ref);
  final _urlController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// The search field's microphone, which Identify Song grows out of.
  final _microphoneKey = GlobalKey();
  final _homeScrollController = ScrollController();
  final _first = HomeFirstController(hadMusic: _homeHadMusic());
  bool _firstHolds = false;

  /// The cover of the Top Pick in front, whose colours the page takes.
  final _stageCover = ValueNotifier<String?>(null);

  /// The same for the pictures Search opens with.
  final _feedCover = ValueNotifier<String?>(null);
  late final _feedHost = _ExploreHost(this);
  String _lastSearchText = '';
  String? _lastSearchQuery;
  String? _activeSearchInput;
  bool _isResettingSearchSurface = false;
  late ProviderSubscription<TrackState> _trackStateSub;
  late ProviderSubscription<({bool ready, bool hasFeed})> _feedReadinessSub;
  late ProviderSubscription<String> _defaultSearchTabSub;
  bool _feedCheckQueued = false;
  bool _refreshFeed = false;

  Timer? _liveSearchDebounce;
  int _searchGeneration = 0;
  static const int _minLiveSearchChars = 3;
  // Enter and the filter chips search from two letters.
  static const int _minSubmitSearchChars = 2;
  static const Duration _liveSearchDelay = Duration(milliseconds: 800);

  /// The Mosix desktop Search page can switch between the library and the
  /// selected online provider.
  bool get _offersLibraryScope =>
      widget.mode == HomeTabMode.search && context.isMosix && isDesktopPlatform;
  bool _searchesLibrary = false;
  String _libraryQuery = '';
  Timer? _libraryQueryDebounce;
  bool get _searchingLibrary => _searchesLibrary && _offersLibraryScope;

  /// Whether the page now shows the stack of sleeves, and whether it says
  /// that typed words are still to be looked for.
  bool _showsSleeves = false;
  bool _sleevesPending = false;

  bool get _compactSearchField => context.isMosix && isDesktopPlatform;

  bool _embeddedCoverRefreshScheduled = false;
  int _recentOpenGeneration = 0;

  /// Recents just dismissed, kept on screen while their rows close up.
  final _leavingRecents = LeavingRows<String>();
  List<Extension>? _thumbnailSizesExtensionsCache;
  bool _isCsvImporting = false;
  final Set<String> _activeCoverDownloads = <String>{};

  void _setCsvImporting(bool value) {
    if (_isCsvImporting == value) return;
    if (!mounted) {
      _isCsvImporting = value;
      return;
    }
    setState(() {
      _isCsvImporting = value;
    });
  }

  Map<String, (double, double)>? _thumbnailSizesCache;
  List<Track>? _searchBucketsSourceTracks;
  HomeSearchResultBuckets? _searchBucketsCache;
  HomeSearchSortOption _searchSortOption = HomeSearchSortOption.defaultOrder;

  /// The marked rows of the Mosix desktop song table.
  final Set<String> _searchSelectedIds = {};
  String? _searchSelectionAnchor;

  double _exploreCardSize(BuildContext context) {
    // Six phone-sized cards across an iPad made the feed look like a desktop
    // page zoomed out. A higher tablet cap gives roughly five generous cards
    // in portrait while leaving all phone sizes unchanged. A desktop pane is
    // always wider than the 515 that reaches the cap, and one shorter than
    // that takes the height cap below, so desktop skips the size read and
    // width-only resizes do not rebuild Home.
    final scale = isDesktopPlatform
        ? 1.32
        : responsiveScale(context: context, min: 0.82, max: 1.32);
    final textScale = effectiveTextScale(context);
    final size = 145 * scale * (1 + (textScale - 1) * 0.12);
    // Landscape tablets are short: one carousel row should not take over a
    // third of the screen. Portrait and phone heights never reach this cap.
    final heightCap = MediaQuery.heightOf(context) * 0.24;
    return size < heightCap ? size : heightCap;
  }

  /// Whether Home takes its tablet type sizes (a shortest side of at least
  /// 600). A Material desktop pane is always wider than that (an 800 window
  /// less the collapsed rail, or a 1200 window less the expanded rail and
  /// the inspector beside it), so only its height counts there.
  bool _usesTabletSizes(BuildContext context) =>
      isDesktopPlatform && !context.isMosix
      ? MediaQuery.heightOf(context) >= 600
      : MediaQuery.sizeOf(context).shortestSide >= 600;

  /// The square artwork of an explore card. Each card pads 6 on both sides,
  /// so the artwork takes the width that is left rather than the full card.
  double _exploreCoverSize(BuildContext context) =>
      _exploreCardSize(context) - 12;

  double _exploreSectionHeight(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tablet = _usesTabletSizes(context);
    // The gap, the title and the artist, as _buildExploreItem sets them.
    final caption =
        8 +
        textLineHeight(
          context,
          tablet ? textTheme.titleMedium : textTheme.bodyMedium,
          14,
        ) +
        textLineHeight(
          context,
          textTheme.bodySmall?.copyWith(fontSize: tablet ? 14 : 12),
          12,
        ) +
        4;
    return _exploreCoverSize(context) + math.max(58, caption.ceilToDouble());
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (_showsSearch) _listenForSearch();
    _first.addListener(_onFirstHome);
  }

  /// The page does not scroll while the places stand in for its sections.
  void _onFirstHome() {
    if (_firstHolds == _first.holds) return;
    setState(() => _firstHolds = _first.holds);
    if (_firstHolds && _homeScrollController.hasClients) {
      _homeScrollController.jumpTo(0);
    }
  }

  @override
  void didUpdateWidget(HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode == widget.mode) return;
    if (_showsSearch) {
      _listenForSearch();
    } else {
      _stopListeningForSearch();
    }
  }

  // The shell can keep both pages alive. Only Search needs to initialize
  // the search provider and follow extension and query changes.
  void _listenForSearch() {
    _urlController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(_onSearchFocusChanged);
    ShellNavigationService.searchRequests.addListener(_focusSearchFromShell);

    // Extensions may already be ready when Search opens.
    _scheduleFeedCheck();

    _trackStateSub = ref.listenManual<TrackState>(trackProvider, (
      previous,
      next,
    ) {
      _onTrackStateChanged(previous, next);
      if (previous != null &&
          previous.isLoading &&
          !next.isLoading &&
          next.error == null) {
        _navigateToDetailIfNeeded();
      }
    });

    _feedReadinessSub = ref.listenManual(
      extensionProvider.select(
        (state) => (
          ready: state.isInitialized,
          hasFeed: state.extensions.any((e) => e.enabled && e.hasHomeFeed),
        ),
      ),
      (previous, next) {
        final newFeed = next.hasFeed && previous?.hasFeed != true;
        if (newFeed || (next.ready && previous?.ready != true)) {
          _scheduleFeedCheck(forceRefresh: newFeed);
        }
      },
    );

    _defaultSearchTabSub = ref.listenManual<String>(
      settingsProvider.select((s) => s.defaultSearchTab),
      _onDefaultSearchTabChanged,
    );
  }

  void _stopListeningForSearch() {
    ShellNavigationService.searchRequests.removeListener(_focusSearchFromShell);
    _liveSearchDebounce?.cancel();
    _libraryQueryDebounce?.cancel();
    _trackStateSub.close();
    _feedReadinessSub.close();
    _defaultSearchTabSub.close();
    _urlController.removeListener(_onSearchChanged);
    _searchFocusNode.removeListener(_onSearchFocusChanged);
  }

  void _onDefaultSearchTabChanged(String? previous, String next) {
    if (_searchingLibrary || previous == next) return;
    final selectedSearchFilter = ref.read(
      trackProvider.select((s) => s.selectedSearchFilter),
    );
    if (selectedSearchFilter != null && selectedSearchFilter.isNotEmpty) return;

    final text = _urlController.text.trim();
    if (text.length < _minLiveSearchChars || looksLikeUrlOrSpotifyUri(text)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showsSearch || _urlController.text.trim() != text) {
        return;
      }
      _lastSearchQuery = null;
      _performSearch(text);
    });
  }

  // Extension discovery and initialization can finish in the same frame.
  // Keep the refresh request without starting a fetch it would cancel.
  void _scheduleFeedCheck({bool forceRefresh = false}) {
    _refreshFeed |= forceRefresh;
    if (_feedCheckQueued) return;
    _feedCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _feedCheckQueued = false;
      final refresh = _refreshFeed;
      _refreshFeed = false;
      if (!mounted || !_showsSearch) return;
      _fetchExploreIfNeeded(forceRefresh: refresh);
    });
  }

  void _fetchExploreIfNeeded({required bool forceRefresh}) {
    if (ref.read(settingsProvider).homeFeedProvider ==
        AppSettings.homeFeedProviderOff) {
      ref.read(exploreProvider.notifier).clear();
      return;
    }

    if (ref.read(homeFeedExtensionProvider) == null) return;
    final exploreState = ref.read(exploreProvider);
    if (forceRefresh || (!exploreState.hasContent && !exploreState.isLoading)) {
      ref
          .read(exploreProvider.notifier)
          .fetchHomeFeed(forceRefresh: forceRefresh);
    }
  }

  @override
  void dispose() {
    if (_showsSearch) _stopListeningForSearch();
    _first.dispose();
    _stageCover.dispose();
    _feedCover.dispose();
    _homeScrollController.dispose();
    _urlController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Map<String, (double, double)> _getThumbnailSizesByExtensionId(
    List<Extension> extensions,
  ) {
    final cached = _thumbnailSizesCache;
    if (cached != null &&
        identical(extensions, _thumbnailSizesExtensionsCache)) {
      return cached;
    }

    final map = <String, (double, double)>{
      for (final extension in extensions)
        if (extension.searchBehavior != null)
          extension.id: extension.searchBehavior!.getThumbnailSize(
            defaultSize: 56,
          ),
    };
    _thumbnailSizesExtensionsCache = extensions;
    _thumbnailSizesCache = map;
    return map;
  }

  HomeSearchResultBuckets _getSearchResultBuckets(List<Track> tracks) {
    if (!identical(tracks, _searchBucketsSourceTracks)) {
      _searchBucketsCache = bucketHomeSearchResults(tracks);
      _searchBucketsSourceTracks = tracks;
    }
    return _searchBucketsCache!.sorted(_searchSortOption);
  }

  void _onSearchFocusChanged() {
    if (_searchFocusNode.hasFocus) _recentOpenGeneration++;
    // The Mosix desktop Search page shows recent items independently of
    // focus. Let TextField handle its cursor/keyboard without rebuilding the
    // entire results page each time navigation focuses or unfocuses it.
    if (_offersLibraryScope) return;
    // With the submitted results still in view, focus changes only the
    // cursor. Leave the results and the field's Clear action in place.
    if (_activeSearchInput == _lastSearchText &&
        ref.read(trackProvider).tracks.isNotEmpty) {
      if (!_searchFocusNode.hasFocus) {
        ref.read(trackProvider.notifier).setShowingRecentAccess(false);
      }
      return;
    }
    if (mounted) {
      setState(() {});
    }
    if (_searchFocusNode.hasFocus) {
      ref.read(trackProvider.notifier).setShowingRecentAccess(true);
    }
  }

  bool _searchFocusScheduled = false;

  void _focusSearchFromShell() {
    if (!_showsSearch || _searchFocusScheduled) return;
    _searchFocusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusScheduled = false;
      if (!mounted ||
          !_showsSearch ||
          !TickerMode.getValuesNotifier(context).value.enabled) {
        return;
      }
      final query = ShellNavigationService.takePendingSearchQuery();
      if (_homeScrollController.hasClients) _homeScrollController.jumpTo(0);
      if (ShellNavigationService.takePendingIdentify()) {
        unawaited(_openMusicRecognition());
        return;
      }
      if (query == null) {
        _searchFocusNode.requestFocus();
        return;
      }
      // Shell requests are text searches only, even when the input looks
      // like a URL. Use submit's minimum length, including two-letter names.
      _libraryQueryDebounce?.cancel();
      if (_searchesLibrary) {
        setState(() {
          _searchesLibrary = false;
          _libraryQuery = '';
        });
      }
      _urlController.text = query;
      _liveSearchDebounce?.cancel();
      _searchFocusNode.unfocus();
      if (query.length >= _minSubmitSearchChars) {
        unawaited(_performSearch(query));
      }
    });
  }

  void _onTrackStateChanged(TrackState? previous, TrackState next) {
    if (next.error != null) {
      // Failed requests must remain retryable without changing the search text.
      _lastSearchQuery = null;
    }
    if (!identical(previous?.tracks, next.tracks)) {
      // Home stays alive across tabs. Empty/loading/error branches can skip
      // result building, so release the previous search's derived lists here.
      _searchBucketsSourceTracks = null;
      _searchBucketsCache = null;
      _historySnapshot.clear();
    }
    if (previous != null &&
        !next.hasContent &&
        !next.hasSearchText &&
        !next.isLoading &&
        _urlController.text.isNotEmpty &&
        !_searchFocusNode.hasFocus) {
      _urlController.clear();
    }
  }

  bool _isLiveSearchEnabled() {
    final extState = ref.read(extensionProvider);
    if (!extState.isInitialized && extState.error == null) return true;
    return ref.read(_searchExtensionProvider)?.id.isNotEmpty ?? false;
  }

  void _onSearchChanged() {
    final text = _urlController.text.trim();
    // A selection change alone should keep the current results.
    if (text == _lastSearchText) return;
    _recentOpenGeneration++;
    final wasEmpty = _lastSearchText.isEmpty;
    _lastSearchText = text;

    ref.read(trackProvider.notifier).setSearchText(text.isNotEmpty);

    if (text.isEmpty) {
      _liveSearchDebounce?.cancel();
      _libraryQueryDebounce?.cancel();
      _libraryQuery = '';
      _activeSearchInput = null;
      _lastSearchQuery = null;
      if (!_isResettingSearchSurface) {
        _resetSearchSurface(clearText: false);
      }
      return;
    }

    // The first character replaces the empty field's actions with Clear.
    if (wasEmpty) setState(() {});

    if (_searchingLibrary) {
      _libraryQueryDebounce?.cancel();
      _libraryQueryDebounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted && _urlController.text.trim() == text) {
          setState(() => _libraryQuery = text);
        }
      });
      return;
    }

    if (_activeSearchInput != null && _activeSearchInput != text) {
      _activeSearchInput = null;
    }

    // The sleeves say at once that these words are being looked for.
    if (_showsSleeves && _willSearch(text) != _sleevesPending) setState(() {});

    if (text.length >= _minLiveSearchChars && _isLiveSearchEnabled()) {
      if (looksLikeUrlOrSpotifyUri(text)) return;

      _liveSearchDebounce?.cancel();
      _liveSearchDebounce = Timer(_liveSearchDelay, () {
        if (mounted && _urlController.text.trim() == text) {
          _executeLiveSearch(text);
        }
      });
    }
  }

  Future<void> _executeLiveSearch(String query) async {
    if (!mounted || _urlController.text.trim() != query) return;
    // The provider cancels the preceding native request and rejects stale
    // results. Let the latest debounced input reach that cancellation path.
    await _performSearch(query);
  }

  Future<void> _performSearch(String query, {String? filterOverride}) async {
    final generation = ++_searchGeneration;
    final extState = ref.read(extensionProvider);
    if (!extState.isInitialized && extState.error == null) {
      await ref.read(extensionProvider.notifier).waitForInitialization();
    }
    if (!mounted || generation != _searchGeneration) return;

    final settings = ref.read(settingsProvider);
    final extension = ref.read(_searchExtensionProvider);
    final searchProvider = extension?.id;
    final selectedFilter = HomeSearchProviderPolicy.requestFilter(
      filterOverride ?? ref.read(trackProvider).selectedSearchFilter,
      settings.defaultSearchTab,
      extension,
    );

    final searchKey =
        '${searchProvider ?? 'default'}:$query:${selectedFilter ?? 'all'}';
    if (_lastSearchQuery == searchKey) {
      ref.read(trackProvider.notifier).setSearchText(query.trim().isNotEmpty);
      // Enter can confirm a live search whose results are already showing.
      // Only a query edited away and back needs to become active again.
      if (_activeSearchInput != query) {
        setState(() => _activeSearchInput = query);
      }
      return;
    }
    _lastSearchQuery = searchKey;
    _activeSearchInput = query;
    _searchSortOption = HomeSearchSortOption.defaultOrder;
    ref.read(trackProvider.notifier).setSearchText(query.trim().isNotEmpty);

    if (searchProvider != null && searchProvider.isNotEmpty) {
      await ref
          .read(trackProvider.notifier)
          .customSearch(
            searchProvider,
            query,
            options: selectedFilter == null ? null : {'filter': selectedFilter},
            selectedFilter: selectedFilter,
          );
    } else {
      await ref
          .read(trackProvider.notifier)
          .search(query, filterOverride: selectedFilter);
    }
    if (mounted && generation == _searchGeneration) {
      ref.read(settingsProvider.notifier).setHasSearchedBefore();
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    if (data?.text?.trim().isEmpty ?? true) {
      showAppSnackBar(context, content: Text(context.l10n.searchPasteEmpty));
      return;
    }
    if (data?.text != null) {
      _urlController.text = data!.text!;
      final text = data.text!.trim();
      if (looksLikeUrlOrSpotifyUri(text)) {
        _fetchMetadata();
      }
    }
  }

  void _clearAndRefresh() {
    _resetSearchSurface();
    if (isDesktopPlatform) _searchFocusNode.requestFocus();
  }

  void _resetSearchSurface({bool clearText = true}) {
    if (_isResettingSearchSurface) return;
    _isResettingSearchSurface = true;
    try {
      _liveSearchDebounce?.cancel();
      _searchGeneration++;
      _lastSearchQuery = null;
      _activeSearchInput = null;
      // Under the sleeves an emptied field still waits for other words.
      if (!isDesktopPlatform && (clearText || !_showsSleeves)) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      if (clearText && _urlController.text.isNotEmpty) {
        _urlController.clear();
      }
      ref.read(trackProvider.notifier).clear();
      if (mounted) setState(() {});
    } finally {
      _isResettingSearchSurface = false;
    }
  }

  Future<void> _fetchMetadata() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    if (looksLikeUrlOrSpotifyUri(url)) {
      await ref.read(trackProvider.notifier).fetchFromUrl(url);
      final trackState = ref.read(trackProvider);
      if (trackState.error != null && mounted) {
        final l10n = context.l10n;
        final errorMsg = trackState.error!;
        final isRateLimit = isRateLimitMessage(errorMsg);
        final displayMessage = errorMsg == 'url_not_recognized'
            ? l10n.errorUrlNotRecognizedMessage
            : isRateLimit
            ? l10n.errorRateLimitedMessage
            : l10n.errorUrlFetchFailed;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(displayMessage),
            // Retrying an unrecognized URL is deterministic; skip the action.
            action: errorMsg == 'url_not_recognized'
                ? null
                : SnackBarAction(
                    label: l10n.dialogRetry,
                    onPressed: _fetchMetadata,
                  ),
          ),
        );
        ref.read(trackProvider.notifier).clear();
      } else {
        _navigateToDetailIfNeeded();
      }
    } else {
      await ref.read(trackProvider.notifier).search(url);
    }
    ref.read(settingsProvider.notifier).setHasSearchedBefore();
  }

  void _navigateToDetailIfNeeded() {
    final trackState = ref.read(trackProvider);

    if (trackState.podcastUrl case final url?) {
      openPodcastShow(context, url);
      ref.read(trackProvider.notifier).clear();
      _urlController.clear();
      return;
    }
    if (trackState.albumId != null &&
        trackState.albumName != null &&
        trackState.tracks.isNotEmpty) {
      final extensionId = trackState.searchExtensionId;
      pushPage<void>(
        context,
        (context) => AlbumScreen(
          albumId: trackState.albumId!,
          albumName: trackState.albumName!,
          description: trackState.albumDescription,
          coverUrl: trackState.coverUrl,
          tracks: trackState.tracks,
          extensionId: extensionId,
        ),
      );
      ref.read(trackProvider.notifier).clear();
      _urlController.clear();
      return;
    }

    if (trackState.playlistName != null && trackState.tracks.isNotEmpty) {
      final playlistProviderId = trackState.searchExtensionId ?? 'spotify';
      ref
          .read(recentAccessProvider.notifier)
          .recordPlaylistAccess(
            id: trackState.playlistId ?? trackState.playlistName!,
            name: trackState.playlistName!,
            imageUrl: trackState.coverUrl,
            providerId: playlistProviderId,
          );

      pushPage<void>(
        context,
        (context) => PlaylistScreen(
          playlistName: trackState.playlistName!,
          coverUrl: trackState.coverUrl,
          tracks: trackState.tracks,
          playlistId: trackState.playlistId,
          metadataProviderId: playlistProviderId,
          recommendedService:
              trackState.searchExtensionId ?? trackState.searchSource,
        ),
      );
      ref.read(trackProvider.notifier).clear();
      _urlController.clear();
      return;
    }

    if (trackState.artistId != null &&
        trackState.artistName != null &&
        trackState.artistAlbums != null) {
      final extensionId = trackState.searchExtensionId;
      pushPage<void>(
        context,
        (context) => ArtistScreen(
          artistId: trackState.artistId!,
          artistName: trackState.artistName!,
          coverUrl: trackState.coverUrl,
          headerImageUrl: trackState.headerImageUrl,
          headerVideoUrl: trackState.headerVideoUrl,
          headerLogoUrl: trackState.headerLogoUrl,
          concerts: trackState.artistConcerts,
          albumsNext: trackState.artistAlbumsNext,
          albums: trackState.artistAlbums!,
          topTracks: trackState.artistTopTracks,
          extensionId: extensionId,
        ),
      );
      ref.read(trackProvider.notifier).clear();
      _urlController.clear();
      return;
    }
  }

  void _downloadTrack(int index, {bool forceQualityPicker = false}) {
    final trackState = ref.read(trackProvider);
    if (index >= 0 && index < trackState.tracks.length) {
      final track = trackState.tracks[index];
      downloadSingleTrack(
        context,
        ref,
        track,
        recommendedService:
            trackState.searchExtensionId ?? trackState.searchSource,
        forceQualityPicker: forceQualityPicker,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final searchText = _showsSearch ? _urlController.text.trim() : '';
    final hasSearchInput = searchText.isNotEmpty;
    // Results of a typed query outlive the field when nothing cleared them
    // with it; under an empty field they are dropped, never shown.
    final staleResults =
        _showsSearch &&
        !hasSearchInput &&
        ref.watch(trackProvider.select((s) => s.hasSearchText));
    if (staleResults) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _urlController.text.trim().isEmpty) {
          _resetSearchSurface(clearText: false);
        }
      });
    }
    final showsResultState = _showsSearch && !staleResults;
    final hasActualResults =
        showsResultState &&
        ref.watch(trackProvider.select((s) => s.tracks.isNotEmpty));
    final isLoading =
        showsResultState && ref.watch(trackProvider.select((s) => s.isLoading));
    final searchError = showsResultState
        ? ref.watch(trackProvider.select((s) => s.error))
        : null;
    final searchExtension = _showsSearch
        ? ref.watch(_searchExtensionProvider)
        : null;
    final extensionReadiness = _showsSearch
        ? ref.watch(
            extensionProvider.select(
              (s) => (isInitialized: s.isInitialized, error: s.error),
            ),
          )
        : (isInitialized: true, error: null);

    final colorScheme = Theme.of(context).colorScheme;
    final isSearchFocused = _showsSearch && _searchFocusNode.hasFocus;
    // A short query already searched with Enter shows its results.
    final hasShortSearchInput =
        hasSearchInput &&
        searchText.length < _minLiveSearchChars &&
        _activeSearchInput != searchText;
    final hasSearchError = hasSearchInput && searchError != null;
    final hasActiveSearchSurface =
        hasSearchInput &&
        (_activeSearchInput == searchText ||
            hasActualResults ||
            isLoading ||
            hasSearchError);
    final showEmptySearchResult =
        hasActiveSearchSurface &&
        !hasActualResults &&
        !isLoading &&
        searchError == null;
    final screenHeight = MediaQuery.heightOf(context);

    final isSearchProviderLoading =
        !extensionReadiness.isInitialized && extensionReadiness.error == null;
    final searchToolbar = _offersLibraryScope;
    final canShowRecentAccess =
        _showsSearch &&
        !isLoading &&
        (hasShortSearchInput || !hasActiveSearchSurface);
    final sleeves = _showsSleeves =
        _showsSearch && _searchAsSleeves(context, ref);
    // A late feed changes the empty page or recents, never a submitted result.
    // Under the sleeves the feed waits where it was.
    final followFeed =
        _showsSearch && (sleeves || !hasSearchInput || canShowRecentAccess);
    final hasExploreContent =
        followFeed &&
        ref.watch(exploreProvider.select((s) => s.sections.isNotEmpty));
    final explorePending =
        followFeed &&
        ref.watch(
          exploreProvider.select(
            (s) => s.isLoading || (s.lastFetched == null && s.error == null),
          ),
        );
    final hasHomeFeedExtension =
        followFeed && ref.watch(homeFeedExtensionProvider) != null;
    final homeFeedDisabled =
        followFeed &&
        ref.watch(
          settingsProvider.select(
            (s) => s.homeFeedProvider == AppSettings.homeFeedProviderOff,
          ),
        );
    // Search opens on the feed when one shows or may still arrive. The
    // Mosix desktop page turns it into Browse tiles instead.
    final feedExpected =
        _showsSearch &&
        !searchToolbar &&
        !homeFeedDisabled &&
        (hasExploreContent ||
            isSearchProviderLoading ||
            (hasHomeFeedExtension && explorePending));
    // Nothing to search with and nothing to browse: the page says so.
    final nothingToSearch =
        _showsSearch &&
        !searchToolbar &&
        !isSearchProviderLoading &&
        searchExtension == null &&
        !hasHomeFeedExtension &&
        !hasExploreContent;
    // Recent searches wait for the field while a feed fills the page; without
    // one, and on the Mosix desktop page, they are what Search opens on.
    // Only follow the flag for Back while recent items can appear. Clearing
    // it as the keyboard closes must leave an answered search in place.
    final showRecentAccess =
        canShowRecentAccess &&
        (searchToolbar ||
            isSearchFocused ||
            (!feedExpected && !nothingToSearch) ||
            ref.watch(trackProvider.select((s) => s.isShowingRecentAccess)));
    final hasResults =
        hasSearchInput || hasActualResults || isLoading || showRecentAccess;
    final showExplore =
        feedExpected &&
        !hasActualResults &&
        !isLoading &&
        !hasActiveSearchSurface &&
        !showRecentAccess &&
        hasExploreContent;
    // Unknown extensions and an unresolved first feed are loading states,
    // not evidence that Search has nothing to open on.
    final showExploreLoading =
        feedExpected &&
        !hasActualResults &&
        !isLoading &&
        !hasActiveSearchSurface &&
        !showRecentAccess &&
        !hasExploreContent;
    // Only Search asks for a search provider. Home works without one, so
    // it never stops at this prompt.
    final showEmptyHomeState = nothingToSearch && !hasResults;
    // A feed that failed with nothing cached says so above the recents,
    // with Retry and pull to refresh.
    final showFeedError =
        hasHomeFeedExtension &&
        !homeFeedDisabled &&
        !searchToolbar &&
        !hasExploreContent &&
        (sleeves || !hasSearchInput) &&
        ref.watch(
          exploreProvider.select((s) => s.error != null && !s.isLoading),
        );
    final showLibraryResults = _searchingLibrary && hasSearchInput;
    // The library scope waits for input before showing local matches.
    final showLibraryPrompt = _searchingLibrary && !hasSearchInput;
    // A section opening or closing moves everything below it, as much as a
    // screen at a time, so it stops at its size: Material's standard spatial
    // spring, whose overshoot is a thousandth of the travel, and Mosix's
    // spring. Reduced motion resizes at once.
    final sectionMotion = AppMotion.surface(context);
    // The Material Home greets in its header; the Mosix style keeps its
    // navigation title.
    final greetsInHeader = _showsHome && !context.isMosix;
    final greeting = greetsInHeader
        ? homeGreeting(
            context.l10n,
            hour: ref.watch(greetingHourProvider),
            name: ref.watch(userProfileNameProvider),
          )
        : null;

    if (hasActualResults &&
        hasSearchInput &&
        !isSearchFocused &&
        ref.read(trackProvider).isShowingRecentAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(trackProvider.notifier).setShowingRecentAccess(false);
        }
      });
    }

    // TV and Mosix keep the plain message.
    final hasFirstHome = _showsHome && _homeRefreshed(context);
    // A computer's lies over the whole page, with its greeting.
    final firstDesk = hasFirstHome && isDesktopPlatform;
    final crashNotice =
        firstDesk &&
        _firstHolds &&
        ref.watch(appCrashProvider.select((s) => s.value != null));
    // The pictures a page opens with colour all of it.
    final feedTints = _showsSearch && _plainSearchRows(context);
    // The Material Home folds into the list that arranges it.
    Widget folding(Widget child) {
      if (!hasFirstHome) return child;
      final page = _HomeFoldHost(scroll: _homeScrollController, child: child);
      if (!firstDesk) return page;
      return Stack(
        fit: StackFit.expand,
        children: [
          page,
          Column(
            children: [
              if (crashNotice)
                Padding(
                  padding: EdgeInsets.only(
                    top: desktopTitleBarHeightFor(context),
                  ),
                  child: const AppCrashBanner(),
                ),
              Expanded(
                key: const ValueKey('home-first'),
                child: _HomeFirst(controller: _first, desk: true),
              ),
            ],
          ),
        ],
      );
    }

    List<Widget> contentSlivers() => [
      if (hasActiveSearchSurface && !showRecentAccess && !showLibraryResults)
        _buildSearchFilterSliver(colorScheme),
      if (showFeedError)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16 + homeContentInset(context),
              8,
              16 + homeContentInset(context),
              8,
            ),
            child: ErrorCard(
              inline: true,
              error: context.l10n.searchFeedLoadFailed,
              colorScheme: colorScheme,
              onRetry: () => ref.read(exploreProvider.notifier).refresh(),
            ),
          ),
        ),
      if (showRecentAccess && !showLibraryResults && !showLibraryPrompt)
        _buildRecentAccessSliver(colorScheme: colorScheme),
      if (showLibraryResults) _buildLibrarySearchSliver(),
      if (showLibraryPrompt) _buildLibraryPromptSliver(),
      if (searchToolbar &&
          !hasSearchInput &&
          !_searchingLibrary &&
          !homeFeedDisabled)
        _buildBrowseSliver(),
      if (hasFirstHome && !firstDesk) _HomeFirst(controller: _first),
      if (_showsHome) _buildHomeSectionsSliver(sectionMotion),
      if (showExplore) _buildExploreSliver(colorScheme: colorScheme),
      if (showExploreLoading) _buildExploreLoadingSliver(),
      // Left out when empty, so no skeleton shows under recents that leave.
      if (showsResultState &&
          !showLibraryResults &&
          (hasActiveSearchSurface ||
              hasActualResults ||
              isLoading ||
              searchError != null))
        _buildSearchResultsSliver(
          colorScheme: colorScheme,
          hasActiveSearchSurface: hasActiveSearchSurface,
          showEmptySearchResult: showEmptySearchResult,
        ),
    ];
    final page = GestureDetector(
      onTap: () {
        if (_searchFocusNode.hasFocus) {
          _searchFocusNode.unfocus();
        }
        // A tap beside an empty field leaves recent searches for the feed.
        if (_showsSearch && _urlController.text.trim().isEmpty) {
          ref.read(trackProvider.notifier).setShowingRecentAccess(false);
        }
      },
      behavior: HitTestBehavior.translucent,
      child: Scaffold(
        // The stage's cover colours the page below it.
        backgroundColor: feedTints || (_showsHome && _homeRefreshed(context))
            ? Colors.transparent
            : null,
        body: sleeves
            ? _buildSleevesPage(
                sectionMotion: sectionMotion,
                colorScheme: colorScheme,
                searchText: searchText,
                shortInput: hasShortSearchInput && !isLoading,
                hasResults: hasActualResults,
                isLoading: isLoading,
                error: searchError,
                feedExpected: feedExpected,
                hasFeed: feedExpected && hasExploreContent,
                nothingToSearch: nothingToSearch,
                showFeedError: showFeedError,
              )
            : folding(
                AppRefreshIndicator(
                  onRefresh: () => ref.read(exploreProvider.notifier).refresh(),
                  notificationPredicate: (notification) =>
                      showExplore || showFeedError,
                  child: CustomScrollView(
                    controller: _homeScrollController,
                    physics: hasFirstHome && _firstHolds
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      if (searchToolbar)
                        ..._buildDesktopSearchToolbarSlivers(searchExtension)
                      else if (greeting != null && _homeDesktop(context))
                        _HomeCoversHeader(greeting: greeting)
                      else
                        _buildHeaderSliver(greeting: greeting),
                      if (firstDesk && greeting != null)
                        SliverToBoxAdapter(
                          child: _HomeReadingLine(greeting: greeting),
                        ),
                      if (_showsHome)
                        SteadySliverBox(
                          child: firstDesk
                              ? const HomeFirstEntrance(
                                  delay: .3,
                                  child: _HomeStatusLine(),
                                )
                              : const _HomeStatusLine(),
                        ),
                      AppRefreshIndicator.sliver(
                        enabled: showExplore || showFeedError,
                      ),
                      if (_showsHome && !crashNotice)
                        const SliverToBoxAdapter(child: AppCrashBanner()),
                      if (_showsSearch && !searchToolbar)
                        _buildSearchBarSliver(),
                      _buildHomeIntroSliver(
                        sectionMotion: sectionMotion,
                        colorScheme: colorScheme,
                        screenHeight: screenHeight,
                        showEmptyHomeState: showEmptyHomeState,
                      ),
                      // Material Search dissolves between its feed, the
                      // recents and the results.
                      if (feedTints)
                        LoadedSliverFadeIn(
                          key: const ValueKey('search-stage'),
                          loading: false,
                          stage: (
                            showRecentAccess,
                            showExplore,
                            showExploreLoading,
                            hasActiveSearchSurface,
                          ),
                          sliver: SliverMainAxisGroup(
                            slivers: contentSlivers(),
                          ),
                        )
                      else
                        ...contentSlivers(),
                      const NavBarSliverSpacer(),
                    ],
                  ),
                ),
              ),
      ),
    );
    // A search request may arrive while another page still covers Search.
    // Check again when it appears, without rebuilding the results on
    // every tab change or route transition.
    final content = Builder(
      builder: (context) {
        if (_showsSearch &&
            TickerMode.valuesOf(context).enabled &&
            ShellNavigationService.hasPendingSearchQuery) {
          _focusSearchFromShell();
        }
        return page;
      },
    );
    if (feedTints) {
      final shown = showExplore && !(sleeves && hasSearchInput);
      return ValueListenableBuilder(
        valueListenable: _feedCover,
        child: content,
        builder: (context, cover, child) =>
            CollectionTint(source: shown ? cover : null, child: child!),
      );
    }
    if (!_showsHome || !_homeRefreshed(context)) return content;
    final home = CoverKickHost(
      child: hasFirstHome
          ? HomeFirstScope(controller: _first, child: content)
          : content,
    );
    return ValueListenableBuilder(
      valueListenable: _stageCover,
      child: home,
      // A computer's page takes its colour as the places leave.
      builder: (context, cover, child) => CollectionTint(
        source: firstDesk && _firstHolds ? null : cover,
        child: child!,
      ),
    );
  }

  void _setSearchScope({required bool library}) {
    if (_searchesLibrary == library) return;
    final text = _urlController.text.trim();
    _liveSearchDebounce?.cancel();
    _libraryQueryDebounce?.cancel();
    setState(() {
      _searchesLibrary = library;
      _libraryQuery = library ? text : '';
    });
    if (library) {
      // Online results for the same words would only flash back later.
      _searchGeneration++;
      _lastSearchQuery = null;
      _activeSearchInput = null;
      ref.read(trackProvider.notifier).clear();
      ref.read(trackProvider.notifier).setSearchText(text.isNotEmpty);
    } else if (text.length >= _minLiveSearchChars &&
        !looksLikeUrlOrSpotifyUri(text)) {
      _performSearch(text);
    }
  }

  /// Centers the search field with the scope control at the trailing edge.
  List<Widget> _buildDesktopSearchToolbarSlivers(Extension? extension) {
    final online = extension?.displayName ?? context.l10n.librarySourceOnline;
    // Equal segments, each hugging the longer label.
    final labelStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    double labelWidth(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final scopeWidth =
        (2 *
                    (math.max(
                          labelWidth(online),
                          labelWidth(context.l10n.navLibrary),
                        ) +
                        24) +
                6)
            .clamp(150.0, 260.0);
    const gap = 16.0;
    final scope = SizedBox(
      width: scopeWidth,
      child: MosixSegmentedControl(
        key: const ValueKey('search-scope'),
        compact: true,
        labels: [online, context.l10n.navLibrary],
        selectedIndex: _searchesLibrary ? 1 : 0,
        onChanged: (index) => _setSearchScope(library: index == 1),
      ),
    );
    // Mosix sets the controls in the 52pt toolbar row, as the reference app
    // does. Material keeps them below the window's title bar row.
    final mosix = context.isMosix;
    final titleBarInset = !mosix && desktopTitleBarInContentFor(context)
        ? desktopTitleBarHeightFor(context)
        : 0.0;
    final side = mosix ? 8.0 : 24.0;
    // The window buttons hold the row's end where the app draws them.
    final buttonRoom = DesktopWindowButtonRoom.trailingOf(context);
    final end = math.max(side, buttonRoom);
    const narrowestField = 280.0;
    double centeredFieldFor(double width, {required bool besideScope}) =>
        math.min(
          mosix ? 462.0 : 480.0,
          width - 2 * (end + (besideScope ? scopeWidth + gap : 0)),
        );
    // A narrow window gives the row to the field, and the scope control
    // its own line in the page.
    bool scopeInPage(double width) =>
        buttonRoom > 0 &&
        centeredFieldFor(width, besideScope: true) < narrowestField;
    return [
      SliverAppBar(
        pinned: true,
        automaticallyImplyLeading: false,
        toolbarHeight: mosix ? 52 : titleBarInset + 60,
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: LayoutBuilder(
          builder: (context, constraints) {
            final beside = !scopeInPage(constraints.maxWidth);
            final centeredField = centeredFieldFor(
              constraints.maxWidth,
              besideScope: beside,
            );
            if (centeredField < narrowestField) {
              // A narrow window has no room to center the field.
              return Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  side,
                  titleBarInset,
                  end,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(child: _buildSearchBar()),
                    if (beside) ...[const SizedBox(width: gap), scope],
                  ],
                ),
              );
            }
            return Padding(
              padding: EdgeInsets.only(top: titleBarInset),
              child: Stack(
                children: [
                  Center(
                    child: SizedBox(
                      width: centeredField,
                      child: _buildSearchBar(),
                    ),
                  ),
                  if (beside)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(end: end),
                        child: scope,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      if (buttonRoom > 0)
        SliverLayoutInfoBuilder(
          select: (constraints) => scopeInPage(constraints.crossAxisExtent),
          builder: (context, inPage) => SliverToBoxAdapter(
            child: inPage
                ? Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Center(child: scope),
                  )
                : null,
          ),
        ),
    ];
  }

  Widget _buildLibraryPromptSliver() {
    final colorScheme = Theme.of(context).colorScheme;
    // A computer prompts in a short gray line, without an illustration.
    if (searchMosixDesktop(context)) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 96),
            child: _SearchDesktopNotice(
              title: context.l10n.searchLibraryPrompt,
            ),
          ),
        ),
      );
    }
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                Icons.search,
                size: 64,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.searchLibraryPrompt,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLibrarySearchSliver() {
    return LibrarySearchResults(
      query: _libraryQuery,
      shelves: true,
      onOpenArtist: (artist) =>
          pushPage<void>(context, (_) => LibraryArtistScreen(artist: artist)),
    );
  }

  Widget _buildHeaderSliver({required String? greeting}) {
    return AppSliverHeader.tabRoot(
      alignToContent: true,
      contentInset: homeContentInset(context),
      title: widget.mode == HomeTabMode.search
          ? context.l10n.mosixSearch
          : greeting ?? context.l10n.homeTitle,
      // A phone's Home starts with the app's mark, which turns into the
      // tab's name in the bar once the greeting has scrolled away.
      markTitle: greeting == null ? null : context.l10n.homeTitle,
      // Mosix on Home and on Search, so the profile keeps its place from tab
      // to tab; Material on Home while Settings has no tab. The desktop
      // sidebar's account row already opens the profile.
      titleTrailing:
          !isDesktopPlatform &&
              (context.isMosix ||
                  (_showsHome &&
                      !shellSettingsIsTab(
                        mosix: false,
                        showRadio: ref.watch(
                          settingsProvider.select((s) => s.showsRadioTab),
                        ),
                      )))
          ? const HomeProfileButton()
          : null,
    );
  }

  Widget _buildHomeIntroSliver({
    required AppMotionSpec sectionMotion,
    required ColorScheme colorScheme,
    required double screenHeight,
    required bool showEmptyHomeState,
  }) {
    Widget section(double? room) => SliverToBoxAdapter(
      child: _resizeSection(
        // A provider installed offscreen replaces the empty panel without
        // carrying its height into the first frame after it.
        key: ValueKey(showEmptyHomeState),
        sectionMotion,
        // The greeting leads straight into Home's sections; only a Search
        // page with nothing to search explains itself here.
        !showEmptyHomeState
            ? const SizedBox.shrink()
            : _buildEmptyHomeState(
                colorScheme: colorScheme,
                screenHeight: screenHeight,
                room: room,
              ),
      ),
    );
    if (!showEmptyHomeState || context.isMosix || isDesktopPlatform) {
      return section(null);
    }
    // Material centres the panel in the room left under the field and
    // above the floating chrome, at any Interface size.
    return SliverLayoutInfoBuilder<double>(
      select: (constraints) =>
          constraints.viewportMainAxisExtent -
          constraints.precedingScrollExtent,
      builder: (context, room) => section(room - context.navBarBottomInset),
    );
  }

  Widget _buildSearchBarSliver() {
    final side = searchSectionEdge(context);
    return SliverToBoxAdapter(
      child: Padding(
        // Centered with the search results on tablets.
        padding: EdgeInsets.fromLTRB(side, 8, side, 8),
        child: _buildSearchBar(),
      ),
    );
  }

  Widget _buildSearchFilterSliver(ColorScheme colorScheme) {
    return _buildSearchWidthSliver(
      (context, wide) => Consumer(
        builder: (context, ref, _) {
          final (:behavior, :selected) = ref.watch(_searchFiltersProvider);
          // Wide results keep Sort and the view button here, clear of each
          // section's Show all.
          // A Mosix computer keeps one compact bar at every width.
          final mosixDesktop = searchMosixDesktop(context);
          final showTools =
              (wide || mosixDesktop) &&
              ref.watch(trackProvider.select((s) => s.tracks.isNotEmpty));
          final grid =
              showTools &&
              wide &&
              ref.watch(settingsProvider.select((s) => s.searchViewMode)) ==
                  'grid';
          // A wide touch bar keeps their room while a search loads.
          final toolsRoom = wide && !mosixDesktop;
          Widget? tools = showTools || toolsRoom
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: _buildSearchResultTools(
                    colorScheme,
                    showSortButton: true,
                    // Covers need a wide pane, so a narrow one has no toggle.
                    viewToggle: wide
                        ? _buildSearchViewToggle(grid: grid)
                        : null,
                  ),
                )
              : null;
          if (toolsRoom) {
            tools = StepSwap(
              value: showTools,
              step: 0,
              alignment: AlignmentDirectional.centerEnd,
              child: Visibility.maintain(visible: showTools, child: tools!),
            );
          }
          return SliverToBoxAdapter(
            // The compact menu keeps every filter reachable, even with no results.
            child: mosixDesktop
                ? _buildSearchBackBar(
                    colorScheme,
                    showBack: selected != 'all',
                    filters: behavior.filters,
                    selectedFilter: selected,
                    tools: tools,
                  )
                : _buildSearchFilterBar(
                    behavior.filters,
                    selected,
                    colorScheme,
                    tools: tools,
                  ),
          );
        },
      ),
    );
  }

  Widget _buildRecentAccessSliver({required ColorScheme colorScheme}) {
    return Consumer(
      builder: (context, ref, _) {
        final recentAccessView = ref.watch(recentAccessViewProvider);
        return _buildRecentAccess(recentAccessView, colorScheme);
      },
    );
  }

  Widget _buildHomeSectionsSliver(AppMotionSpec sectionMotion) {
    if (_homeDesktop(context)) {
      return _HomeSections(
        inset: _homeCoversStart,
        sliverMotion: sectionMotion,
        onStageFront: _followStage,
      );
    }
    final lazyShelves =
        !isDesktopPlatform && (context.isMosix || _homeRefreshed(context));
    // Mosix's sections add 8 to reach its page margin.
    final inset =
        (context.isMosix ? mosixPageMargin() - 8 : 16) +
        homeContentInset(context);
    final sections = _HomeSections(
      inset: inset,
      sliverMotion: lazyShelves ? sectionMotion : null,
      onStageFront: _followStage,
    );
    if (lazyShelves) return sections;
    return SliverToBoxAdapter(child: _resizeSection(sectionMotion, sections));
  }

  void _followStage(String? cover) => _stageCover.value = cover;

  /// Opens or closes the space a Home section takes. Sections stay where
  /// they are while the space below them opens or closes; centered, they
  /// would sink and rise as a section comes or goes (such as Continue
  /// listening when the player hides).
  static Widget _resizeSection(AppMotionSpec motion, Widget child, {Key? key}) {
    // A zero-length AnimatedSize re-dirties itself during layout.
    if (motion.duration == Duration.zero) {
      return KeyedSubtree(key: key, child: child);
    }
    return AnimatedSize(
      key: key,
      alignment: AlignmentDirectional.topStart,
      duration: motion.duration,
      curve: motion.curve,
      child: child,
    );
  }

  Widget _buildExploreSliver({required ColorScheme colorScheme}) {
    return Consumer(
      builder: (context, ref, _) {
        final exploreSections = ref.watch(
          exploreProvider.select((s) => s.sections),
        );
        if (_plainSearchRows(context)) {
          return FeedSectionsSliver(
            sections: exploreSections,
            host: _feedHost,
            edge: searchSectionEdge(context),
            onFront: (item) =>
                _feedCover.value = item == null ? null : feedCoverOf(item),
          );
        }
        // Home greets; the feed on Search opens with its first section.
        return SliverMainAxisGroup(
          slivers: _buildExploreSections(exploreSections, colorScheme),
        );
      },
    );
  }

  Widget _buildExploreLoadingSliver() {
    if (_plainSearchRows(context)) {
      return SliverToBoxAdapter(
        child: FeedSkeleton(edge: searchSectionEdge(context)),
      );
    }
    return SliverToBoxAdapter(
      child: ShimmerLoading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildExploreSectionSkeleton(isArtist: false),
            _buildExploreSectionSkeleton(isArtist: true),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultsSliver({
    required ColorScheme colorScheme,
    required bool hasActiveSearchSurface,
    required bool showEmptySearchResult,
  }) {
    return _buildSearchWidthSliver(
      (context, wide) => _buildSearchResultsConsumer(
        colorScheme: colorScheme,
        hasActiveSearchSurface: hasActiveSearchSurface,
        showEmptySearchResult: showEmptySearchResult,
        wide: wide,
      ),
    );
  }

  /// Builds a search sliver with whether the results are wide enough for
  /// covers, where Sort and the view button sit beside the filters.
  Widget _buildSearchWidthSliver(
    Widget Function(BuildContext context, bool wide) builder,
  ) {
    // Phones keep their rows in landscape too. Read here, since the select
    // below runs during layout.
    final coverLayoutAllowed =
        isDesktopPlatform || MediaQuery.sizeOf(context).shortestSide >= 600;
    final inset = homeContentInset(context);
    // Rebuilds only when the layout crosses the breakpoint, not on every
    // scroll frame.
    return SliverLayoutInfoBuilder<bool>(
      select: (constraints) =>
          coverLayoutAllowed &&
          constraints.crossAxisExtent - 2 * inset >= searchCoverLayoutMinWidth,
      builder: builder,
    );
  }

  /// [wide] offers the cover layout; the user's view mode picks it.
  Widget _buildSearchResultsConsumer({
    required ColorScheme colorScheme,
    required bool hasActiveSearchSurface,
    required bool showEmptySearchResult,
    required bool wide,
  }) {
    return Consumer(
      builder: (context, ref, _) {
        final coverLayout =
            wide &&
            ref.watch(settingsProvider.select((s) => s.searchViewMode)) ==
                'grid';
        final tracks = ref.watch(trackProvider.select((s) => s.tracks));
        final isLoading = ref.watch(trackProvider.select((s) => s.isLoading));
        final error = ref.watch(trackProvider.select((s) => s.error));
        final localLibrarySettings = ref.watch(
          settingsProvider.select(
            (s) => (s.localLibraryEnabled, s.localLibraryShowDuplicates),
          ),
        );
        final showLocalLibraryIndicator =
            localLibrarySettings.$1 && localLibrarySettings.$2;
        final hasResults =
            tracks.isNotEmpty ||
            isLoading ||
            error != null ||
            hasActiveSearchSurface;

        return SliverMainAxisGroup(
          slivers: coverLayout
              ? _buildWideSearchResults(
                  searchFilters: ref.watch(_searchFiltersProvider),
                  tracks: tracks,
                  isLoading: isLoading,
                  error: error,
                  colorScheme: colorScheme,
                  hasResults: hasResults,
                  showEmptySearchResult: showEmptySearchResult,
                  showLocalLibraryIndicator: showLocalLibraryIndicator,
                )
              : _buildSearchResults(
                  tracks: tracks,
                  isLoading: isLoading,
                  error: error,
                  colorScheme: colorScheme,
                  hasResults: hasResults,
                  showEmptySearchResult: showEmptySearchResult,
                  searchExtensionId: ref.watch(
                    trackProvider.select((s) => s.searchExtensionId),
                  ),
                  showLocalLibraryIndicator: showLocalLibraryIndicator,
                  thumbnailSizesByExtensionId: _getThumbnailSizesByExtensionId(
                    ref.watch(extensionProvider.select((s) => s.extensions)),
                  ),
                  toolsBesideFilters: wide,
                ),
        );
      },
    );
  }

  Widget _buildEmptyHomeState({
    required ColorScheme colorScheme,
    required double screenHeight,
    double? room,
  }) {
    final message = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: _buildNoSearchProviderMessage(colorScheme),
      ),
    );
    if (room == null) {
      return SizedBox(
        height: (screenHeight - 220).clamp(280.0, 520.0).toDouble(),
        child: message,
      );
    }
    // Fills [room]; a short room drops the badge first, and text taller
    // than the room keeps its height so the page scrolls to it.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(0, room)),
      child: IntrinsicHeight(child: message),
    );
  }

  /// "No search providers yet" with a way to the Extensions page; also
  /// stands in for an empty result that nothing could have searched.
  Widget _buildNoSearchProviderMessage(ColorScheme colorScheme) {
    if (searchMosixDesktop(context)) {
      return _SearchDesktopNotice(
        title: context.l10n.homeEmptyTitle,
        message: context.l10n.homeEmptySubtitle,
        actionIcon: Icons.extension_outlined,
        actionLabel: context.l10n.searchGetExtensions,
        onAction: () => _openExtensions(context),
      );
    }
    if (materialPhoneLayout(context)) {
      return EmptyState(
        icon: Icons.extension_outlined,
        title: context.l10n.homeEmptyTitle,
        message: context.l10n.homeEmptySubtitle,
        action: ExpressiveButton(
          tonal: true,
          onPressed: () => _openExtensions(context),
          icon: const Icon(Icons.extension_outlined),
          child: Text(context.l10n.searchGetExtensions),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.extension_outlined,
          size: 56,
          color: colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 16),
        Text(
          context.l10n.homeEmptyTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.l10n.homeEmptySubtitle,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        ExpressiveButton(
          onPressed: () => _openExtensions(context),
          icon: const Icon(Icons.extension_outlined),
          child: Text(context.l10n.searchGetExtensions),
        ),
      ],
    );
  }

  void _onEmbeddedCoverChanged() {
    if (!mounted || _embeddedCoverRefreshScheduled) return;
    _embeddedCoverRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _embeddedCoverRefreshScheduled = false;
      if (mounted) {
        setState(() {});
      }
    });
  }
}
