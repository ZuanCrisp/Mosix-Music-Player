import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:mosix/widgets/app_bottom_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/constants/language_choices.dart';
import 'package:mosix/controllers/clickable_metadata.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/providers/app_icon_provider.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/providers/theme_provider.dart';
import 'package:mosix/screens/settings/home_layout_page.dart';
import 'package:mosix/screens/settings/selection_buttons_page.dart';
import 'package:mosix/models/theme_settings.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/app_icon_setting.dart';
import 'package:mosix/widgets/app_slider.dart';
import 'package:mosix/widgets/expressive_pressable.dart' show PhonePressGive;
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/android_tv.dart';
import 'package:mosix/services/desktop_holiday_icon.dart';
import 'package:mosix/services/frame_boost.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/utils/nav_bar_inset.dart';
import 'package:mosix/utils/seasonal_decoration.dart';
import 'package:mosix/widgets/transition_snapshot.dart';
import 'package:mosix/widgets/settings_choice_item.dart';
import 'package:mosix/widgets/settings_form.dart';
import 'package:mosix/widgets/settings_form_choice.dart';
import 'package:mosix/widgets/settings_group.dart';
import 'package:mosix/widgets/settings_page_frame.dart';
import 'package:mosix/widgets/settings_percent_slider.dart';
import 'package:mosix/widgets/settings_reveal_group.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/custom_font_setting.dart';
import 'package:mosix/widgets/desktop/desktop_window_controls.dart';
import 'package:mosix/widgets/tv_navigation.dart';

part 'appearance_settings_page_widgets.dart';

/// A part of the Appearance page that Material shows as a page of its own.
enum AppearanceSettingsSection { layout, textAndMotion }

/// The Material part holding the row a Settings search result names by
/// [label], or null for a row on the Appearance page itself.
AppearanceSettingsSection? appearanceSectionFor(
  AppLocalizations l10n,
  String label,
) {
  const layout = AppearanceSettingsSection.layout;
  const textAndMotion = AppearanceSettingsSection.textAndMotion;
  return <String, AppearanceSettingsSection>{
    l10n.sectionLayout: layout,
    l10n.desktopWindowMode: layout,
    l10n.desktopCloseBehavior: layout,
    l10n.desktopTitleBarAutoHide: layout,
    l10n.desktopPlayerExpanded: layout,
    l10n.appearanceInterfaceSize: layout,
    l10n.appearanceHideStatusBar: layout,
    l10n.appearanceSeasonalDecoration: layout,
    l10n.appearanceHistoryView: layout,
    l10n.selectionButtonsTitle: layout,
    l10n.homeContinueListening: layout,
    l10n.homeRecommendedForYou: layout,
    l10n.homeEdit: layout,
    l10n.appearanceCoverSearch: layout,
    l10n.appearanceUseSystemFont: textAndMotion,
    l10n.appearanceCustomFont: textAndMotion,
    l10n.appearanceHeroAnimations: textAndMotion,
    l10n.appearanceAnimationSpeed: textAndMotion,
    l10n.appearancePerformanceMode: textAndMotion,
    l10n.appearanceForceBlur: textAndMotion,
  }[label];
}

SettingsSwitchItem _softLightBackground(
  AppLocalizations l10n,
  ThemeSettings theme,
  ThemeNotifier themes,
) => SettingsSwitchItem(
  icon: Icons.light_mode_outlined,
  title: l10n.appearanceSoftLightBackground,
  subtitle: l10n.appearanceSoftLightBackgroundSubtitle,
  value: theme.softLightBackground,
  onChanged: themes.setSoftLightBackground,
  showDivider: false,
);

