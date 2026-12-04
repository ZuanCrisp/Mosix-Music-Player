import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mosix/controllers/clickable_metadata.dart' show pushPage;
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/providers/podcast_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/screens/audiobooks/audiobooks_screen.dart';
import 'package:mosix/screens/podcasts/podcasts_screen.dart';
import 'package:mosix/screens/radio_tab.dart';
import 'package:mosix/services/shell_navigation_service.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/nav_bar_inset.dart';
import 'package:mosix/utils/string_utils.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/app_snack_bar.dart';
import 'package:mosix/widgets/settings_form.dart';
import 'package:mosix/widgets/settings_group.dart';

/// Asks for the notification permission; true once notices may show.
/// Desktops and Android before 13 need no request.
final notificationPermissionRequestProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;
    final status = await Permission.notification.request();
    return status.isGranted || status.isProvisional;
  },
);

/// Settings for podcasts and audiobooks: new episodes, their downloads and
/// the audiobook folders.
class PodcastsSettingsPage extends ConsumerWidget {
  const PodcastsSettingsPage({super.key});

  Future<void> _setNotice(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final notifier = ref.read(settingsProvider.notifier);
    if (!enabled) {
      notifier.setPodcastNewEpisodeNotice(false);
      return;
    }
    final granted = await ref.read(notificationPermissionRequestProvider)();
    if (!context.mounted) return;
    if (granted) {
      notifier.setPodcastNewEpisodeNotice(true);
    } else {
      showAppSnackBar(
        context,
        content: Text(context.l10n.setupNotificationSkipped),
      );
    }
  }

  /// Opens a content page. The desktop settings form leaves Settings for
  /// Radio's [page] in the main window instead, while Radio is shown.
  void _openContent(
    BuildContext context,
    WidgetRef ref,
    RadioTabPage page,
    WidgetBuilder builder,
  ) {
    if (MosixSettingsForm.of(context) &&
        ref.read(settingsProvider).showsRadioTab) {
      radioTabPage.value = page;
      if (ShellNavigationService.requestTab(ShellTab.radio)) {
        ShellNavigationService.radioTabNavigatorKey.currentState?.popUntil(
          (route) => route.isFirst,
        );
        return;
      }
    }
    pushPage<void>(context, builder);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final downloadsSize = ref.watch(
      podcastDownloadsSizeProvider.select((s) => s.value),
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          AppSliverHeader.page(title: l10n.settingsSpokenSection),
          SliverToBoxAdapter(
            child: SettingsGroup(
              children: [
                SettingsSwitchItem(
                  icon: Icons.radio_outlined,
                  title: l10n.settingsRadioTab,
                  // On a Material phone the tab takes the place of Settings.
                  subtitle:
                      shellSettingsIsTab(
                        mosix: context.isMosix,
                        showRadio: false,
                      )
                      ? l10n.settingsRadioTabMovesSettings
                      : l10n.settingsRadioTabSubtitle,
                  value: settings.showRadioTab,
                  onChanged: notifier.setShowRadioTab,
                ),
              ],
            ),
          ),
          ...settingsSectionSlivers(
            title: l10n.libraryPodcasts,
            children: [
              SettingsSwitchItem(
                icon: Icons.refresh,
                title: l10n.settingsPodcastAutoRefresh,
                subtitle: l10n.settingsPodcastAutoRefreshSubtitle,
                value: settings.podcastAutoRefresh,
                onChanged: notifier.setPodcastAutoRefresh,
              ),
              SettingsSwitchItem(
                icon: Icons.notifications_outlined,
                title: l10n.settingsPodcastNotice,
                subtitle: l10n.settingsPodcastNoticeSubtitle,
                value: settings.podcastNewEpisodeNotice,
                onChanged: (value) => _setNotice(context, ref, value),
              ),
              SettingsSwitchItem(
                icon: Icons.download_outlined,
                title: l10n.settingsPodcastAutoDownload,
                subtitle: l10n.settingsPodcastAutoDownloadSubtitle,
                value: settings.podcastAutoDownload,
                onChanged: notifier.setPodcastAutoDownload,
              ),
              SettingsSwitchItem(
                icon: Icons.delete_sweep_outlined,
                title: l10n.settingsPodcastRemovePlayed,
                subtitle: l10n.settingsPodcastRemovePlayedSubtitle,
                value: settings.podcastRemovePlayedDownloads,
                onChanged: notifier.setPodcastRemovePlayedDownloads,
              ),
              SettingsItem(
                icon: Icons.sd_storage_outlined,
                title: l10n.settingsPodcastDownloads,
                subtitle: switch (downloadsSize) {
                  null => null,
                  <= 0 => l10n.settingsPodcastDownloadsNone,
                  final bytes => l10n.settingsPodcastDownloadsSize(
                    formatBytes(bytes),
                  ),
                },
                onTap: () => _openContent(
                  context,
                  ref,
                  RadioTabPage.podcasts,
                  (_) => const PodcastsScreen(),
                ),
                showDivider: false,
              ),
            ],
          ),
          ...settingsSectionSlivers(
            title: l10n.libraryAudiobooks,
            children: [
              SettingsItem(
                icon: Icons.folder_outlined,
                title: l10n.settingsAudiobookFolders,
                subtitle: l10n.settingsAudiobookFoldersSubtitle,
                onTap: () => _openContent(
                  context,
                  ref,
                  RadioTabPage.audiobooks,
                  (_) => const AudiobooksScreen(),
                ),
                showDivider: false,
              ),
            ],
          ),
          const NavBarSliverSpacer(),
        ],
      ),
    );
  }
}
