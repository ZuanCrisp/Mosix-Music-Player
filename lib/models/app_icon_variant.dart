import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/models/theme_settings.dart';

/// The launcher icons: the M mark and its background in other hues. Ids are shared with the native side.
enum AppIconVariant {
  // Artwork values, kept equal to android/.../values/app_icon_colors.xml and
  // the iOS AppIcon sets (test/launcher_icon_test.dart checks both).
  brand('brand', 0xFF000000, 0xFFE0E3E7),
  green('green', 0xFF304E33, 0xFFC8EBC8),
  purple('purple', 0xFF4B4263, 0xFFE9DDFF),
  blue('blue', 0xFF324963, 0xFFD1E4FF),
  red('red', 0xFF673B36, 0xFFFFDAD5),
  orange('orange', 0xFF61401E, 0xFFFFDCBE),
  pink('pink', 0xFF643B48, 0xFFFFD8E2),
  ink('ink', 0xFF121616, 0xFFBBEBEC),

  /// White under a black mark. Only ever a pick.
  white('white', 0xFFFFFFFF, 0xFF030304),

  /// The brand icon in a Santa hat, standing in snow. A drawing of its own,
  /// offered only while the holiday snow is in season.
  holiday('holiday', 0xFF000000, 0xFFE0E3E7);

  const AppIconVariant(this.id, this.backgroundValue, this.markValue);

  final String id;
  final int backgroundValue;
  final int markValue;

  Color get background => Color(backgroundValue);
  Color get mark => Color(markValue);

  /// The color whose hue finds this icon. The brand icon is black, so it
  /// stands for the teal that no other icon has.
  int get hueValue => this == brand ? 0xFF1E4E4F : backgroundValue;

  /// The icons to pick from; the holiday one leads while it is in [season].
  static List<AppIconVariant> offered({required bool season}) => [
    if (season) holiday,
    for (final icon in values)
      if (icon != holiday) icon,
  ];

  /// The brand icon for an unknown or missing id.
  static AppIconVariant fromId(String? id) => values.firstWhere(
    (icon) => icon.id == id,
    orElse: () => AppIconVariant.brand,
  );
}

/// Below this HCT chroma a color has no hue to follow; it gets the Ink icon.
const double kAppIconGreyChroma = 8;

double _hueDistance(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// The icon of the nearest hue. The preset colors land on their own icon:
/// the two greens on Green, the two pinks on Pink, the teal on the brand icon.
AppIconVariant appIconForColor(Color color) {
  final hct = Hct.fromInt(color.toARGB32());
  if (hct.chroma < kAppIconGreyChroma) return AppIconVariant.ink;
  AppIconVariant? best;
  var bestDistance = double.infinity;
  for (final icon in AppIconVariant.values) {
    if (icon == AppIconVariant.ink ||
        icon == AppIconVariant.white ||
        icon == AppIconVariant.holiday) {
      continue;
    }
    final distance = _hueDistance(hct.hue, Hct.fromInt(icon.hueValue).hue);
    if (distance < bestDistance) {
      best = icon;
      bestDistance = distance;
    }
  }
  return best ?? AppIconVariant.brand;
}

AppIconVariant appIconForAccent(MosixAccent accent) => switch (accent) {
  MosixAccent.red => AppIconVariant.red,
  MosixAccent.orange => AppIconVariant.orange,
  MosixAccent.green => AppIconVariant.green,
  MosixAccent.teal => AppIconVariant.brand,
  MosixAccent.blue => AppIconVariant.blue,
  MosixAccent.purple => AppIconVariant.purple,
  MosixAccent.pink => AppIconVariant.pink,
};

/// The icon for the app's color: the Mosix accent, else the wallpaper's
/// color while Dynamic Color is on and known, else the chosen seed color.
AppIconVariant matchingAppIcon(ThemeSettings theme, {Color? dynamicPrimary}) {
  if (theme.style == AppThemeStyle.mosix) {
    return appIconForAccent(theme.mosixAccent);
  }
  if (theme.useDynamicColor && dynamicPrimary != null) {
    return appIconForColor(dynamicPrimary);
  }
  return appIconForColor(theme.seedColor);
}
