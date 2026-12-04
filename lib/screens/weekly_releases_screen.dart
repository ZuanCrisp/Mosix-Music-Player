import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mosix/controllers/clickable_metadata.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/weekly_releases_provider.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/nav_bar_inset.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_loading_indicator.dart';
import 'package:mosix/widgets/app_refresh_indicator.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/error_card.dart';
import 'package:mosix/widgets/settings_group.dart';

class WeeklyReleasesScreen extends ConsumerStatefulWidget {
  const WeeklyReleasesScreen({super.key, this.days = 7});

  final int days;

  @override
  ConsumerState<WeeklyReleasesScreen> createState() =>
      _WeeklyReleasesScreenState();
}

class _WeeklyReleasesScreenState extends ConsumerState<WeeklyReleasesScreen> {
  late int _days = widget.days;
  bool _refresh = false;

  Future<void> _reload() async {
    if (_refresh) return;
    setState(() => _refresh = true);
    try {
      await ref.refresh(weeklyReleasesProvider(true).future).then((_) {});
      if (mounted) ref.invalidate(weeklyReleasesProvider(false));
    } catch (_) {
      // The provider displays the failure without leaving refresh latched on.
    } finally {
      if (mounted) setState(() => _refresh = false);
    }
  }

  /// No period can help then, so the empty page says how to add artists.
  bool _noFavoriteArtists() => ref.watch(
    libraryCollectionsProvider.select(
      (s) => s.isLoaded && s.favoriteArtists.isEmpty,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(weeklyReleasesProvider(_refresh));
    return Scaffold(
      body: AppRefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            AppSliverHeader.page(title: context.l10n.weeklyReleases),
            AppRefreshIndicator.sliver(),
            // Centered at the reading width on tablets, under the title.
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: wideListInset(context)),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.weeklyReleasesDescription),
                          const SizedBox(height: 16),
                          SettingsSegmentedChoice<int>(
                            selected: _days,
                            onChanged: (days) => setState(() => _days = days),
                            semanticLabel: context.l10n.weeklyReleases,
                            options: [
                              for (final days in [7, 30])
                                SettingsSegmentOption(
                                  value: days,
                                  label: context.l10n.listeningStatsDays(days),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  ...feed.when(
                    loading: () => [
                      const SliverToBoxAdapter(
                        child: Center(child: AppLoadingIndicator()),
                      ),
                    ],
                    error: (_, _) => [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: ErrorCard(
                            // Nothing can be pulled with a mouse; Retry stays.
                            error: isDesktopPlatform
                                ? context.l10n.weeklyReleasesLoadErrorNoPull
                                : context.l10n.weeklyReleasesLoadError,
                            colorScheme: Theme.of(context).colorScheme,
                            onRetry: _reload,
                          ),
                        ),
                      ),
                    ],
                    data: (data) {
                      final releases = data.inPeriod(DateTime.now(), _days);
                      return [
                        if (data.unavailableArtists.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                '${context.l10n.weeklyReleasesUnavailable}\n'
                                '${data.unavailableArtists.join(', ')}',
                              ),
                            ),
                          ),
                        if (releases.isEmpty && _noFavoriteArtists())
                          SliverToBoxAdapter(
                            child: EmptyState(
                              icon: Icons.favorite_border,
                              title: context
                                  .l10n
                                  .collectionFavoriteArtistsEmptyTitle,
                              message:
                                  context.l10n.weeklyReleasesNoFavoritesMessage,
                            ),
                          )
                        else if (releases.isEmpty)
                          SliverToBoxAdapter(
                            child: EmptyState(
                              icon: Icons.new_releases_outlined,
                              title: context.l10n.weeklyReleasesEmpty,
                            ),
                          ),
                        if (releases.isNotEmpty)
                          SliverList.separated(
                            itemCount: releases.length,
                            separatorBuilder: (_, _) => context.isMosix
                                ? const Divider(height: 1, indent: 88)
                                : const SizedBox(height: 2),
                            itemBuilder: (context, index) {
                              final release = releases[index];
                              final tile = ListTile(
                                leading: release.coverUrl == null
                                    ? const SizedBox(
                                        width: 56,
                                        height: 56,
                                        child: AppIcon.adaptive(
                                          Icons.album_outlined,
                                        ),
                                      )
                                    : CachedCoverImage(
                                        imageUrl: release.coverUrl!,
                                        width: 56,
                                        height: 56,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                title: Text(release.name),
                                subtitle: Text(
                                  '${release.artist}\n${DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(release.date)}',
                                ),
                                onTap: () => navigateToAlbum(
                                  context,
                                  albumName: release.name,
                                  albumId: release.id,
                                  artistName: release.artist,
                                  coverUrl: release.coverUrl,
                                  extensionId: release.providerId,
                                ),
                              );
                              if (context.isMosix) return tile;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Material(
                                  color: settingsGroupColor(context),
                                  clipBehavior: Clip.antiAlias,
                                  borderRadius: connectedRowRadius(
                                    context,
                                    first: index == 0,
                                    last: index == releases.length - 1,
                                  ),
                                  child: tile,
                                ),
                              );
                            },
                          ),
                      ];
                    },
                  ),
                ],
              ),
            ),
            const NavBarSliverSpacer(),
          ],
        ),
      ),
    );
  }
}