class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key, this.section});

  /// The part Material shows; null shows the theme. Mosix and a TV keep one
  /// page.
  final AppearanceSettingsSection? section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Material gets short groups, each led by a drawing of it, at every size.
    if (materialRefreshedLayout(context)) {
      return _AppearancePhonePage(section: section);
    }
    final themeSettings = ref.watch(themeProvider);
    // Returning from Edit Home only needs to refresh the settings shared
    // with this page. Moving or hiding other shelves leaves the preview alone.
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          heroAnimationsEnabled: s.heroAnimationsEnabled,
          forceBackdropBlur: s.forceBackdropBlur,
          locale: s.locale,
          hideStatusBar: s.hideStatusBar,
          historyViewMode: s.historyViewMode,
          desktopSongsTable: s.desktopSongsTable,
          usesBuiltInPlayer: s.usesBuiltInPlayer,
          homeContinueListening: s.homeContinueListening,
          homeRecommendations: s.homeRecommendations,
        ),
      ),
    );

    final typeAndMotion = <Widget>[
      SettingsSwitchItem(
        icon: Icons.font_download_outlined,
        title: context.l10n.appearanceUseSystemFont,
        subtitle: context.l10n.appearanceUseSystemFontSubtitle,
        value: themeSettings.useSystemFont,
        onChanged: ref.read(themeProvider.notifier).setUseSystemFont,
      ),
      SettingsSwitchItem(
        icon: Icons.animation,
        title: context.l10n.appearanceHeroAnimations,
        subtitle: context.l10n.appearanceHeroAnimationsSubtitle,
        value: settings.heroAnimationsEnabled,
        onChanged: (value) =>
            ref.read(settingsProvider.notifier).setHeroAnimationsEnabled(value),
      ),
      const _AnimationSpeedSlider(),
      if (ref.watch(frameBoostSupportedProvider))
        const _PerformanceModeSetting(),
      const CustomFontSetting(),
      SettingsSwitchItem(
        icon: Icons.blur_on,
        title: context.l10n.appearanceForceBlur,
        subtitle: context.l10n.appearanceForceBlurSubtitle,
        value: settings.forceBackdropBlur,
        onChanged: (value) =>
            ref.read(settingsProvider.notifier).setForceBackdropBlur(value),
        showDivider: false,
      ),
    ];

    return PopScope(
      canPop: true,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            AppSliverHeader.page(title: context.l10n.appearanceTitle),

            if (isDesktopPlatform)
              const SliverToBoxAdapter(
                child: SettingsGroup(
                  children: [
                    DesktopWindowModeSetting(),
                    _BorderlessTitleBarSetting(),
                    _DesktopCloseSetting(),
                  ],
                ),
              ),

            ...settingsSectionSlivers(
              title: context.l10n.appearanceStyle,
              children: [
                for (final style in AppThemeStyle.values)
                  // The standard row, so the pair lines up with every other
                  // Settings row.
                  SettingsItem(
                    title: style == AppThemeStyle.mosix
                        ? 'Mosix Theme'
                        : 'Material',
                    icon: style == AppThemeStyle.mosix
                        ? Icons.music_note_outlined
                        : Icons.palette_outlined,
                    trailing: SettingsChoiceMark(
                      selected: themeSettings.style == style,
                    ),
                    selected: themeSettings.style == style,
                    onTap: () =>
                        ref.read(themeProvider.notifier).setStyle(style),
                    showDivider: style != AppThemeStyle.values.last,
                  ),
              ],
            ),

            // The preview draws a phone's tab bar, which the desktop window
            // does not have, so a computer's Settings leaves it out.
            if (!MosixSettingsForm.of(context) &&
                !MosixSettingsTheme.desktopList(context))
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16 + wideListInset(context),
                    vertical: 8,
                  ),
                  child: _appearancePreview(
                    ref,
                    child: const _ThemePreviewCard(),
                  ),
                ),
              ),

            if (themeSettings.style == AppThemeStyle.mosix)
              ...settingsSectionSlivers(
                title: context.l10n.sectionColor,
                children: [
                  _MosixAccentPicker(
                    selected: themeSettings.mosixAccent,
                    onChanged: ref.read(themeProvider.notifier).setMosixAccent,
                  ),
                  const _MosixGlassClaritySlider(),
                  if (usesMosixPhoneGlassSettings)
                    SettingsSwitchItem(
                      key: const ValueKey('mosix-full-liquid-glass'),
                      title: context.l10n.appearanceFullLiquidGlass,
                      subtitle: context.l10n.appearanceFullLiquidGlassSubtitle,
                      value: themeSettings.mosixFullLiquidGlass,
                      onChanged: ref
                          .read(themeProvider.notifier)
                          .setMosixFullLiquidGlass,
                    ),
                  SettingsSwitchItem(
                    key: const ValueKey('mosix-glass-outlines'),
                    icon: Icons.rounded_corner,
                    title: context.l10n.appearanceGlassOutlines,
                    subtitle: context.l10n.appearanceGlassOutlinesSubtitle,
                    value: themeSettings.mosixGlassOutlines,
                    onChanged: ref
                        .read(themeProvider.notifier)
                        .setMosixGlassOutlines,
                    showDivider: false,
                  ),
                ],
              )
            else ...[
              ...settingsSectionSlivers(
                title: context.l10n.sectionColor,
                children: [
                  SettingsSwitchItem(
                    icon: Icons.wallpaper,
                    title: context.l10n.appearanceDynamicColor,
                    subtitle: context.l10n.appearanceDynamicColorSubtitle,
                    value: themeSettings.useDynamicColor,
                    onChanged: (value) => ref
                        .read(themeProvider.notifier)
                        .setUseDynamicColor(value),
                    showDivider: false,
                  ),
                ],
              ),
              if (!themeSettings.useDynamicColor)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16 + wideListInset(context),
                      12,
                      16 + wideListInset(context),
                      0,
                    ),
                    child: _ColorPalettePicker(
                      currentColor: themeSettings.seedColorValue,
                      onColorSelected: (color) =>
                          ref.read(themeProvider.notifier).setSeedColor(color),
                    ),
                  ),
                ),
            ],

            const SliverToBoxAdapter(child: AppIconSetting()),

            ...settingsSectionSlivers(
              title: context.l10n.sectionTheme,
              connected: true,
              children: [
                // A light theme leaves out pure black, a dark one the soft
                // background; a search lands on the choice that brings it.
                SettingsSearchTarget(
                  label: Theme.of(context).brightness == Brightness.dark
                      ? context.l10n.appearanceSoftLightBackground
                      : context.l10n.appearanceAmoledDark,
                  child: _ThemeModeSelector(
                    currentMode: themeSettings.themeMode,
                    onChanged: (mode) =>
                        ref.read(themeProvider.notifier).setThemeMode(mode),
                  ),
                ),
                if (themeSettings.style == AppThemeStyle.material &&
                    Theme.of(context).brightness == Brightness.light)
                  _softLightBackground(
                    context.l10n,
                    themeSettings,
                    ref.read(themeProvider.notifier),
                  ),
                // Mosix phones are black in the dark already; a Mosix
                // computer is graphite unless this is on.
                if ((themeSettings.style == AppThemeStyle.material ||
                        isDesktopPlatform) &&
                    Theme.of(context).brightness == Brightness.dark)
                  SettingsSwitchItem(
                    icon: Icons.brightness_2,
                    title: context.l10n.appearanceAmoledDark,
                    subtitle: context.l10n.appearanceAmoledDarkSubtitle,
                    value: themeSettings.useAmoled,
                    onChanged: (value) =>
                        ref.read(themeProvider.notifier).setUseAmoled(value),
                    showDivider: false,
                  ),
              ],
            ),

            SliverToBoxAdapter(
              child: SettingsGroup(connected: true, children: typeAndMotion),
            ),

            ...settingsSectionSlivers(
              title: context.l10n.sectionLanguage,
              connected: true,
              children: [
                _LanguageSelector(
                  currentLocale: settings.locale,
                  onChanged: (locale) =>
                      ref.read(settingsProvider.notifier).setLocale(locale),
                ),
              ],
            ),

            ...settingsSectionSlivers(
              title: context.l10n.sectionLayout,
              connected: true,
              children: [
                const _InterfaceSizeSlider(),
                // A desktop window has no status bar.
                if (!isDesktopPlatform)
                  SettingsSwitchItem(
                    key: const ValueKey('hide-status-bar'),
                    icon: Icons.fullscreen,
                    title: context.l10n.appearanceHideStatusBar,
                    subtitle: context.l10n.appearanceHideStatusBarSubtitle,
                    value: settings.hideStatusBar,
                    onChanged: ref
                        .read(settingsProvider.notifier)
                        .setHideStatusBar,
                  ),
                _HistoryViewSelector(
                  currentMode: settings.historyViewMode,
                  onChanged: (mode) => ref
                      .read(settingsProvider.notifier)
                      .setHistoryViewMode(mode),
                ),
                // Only Mosix on a computer has the striped Songs table.
                if (isDesktopPlatform && context.isMosix)
                  SettingsSwitchItem(
                    key: const ValueKey('desktop-songs-table'),
                    icon: Icons.table_rows_outlined,
                    title: context.l10n.appearanceDesktopSongsTable,
                    subtitle: context.l10n.appearanceDesktopSongsTableSubtitle,
                    value: settings.desktopSongsTable,
                    onChanged: ref
                        .read(settingsProvider.notifier)
                        .setDesktopSongsTable,
                  ),
                if (settings.usesBuiltInPlayer)
                  SettingsSwitchItem(
                    key: const ValueKey('home-continue-listening'),
                    icon: Icons.play_circle_outline,
                    title: context.l10n.homeContinueListening,
                    subtitle: context.l10n.appearanceContinueListeningSubtitle,
                    value: settings.homeContinueListening,
                    onChanged: ref
                        .read(settingsProvider.notifier)
                        .setHomeContinueListening,
                  ),
                SettingsSwitchItem(
                  key: const ValueKey('home-recommendations'),
                  icon: Icons.auto_awesome_outlined,
                  title: context.l10n.homeRecommendedForYou,
                  subtitle: context.l10n.appearanceRecommendationsSubtitle,
                  value: settings.homeRecommendations,
                  onChanged: ref
                      .read(settingsProvider.notifier)
                      .setHomeRecommendations,
                ),
                SettingsItem(
                  key: const ValueKey('home-edit'),
                  icon: Icons.tune,
                  title: context.l10n.homeEdit,
                  subtitle: context.l10n.homeEditSubtitle,
                  onTap: () =>
                      pushPage<void>(context, (_) => const HomeLayoutPage()),
                  showDivider: false,
                ),
              ],
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),
            const NavBarSliverSpacer(),
          ],
        ),
      ),
    );
  }
}

