import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/models/theme_settings.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/page_transitions.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/desktop/desktop_push_button.dart'
    show DesktopPushButtonScope;
import 'package:mosix/widgets/mosix_page_sheet.dart'
    show MosixPageSheetScope, mosixPageSheetColor;
import 'package:mosix/widgets/settings_form.dart' show MosixSettingsForm;

/// Flutter counterpart of Mosix's iPhone visual system. Reference values come
/// from AccentColor.colorset, Components.swift, PlayerViews.swift and Motion.md
/// in the Mosix project; keep this palette independent of wallpaper colors.
@immutable
class MosixTheme extends ThemeExtension<MosixTheme> {
  const MosixTheme({
    this.chromeSurface,
    this.accent = MosixAccent.blue,
    this.useSystemFont = false,
    this.fontFamily,
    this.glassClarity = kDefaultMosixGlassClarity,
    this.glassOutlines = true,
    this.pureBlack = false,
  });

  final Color? chromeSurface;
  final MosixAccent accent;
  final bool useSystemFont;
  final String? fontFamily;
  final double glassClarity;
  final bool glassOutlines;

  /// AMOLED Dark on a computer: the earlier black window instead of the
  /// graphite one. Phones are black in the dark either way.
  final bool pureBlack;

  static bool pureBlackOf(BuildContext context) =>
      Theme.of(context).extension<MosixTheme>()?.pureBlack ?? false;

  static double glassClarityOf(BuildContext context) =>
      Theme.of(context).extension<MosixTheme>()?.glassClarity ??
      kDefaultMosixGlassClarity;

  // The offscreen glass panel has a MediaQuery but no ancestor View.
  static bool glassReduceMotionOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.reduceMotionOf(context);

  static bool glassOutlinesOf(BuildContext context) =>
      Theme.of(context).extension<MosixTheme>()?.glassOutlines ?? true;

  /// A single translucent fill for controls inside an existing glass surface.
  static Color controlFill(BuildContext context, {bool enabled = true}) {
    final theme = Theme.of(context);
    return theme.colorScheme.onSurface.withValues(
      alpha: !enabled
          ? 0.04
          : theme.brightness == Brightness.dark
          ? 0.10
          : 0.07,
    );
  }

  /// Separators blend with their group, keeping definition on pages and sheets.
  static Color metadataDividerColor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.colorScheme.onSurface.withValues(
      alpha: theme.brightness == Brightness.dark ? 0.14 : 0.17,
    );
  }

  static double chromeOpacity(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<MosixTheme>()?.chromeSurface != null) return 0.36;
    // Light glass needs more fill to keep dark subtitles readable over black.
    return theme.brightness == Brightness.dark ? 0.60 : 0.70;
  }

  static double navigationOpacity(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<MosixTheme>()?.chromeSurface != null) return 0.24;
    return theme.brightness == Brightness.dark ? 0.36 : 0.49;
  }

  static const lightAccent = Color.fromRGBO(204, 46, 51, 1);
  // iOS dark systemRed: accent text stays readable on #1C1C1E cells.
  static const darkAccent = Color.fromRGBO(255, 69, 58, 1);

  static Color accentColor(MosixAccent accent, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final color = switch (accent) {
      MosixAccent.red => const CupertinoDynamicColor.withBrightness(
        color: lightAccent,
        darkColor: darkAccent,
      ),
      MosixAccent.orange => CupertinoColors.systemOrange,
      MosixAccent.green => CupertinoColors.systemGreen,
      MosixAccent.teal => CupertinoColors.systemTeal,
      MosixAccent.blue => CupertinoColors.systemBlue,
      MosixAccent.purple => CupertinoColors.systemPurple,
      MosixAccent.pink => CupertinoColors.systemPink,
    };
    // Accents also label links and small controls on white surfaces.
    if (!dark && accent == MosixAccent.green) return const Color(0xff24863d);
    // The system high contrast blue reads navy; this one still clears 4.5:1.
    if (!dark && accent == MosixAccent.blue) return const Color(0xff0071e3);
    return dark ? color.darkColor : color.highContrastColor;
  }

  static final tokens = AppTokens.standard.copyWith(
    radiusBadge: 5,
    radiusThumb: 6,
    radiusCover: 10,
    radiusControl: 12,
    radiusCard: 12,
    radiusSheet: 32,
    coverMini: 38,
    headerExpandedTitleSize: 34,
    headerCollapsedTitleSize: 17,
    motionFast: const Duration(milliseconds: 180),
    motionMedium: const Duration(milliseconds: 220),
    motionSlow: const Duration(milliseconds: 380),
    rowPaddingH: 16,
    rowPaddingV: 10,
    rowPaddingVCompact: 8,
    rowIconGap: 12,
    rowIconDividerIndent: 52,
    rowChevronSize: 18,
    rowMinHeight: 28,
    trackRowPaddingV: 12,
    headerSubtitleSize: 20,
    lyricsLineHeight: 1.3,
    lyricsLinePaddingV: 16,
    playerControlGap: 12,
    dialogInsetH: 24,
  );

  // Theme construction includes seeded color generation and typography. Reuse
  // identical themes across routes; bound artwork-derived variants so browsing
  // many artists cannot grow the cache indefinitely. Platform is part of the
  // key because it controls fonts and route transitions; desktop because it
  // sets the tooltip delay.
  static final _themeCache =
      <
        (
          TargetPlatform,
          bool,
          Brightness,
          Color?,
          MosixAccent,
          bool,
          String?,
          bool,
        ),
        ThemeData
      >{};
  static final _glassVariants = Expando<ThemeData>();

  static ThemeData build(
    Brightness brightness, {
    Color? chromeSurface,
    MosixAccent accent = MosixAccent.blue,
    bool useSystemFont = false,
    String? fontFamily,
    double glassClarity = kDefaultMosixGlassClarity,
    bool glassOutlines = true,
    bool pureBlack = false,
  }) {
    final key = (
      defaultTargetPlatform,
      isDesktopPlatform,
      brightness,
      chromeSurface,
      accent,
      useSystemFont,
      fontFamily,
      pureBlack,
    );
    var theme = _themeCache.remove(key);
    // Artwork chrome only tints a few roles, so derive it from the base theme.
    theme ??= chromeSurface == null
        ? _build(
            brightness,
            selectedAccent: accent,
            useSystemFont: useSystemFont,
            fontFamily: fontFamily,
            pureBlack: pureBlack,
          )
        : _withChromeSurface(
            build(
              brightness,
              accent: accent,
              useSystemFont: useSystemFont,
              fontFamily: fontFamily,
              pureBlack: pureBlack,
            ),
            chromeSurface,
          );
    if (_themeCache.length >= 16) {
      _themeCache.remove(_themeCache.keys.first);
    }
    _themeCache[key] = theme;
    return _withGlassPreferences(theme, glassClarity, glassOutlines);
  }

  static ThemeData _withChromeSurface(ThemeData theme, Color chromeSurface) {
    final scheme = theme.colorScheme.copyWith(
      surfaceContainerHigh: Color.lerp(chromeSurface, Colors.black, 0.16),
    );
    return theme.copyWith(
      colorScheme: scheme,
      buttonTheme: theme.buttonTheme.copyWith(colorScheme: scheme),
      snackBarTheme: theme.snackBarTheme.copyWith(
        backgroundColor: scheme.surfaceContainerHigh,
      ),
      extensions: [
        for (final extension in theme.extensions.values)
          if (extension is MosixTheme)
            extension.copyWith(chromeSurface: chromeSurface)
          else
            extension,
      ],
    );
  }

  // Moving the clarity slider only changes the material, not typography or
  // seeded colors. Keep the expensive base theme cached independently, and
  // reuse the last variant so equal preferences keep the same theme identity.
  static ThemeData _withGlassPreferences(
    ThemeData theme,
    double value,
    bool outlines,
  ) {
    final clarity = normalizeMosixGlassClarity(value);
    bool matches(ThemeData? candidate) {
      final preferences = candidate?.extension<MosixTheme>();
      return preferences?.glassClarity == clarity &&
          preferences?.glassOutlines == outlines;
    }

    if (matches(theme)) return theme;
    final variant = _glassVariants[theme];
    if (matches(variant)) return variant!;
    return _glassVariants[theme] = theme.copyWith(
      extensions: [
        for (final extension in theme.extensions.values)
          if (extension is MosixTheme)
            extension.copyWith(glassClarity: clarity, glassOutlines: outlines)
          else
            extension,
      ],
    );
  }

  /// Rebuild local surfaces without losing the user's Mosix preferences.
  static ThemeData fromContext(
    BuildContext context, {
    Brightness? brightness,
    Color? chromeSurface,
  }) {
    final theme = Theme.of(context);
    final preferences = theme.extension<MosixTheme>();
    return build(
      brightness ?? theme.brightness,
      chromeSurface: chromeSurface,
      accent: preferences?.accent ?? MosixAccent.blue,
      useSystemFont: preferences?.useSystemFont ?? false,
      fontFamily: preferences?.fontFamily,
      glassClarity: preferences?.glassClarity ?? kDefaultMosixGlassClarity,
      glassOutlines: preferences?.glassOutlines ?? true,
      pureBlack: preferences?.pureBlack ?? false,
    );
  }

  static ThemeData _build(
    Brightness brightness, {
    required MosixAccent selectedAccent,
    required bool useSystemFont,
    String? fontFamily,
    bool pureBlack = false,
  }) {
    final dark = brightness == Brightness.dark;
    final accent = accentColor(selectedAccent, brightness);
    final foreground = dark ? Colors.white : Colors.black;
    // Dark desktop windows use the reference app's graphite, not black, so
    // grouped surfaces step lighter than the page instead of darker. Pure
    // black keeps the phone's colors, as computers had before 5.5.
    final desktopDark = dark && isDesktopPlatform && !pureBlack;
    // There, text and glyphs take the system label color, white at 85%
    // (221 on the page); the sidebar's rows stay fully white.
    final label = desktopDark ? const Color(0xd9ffffff) : foreground;
    final surface = desktopDark
        ? const Color(0xff232323)
        : dark
        ? Colors.black
        : Colors.white;
    final grouped = desktopDark
        ? const Color(0xff2c2c2c)
        : dark
        ? const Color(0xff1c1c1e)
        : const Color(0xfff2f2f7);
    final secondary = dark ? const Color(0xff98989f) : const Color(0xff6c6c70);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: accent,
          onPrimary: accent.computeLuminance() < 0.179
              ? Colors.white
              : Colors.black,
          primaryContainer: grouped,
          onPrimaryContainer: accent,
          secondary: accent,
          onSecondary: accent.computeLuminance() < 0.179
              ? Colors.white
              : Colors.black,
          secondaryContainer: grouped,
          onSecondaryContainer: foreground,
          surface: surface,
          onSurface: label,
          surfaceContainerLowest: surface,
          surfaceContainerLow: grouped,
          surfaceContainer: grouped,
          surfaceContainerHigh: desktopDark
              ? const Color(0xff363636)
              : dark
              ? const Color(0xff2c2c2e)
              : grouped,
          surfaceContainerHighest: desktopDark
              ? const Color(0xff404040)
              : dark
              ? const Color(0xff3a3a3c)
              : const Color(0xffe5e5ea),
          onSurfaceVariant: secondary,
          outline: secondary,
          outlineVariant: dark
              ? const Color(0xff38383a)
              : const Color(0xffc6c6c8),
          surfaceTint: Colors.transparent,
        );
    // Cupertino's font proxies resolve to SF on Apple and the platform fallback
    // elsewhere. Inter remains the default on other platforms unless opted out.
    final apple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    final type = CupertinoThemeData(brightness: brightness).textTheme;
    final text = type.textStyle.copyWith(
      inherit: true,
      color: label,
      fontFamily:
          fontFamily ??
          (apple || useSystemFont ? type.textStyle.fontFamily : 'Inter'),
    );
    final display = type.navLargeTitleTextStyle.copyWith(
      inherit: true,
      color: label,
      fontFamily:
          fontFamily ??
          (apple || useSystemFont
              ? type.navLargeTitleTextStyle.fontFamily
              : 'Inter'),
    );
    // Supply complete styles: replacing a Material role with a bare TextStyle
    // loses its system family and retains Material tracking in other roles.
    final typography = TextTheme(
      displayLarge: display.copyWith(fontSize: 57),
      displayMedium: display.copyWith(fontSize: 45),
      displaySmall: display.copyWith(fontSize: 36),
      headlineLarge: display,
      headlineMedium: display.copyWith(fontSize: 28, letterSpacing: 0.36),
      headlineSmall: display.copyWith(fontSize: 22, letterSpacing: 0.35),
      titleLarge: display.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.38,
      ),
      titleMedium: text.copyWith(fontWeight: FontWeight.w500),
      titleSmall: text.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.23,
      ),
      bodyLarge: text,
      bodyMedium: text.copyWith(fontSize: 15, letterSpacing: -0.23),
      bodySmall: text.copyWith(
        fontSize: 13,
        letterSpacing: -0.08,
        color: secondary,
      ),
      labelLarge: text.copyWith(fontWeight: FontWeight.w600),
      labelMedium: text.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.08,
      ),
      labelSmall: text.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.24,
        color: secondary,
      ),
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      fontFamily: text.fontFamily,
      splashFactory: NoSplash.splashFactory,
      extensions: <ThemeExtension<dynamic>>[
        MosixTheme(
          accent: selectedAccent,
          useSystemFont: useSystemFont,
          fontFamily: fontFamily,
          pureBlack: pureBlack,
        ),
        tokens,
      ],
    );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return base.copyWith(
      cupertinoOverrideTheme: text.fontFamily == type.textStyle.fontFamily
          ? null
          : _cupertinoFont(text.fontFamily, accent),
      textTheme: typography,
      primaryTextTheme: typography.apply(
        bodyColor: scheme.onPrimary,
        displayColor: scheme.onPrimary,
      ),
      pageTransitionsTheme: mosixPageTransitionsTheme,
      // Desktop help tags wait for a deliberate hover, as the sidebar rows
      // already do, instead of flashing while the pointer passes.
      tooltipTheme: isDesktopPlatform
          ? const TooltipThemeData(waitDuration: Duration(milliseconds: 800))
          : null,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: accent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: text.copyWith(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: grouped,
        elevation: 0,
        shape: controlShape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 0.5,
        space: 0.5,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: accent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        shape: controlShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: controlShape,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: controlShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: controlShape),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: grouped,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: grouped,
        surfaceTintColor: Colors.transparent,
        constraints: const BoxConstraints(maxWidth: 640),
        shape: tokens.sheetShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: grouped,
        shape: controlShape,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surfaceContainerHigh,
        contentTextStyle: text.copyWith(fontSize: 15, color: foreground),
        actionTextColor: accent,
        disabledActionTextColor: secondary,
        closeIconColor: foreground,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
    );
  }

  /// The app's font for text inside Cupertino widgets, which take nothing
  /// from the Material text theme and would show the system's.
  static CupertinoThemeData _cupertinoFont(String? family, Color accent) {
    final type = CupertinoTextThemeData(primaryColor: accent);
    TextStyle font(TextStyle style) => style.copyWith(fontFamily: family);
    return CupertinoThemeData(
      textTheme: type.copyWith(
        textStyle: font(type.textStyle),
        actionTextStyle: font(type.actionTextStyle),
        actionSmallTextStyle: font(type.actionSmallTextStyle),
        tabLabelTextStyle: font(type.tabLabelTextStyle),
        pickerTextStyle: font(type.pickerTextStyle),
        dateTimePickerTextStyle: font(type.dateTimePickerTextStyle),
      ),
    );
  }

  @override
  MosixTheme copyWith({
    Color? chromeSurface,
    MosixAccent? accent,
    bool? useSystemFont,
    String? fontFamily,
    double? glassClarity,
    bool? glassOutlines,
    bool? pureBlack,
  }) => MosixTheme(
    chromeSurface: chromeSurface ?? this.chromeSurface,
    accent: accent ?? this.accent,
    useSystemFont: useSystemFont ?? this.useSystemFont,
    fontFamily: fontFamily ?? this.fontFamily,
    glassClarity: glassClarity ?? this.glassClarity,
    glassOutlines: glassOutlines ?? this.glassOutlines,
    pureBlack: pureBlack ?? this.pureBlack,
  );

  @override
  MosixTheme lerp(covariant MosixTheme? other, double t) => MosixTheme(
    chromeSurface: Color.lerp(chromeSurface, other?.chromeSurface, t),
    accent: t < 0.5 ? accent : other?.accent ?? accent,
    fontFamily: t < 0.5 ? fontFamily : other?.fontFamily,
    useSystemFont: t < 0.5
        ? useSystemFont
        : other?.useSystemFont ?? useSystemFont,
    glassClarity:
        glassClarity +
        ((other?.glassClarity ?? glassClarity) - glassClarity) * t,
    glassOutlines: t < 0.5
        ? glassOutlines
        : other?.glassOutlines ?? glassOutlines,
    pureBlack: t < 0.5 ? pureBlack : other?.pureBlack ?? pureBlack,
  );

  @override
  bool operator ==(Object other) =>
      other is MosixTheme &&
      other.chromeSurface == chromeSurface &&
      other.accent == accent &&
      other.useSystemFont == useSystemFont &&
      other.fontFamily == fontFamily &&
      other.glassClarity == glassClarity &&
      other.glassOutlines == glassOutlines &&
      other.pureBlack == pureBlack;

  @override
  int get hashCode => Object.hash(
    chromeSurface,
    accent,
    useSystemFont,
    fontFamily,
    glassClarity,
    glassOutlines,
    pureBlack,
  );
}