/// Appearance in Material: the everyday look on the page, then a part for
/// layout and Home and one for type and motion. A drawing leads a group
/// where the option shows somewhere else.
class _AppearancePhonePage extends ConsumerStatefulWidget {
  const _AppearancePhonePage({this.section});

  final AppearanceSettingsSection? section;

  @override
  ConsumerState<_AppearancePhonePage> createState() =>
      _AppearancePhonePageState();
}

class _AppearancePhonePageState extends ConsumerState<_AppearancePhonePage> {
  /// The part a Settings search result lives in, which this page then shows
  /// in place of its own rows.
  AppearanceSettingsSection? _searchSection;
  bool _searchResolved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_searchResolved) return;
    _searchResolved = true;
    final target = settingsSearchTargetOf(context);
    if (widget.section == null && target != null) {
      _searchSection = appearanceSectionFor(context.l10n, target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final section = widget.section ?? _searchSection;
    return SettingsPageFrame(
      title: switch (section) {
        null => l10n.appearanceTitle,
        AppearanceSettingsSection.layout => l10n.appearancePartLayout,
        AppearanceSettingsSection.textAndMotion =>
          l10n.appearancePartTextMotion,
      },
      slivers: switch (section) {
        null => _pageSlivers(),
        AppearanceSettingsSection.layout => _layoutSlivers(),
        AppearanceSettingsSection.textAndMotion => _textMotionSlivers(),
      },
    );
  }

  SliverToBoxAdapter _box(Widget child) => SliverToBoxAdapter(child: child);

  SliverToBoxAdapter _header(String title) =>
      _box(SettingsSectionHeader(title: title));

  /// Style, theme, color and language.
  List<Widget> _pageSlivers() {
    final l10n = context.l10n;
    final theme = ref.watch(themeProvider);
    final themes = ref.read(themeProvider.notifier);
    final locale = ref.watch(settingsProvider.select((s) => s.locale));
    return [
      _header(l10n.appearanceStyle),
      _box(
        SettingsRevealGroup(
          children: [
            for (final style in AppThemeStyle.values)
              SettingsItem(
                title: style == AppThemeStyle.mosix ? 'Mosix' : 'Material',
                titleTrailing: style == AppThemeStyle.mosix
                    ? const BetaBadge()
                    : null,
                icon: style == AppThemeStyle.mosix
                    ? Icons.music_note_outlined
                    : Icons.palette_outlined,
                trailing: SettingsChoiceMark(
                  selected: theme.style == style,
                  icon: Icons.check_circle,
                ),
                selected: theme.style == style,
                onTap: () => themes.setStyle(style),
              ),
          ],
        ),
      ),
      _header(l10n.sectionTheme),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsRowLabel(
              label: l10n.sectionTheme,
              child: _ThemeModeSelector(
                currentMode: theme.themeMode,
                onChanged: themes.setThemeMode,
              ),
            ),
            SettingsReveal(
              visible: Theme.of(context).brightness == Brightness.light,
              child: _softLightBackground(l10n, theme, themes),
            ),
            // Pure black only shows in the dark.
            SettingsReveal(
              visible: Theme.of(context).brightness == Brightness.dark,
              child: SettingsSwitchItem(
                icon: Icons.brightness_2,
                title: l10n.appearanceAmoledDark,
                subtitle: l10n.appearanceAmoledDarkSubtitle,
                value: theme.useAmoled,
                onChanged: themes.setUseAmoled,
              ),
            ),
          ],
        ),
      ),
      _header(l10n.sectionColor),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsSwitchItem(
              icon: Icons.wallpaper,
              title: l10n.appearanceDynamicColor,
              subtitle: l10n.appearanceDynamicColorSubtitle,
              value: theme.useDynamicColor,
              onChanged: themes.setUseDynamicColor,
            ),
            SettingsReveal(
              visible: !theme.useDynamicColor,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _ColorPalettePicker(
                  currentColor: theme.seedColorValue,
                  onColorSelected: themes.setSeedColor,
                ),
              ),
            ),
          ],
        ),
      ),
      _box(const AppIconSetting()),
      _header(l10n.sectionLanguage),
      _box(
        SettingsGroup(
          connected: true,
          children: [
            SettingsRowLabel(
              label: l10n.appearanceLanguage,
              child: _LanguageSelector(
                currentLocale: locale,
                onChanged: ref.read(settingsProvider.notifier).setLocale,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// Interface size and the status bar, then the Library and Home.
  List<Widget> _layoutSlivers() {
    final l10n = context.l10n;
    final notifier = ref.read(settingsProvider.notifier);
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          hideStatusBar: s.hideStatusBar,
          seasonalDecoration: s.seasonalDecoration,
          desktopPlayerExpanded: s.desktopPlayerExpanded,
          historyViewMode: s.historyViewMode,
          usesBuiltInPlayer: s.usesBuiltInPlayer,
          homeContinueListening: s.homeContinueListening,
          homeRecommendations: s.homeRecommendations,
          coverSearch: s.coverSearch,
        ),
      ),
    );
    return [
      _header(l10n.sectionLayout),
      _box(
        SettingsRevealGroup(
          children: [
            if (isDesktopPlatform) ...[
              const DesktopWindowModeSetting(),
              const _BorderlessTitleBarSetting(),
              const _DesktopCloseSetting(),
              if (settings.usesBuiltInPlayer)
                SettingsSwitchItem(
                  key: const ValueKey('desktop-player-expanded'),
                  icon: Icons.width_full_outlined,
                  title: l10n.desktopPlayerExpanded,
                  subtitle: l10n.desktopPlayerExpandedHint,
                  value: settings.desktopPlayerExpanded,
                  onChanged: notifier.setDesktopPlayerExpanded,
                ),
            ],
            SettingsRowLabel(
              label: l10n.appearanceInterfaceSize,
              child: const _InterfaceSizeSlider(short: true),
            ),
            if (!isDesktopPlatform)
              SettingsSwitchItem(
                key: const ValueKey('hide-status-bar'),
                icon: Icons.fullscreen,
                title: l10n.appearanceHideStatusBar,
                subtitle: l10n.appearanceHideStatusBarSubtitle,
                value: settings.hideStatusBar,
                onChanged: notifier.setHideStatusBar,
              ),
            // In its season, where it snows: Material on a phone or tablet.
            if (ref.watch(holidaySeasonProvider) &&
                !context.isMosix &&
                !isDesktopPlatform &&
                !isAndroidTv)
              SettingsSwitchItem(
                key: const ValueKey('seasonal-decoration'),
                icon: Icons.ac_unit,
                title: l10n.appearanceSeasonalDecoration,
                subtitle: ref.watch(appIconJoinsSnowProvider)
                    ? l10n.appearanceSeasonalDecorationIconSubtitle
                    : l10n.appearanceSeasonalDecorationSubtitle,
                value: settings.seasonalDecoration,
                onChanged: notifier.setSeasonalDecoration,
              ),
            // A computer has no snow, only the icon.
            if (ref.watch(holidaySeasonProvider) && desktopHolidayIconOffered)
              SettingsSwitchItem(
                key: const ValueKey('holiday-app-icon'),
                icon: Icons.ac_unit,
                title: l10n.appearanceHolidayIcon,
                subtitle: l10n.appearanceHolidayIconSubtitle,
                value: settings.seasonalDecoration,
                onChanged: notifier.setSeasonalDecoration,
              ),
          ],
        ),
      ),
      _header(l10n.navLibrary),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsRowLabel(
              label: l10n.appearanceHistoryView,
              child: _HistoryViewSelector(
                currentMode: settings.historyViewMode,
                onChanged: notifier.setHistoryViewMode,
              ),
            ),
            // Picking songs is the Library's; its bar's buttons sit here.
            SettingsItem(
              key: const ValueKey('selection-buttons'),
              icon: Icons.tune,
              title: l10n.selectionButtonsTitle,
              subtitle: l10n.selectionButtonsSubtitle,
              onTap: () =>
                  pushPage<void>(context, (_) => const SelectionButtonsPage()),
            ),
          ],
        ),
      ),
      _header(l10n.navHome),
      _box(
        SettingsRevealGroup(
          children: [
            if (settings.usesBuiltInPlayer)
              SettingsSwitchItem(
                key: const ValueKey('home-continue-listening'),
                icon: Icons.play_circle_outline,
                title: l10n.homeContinueListening,
                subtitle: l10n.appearanceContinueListeningSubtitle,
                value: settings.homeContinueListening,
                onChanged: notifier.setHomeContinueListening,
              ),
            SettingsSwitchItem(
              key: const ValueKey('home-recommendations'),
              icon: Icons.auto_awesome_outlined,
              title: l10n.homeRecommendedForYou,
              subtitle: l10n.appearanceRecommendationsSubtitle,
              value: settings.homeRecommendations,
              onChanged: notifier.setHomeRecommendations,
            ),
            SettingsItem(
              key: const ValueKey('home-edit'),
              icon: Icons.tune,
              title: l10n.homeEdit,
              subtitle: l10n.homeEditSubtitle,
              onTap: () =>
                  pushPage<void>(context, (_) => const HomeLayoutPage()),
            ),
          ],
        ),
      ),
      if (!context.isMosix && !isAndroidTv) ...[
        _header(l10n.mosixSearch),
        _box(
          SettingsRevealGroup(
            children: [
              SettingsSwitchItem(
                key: const ValueKey('cover-search'),
                icon: Icons.manage_search,
                title: l10n.appearanceCoverSearch,
                subtitle: l10n.appearanceCoverSearchHint,
                value: settings.coverSearch,
                onChanged: notifier.setCoverSearch,
              ),
            ],
          ),
        ),
      ],
    ];
  }

  /// The app's font, its motion and the blur behind its bars.
  List<Widget> _textMotionSlivers() {
    final l10n = context.l10n;
    final theme = ref.watch(themeProvider);
    final themes = ref.read(themeProvider.notifier);
    final notifier = ref.read(settingsProvider.notifier);
    final (hero, blur) = ref.watch(
      settingsProvider.select(
        (s) => (s.heroAnimationsEnabled, s.forceBackdropBlur),
      ),
    );
    return [
      _header(l10n.appearanceGroupFont),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsSwitchItem(
              icon: Icons.font_download_outlined,
              title: l10n.appearanceUseSystemFont,
              subtitle: l10n.appearanceUseSystemFontSubtitle,
              value: theme.useSystemFont,
              onChanged: themes.setUseSystemFont,
            ),
            SettingsRowLabel(
              label: l10n.appearanceCustomFont,
              child: const CustomFontSetting(),
            ),
          ],
        ),
      ),
      _header(l10n.appearanceGroupMotion),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsSwitchItem(
              icon: Icons.animation,
              title: l10n.appearanceHeroAnimations,
              subtitle: l10n.appearanceHeroAnimationsSubtitle,
              value: hero,
              onChanged: notifier.setHeroAnimationsEnabled,
            ),
            SettingsRowLabel(
              label: l10n.appearanceAnimationSpeed,
              child: const _AnimationSpeedRow(),
            ),
            if (ref.watch(frameBoostSupportedProvider))
              SettingsRowLabel(
                label: l10n.appearancePerformanceMode,
                child: const _PerformanceModeSetting(),
              ),
          ],
        ),
      ),
      _header(l10n.appearanceGroupEffects),
      _box(
        SettingsRevealGroup(
          children: [
            SettingsSwitchItem(
              icon: Icons.blur_on,
              title: l10n.appearanceForceBlur,
              subtitle: l10n.appearanceForceBlurShort,
              value: blur,
              onChanged: notifier.setForceBackdropBlur,
            ),
          ],
        ),
      ),
    ];
  }
}