extension MosixThemeContext on BuildContext {
  bool get isMosix => Theme.of(this).extension<MosixTheme>() != null;
}

/// Marks a computer's Settings list. Sheets and dialogs capture the themes
/// they open from; as the nearest one, this hands them the theme outside it.
class _DesktopSettingsScope extends InheritedTheme {
  const _DesktopSettingsScope({required this.outside, required super.child});

  final ThemeData outside;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      Theme(data: outside, child: child);

  @override
  bool updateShouldNotify(_DesktopSettingsScope oldWidget) => false;
}

/// Settings uses iOS's inset grouped surfaces while the music library keeps
/// its artwork-led, plain background. On a computer its groups are gray
/// boxes in the desktop's type instead ([desktopList]).
class MosixSettingsTheme extends StatelessWidget {
  const MosixSettingsTheme({super.key, required this.child});

  final Widget child;

  // Reusing the derived theme keeps rebuilds from notifying the whole page.
  static final _themes = Expando<ThemeData>();
  static final _sheetThemes = Expando<ThemeData>();
  static final _desktopThemes = Expando<ThemeData>();

  /// Whether Settings draws as a computer's list here: each group a rounded
  /// gray box of rows parted by hairlines, in the desktop's type.
  static bool desktopList(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_DesktopSettingsScope>() != null;

  /// The widest a computer's Settings page runs, centered in its pane: rows
  /// read across a short line, not across a full-screen window.
  static const double desktopColumnWidth = 1080;

  /// A group's inset from either side of the page on a computer.
  static const double desktopColumnEdge = 20;

  /// The corner radius of a computer's Settings group.
  static const double desktopGroupRadius = 10;

  /// The fill of a computer's Settings group: a step lighter than the page
  /// in the dark, pure black included, and a step darker in the light.
  static Color desktopGroupColor(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Color.alphaBlend(
      theme.colorScheme.onSurface.withValues(alpha: dark ? 0.08 : 0.045),
      theme.scaffoldBackgroundColor,
    );
  }

  static ThemeData _desktopTheme(ThemeData theme) {
    final text = theme.textTheme;
    TextStyle? sized(TextStyle? style, double size, [FontWeight? weight]) =>
        style?.copyWith(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: 0,
          height: 1.25,
        );
    return theme.copyWith(
      // Hairlines that read on a group box's gray as well as on the page.
      colorScheme: theme.colorScheme.copyWith(
        outlineVariant: theme.colorScheme.onSurface.withValues(alpha: 0.1),
      ),
      textTheme: text.copyWith(
        titleLarge: sized(text.titleLarge, 17, FontWeight.w600),
        titleMedium: sized(text.titleMedium, 15, FontWeight.w600),
        titleSmall: sized(text.titleSmall, 13, FontWeight.w600),
        bodyLarge: sized(text.bodyLarge, 15),
        bodyMedium: sized(text.bodyMedium, 13),
        bodySmall: sized(text.bodySmall, 13),
        labelLarge: sized(text.labelLarge, 14),
        labelMedium: sized(text.labelMedium, 12),
      ),
      extensions: [
        for (final extension in theme.extensions.values)
          if (extension is AppTokens)
            extension.copyWith(
              rowPaddingH: 14,
              rowPaddingV: 10,
              rowPaddingVCompact: 9,
              rowMinHeight: 26,
              rowChevronSize: 13,
              minTouchTarget: 28,
            )
          else
            extension,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // The desktop Settings form keeps the window's plain background.
    if (!context.isMosix || MosixSettingsForm.of(context)) return child;
    final theme = Theme.of(context);
    if (isDesktopPlatform && MosixPageSheetScope.maybeOf(context) == null) {
      // A page inside Settings is already in the list.
      if (desktopList(context)) return child;
      return Theme(
        data: _desktopThemes[theme] ??= _desktopTheme(theme),
        child: _DesktopSettingsScope(
          outside: theme,
          // The pages' own buttons become capsule push buttons.
          child: DesktopPushButtonScope(child: child),
        ),
      );
    }
    final dark = theme.brightness == Brightness.dark;
    // A page sheet sits one level up, so its groups take the next fill.
    final inSheet = MosixPageSheetScope.maybeOf(context) != null;
    final background = inSheet
        ? mosixPageSheetColor(context)
        : dark
        ? Colors.black
        : const Color(0xfff2f2f7);
    final group = dark
        ? (inSheet ? const Color(0xff2c2c2e) : const Color(0xff1c1c1e))
        : Colors.white;
    final themes = inSheet ? _sheetThemes : _themes;
    return Theme(
      data: themes[theme] ??= theme.copyWith(
        scaffoldBackgroundColor: background,
        extensions: [
          for (final extension in theme.extensions.values)
            if (extension is AppTokens)
              extension.copyWith(radiusCard: 24)
            else
              extension,
        ],
        colorScheme: theme.colorScheme.copyWith(
          surface: background,
          surfaceContainer: group,
        ),
        appBarTheme: theme.appBarTheme.copyWith(backgroundColor: background),
      ),
      child: ColoredBox(color: background, child: child),
    );
  }
}
