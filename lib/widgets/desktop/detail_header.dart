import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/theme/app_motion.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/cover_palette.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/theme/player_artwork_theme.dart';
import 'package:mosix/utils/adaptive_layout.dart';
import 'package:mosix/utils/image_cache_utils.dart';
import 'package:mosix/widgets/album_detail_header.dart';
import 'package:mosix/widgets/app_icon.dart';
import 'package:mosix/widgets/app_icon_button.dart';
import 'package:mosix/widgets/desktop/context_menu.dart';
import 'package:mosix/widgets/sliver_layout_info_builder.dart';

/// Space below a desktop detail page, so its last rows clear the floating
/// player.
const double desktopDetailBottomInset = 90;

const double _toolbarHeight = 52;

/// The header artwork side for a content column: about a third of it, from
/// 200 to 300.
double desktopDetailArtworkSize(double contentWidth) =>
    (contentWidth * 0.32).clamp(200.0, desktopDetailArtworkMaxSize);

/// The artist line under a desktop detail title, large and in the accent color.
///
/// Pass a [context] inside the header (a `Builder` around the subtitle), so
/// a Material header takes the accent of its artwork scheme.
TextStyle desktopDetailSubtitleStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final textTheme = Theme.of(context).textTheme;
  return context.isMosix
      ? (textTheme.headlineSmall ?? const TextStyle()).copyWith(
          color: scheme.primary,
          fontSize: 24,
          fontWeight: FontWeight.w400,
          height: 1.2,
        )
      : (textTheme.titleLarge ?? const TextStyle()).copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w500,
        );
}

/// The desktop header of album, playlist, folder and artist pages.
///
/// The artwork sits on the left edge of the list below, with the title,
/// [subtitle] and [meta] centered beside it and [actions] along its bottom
/// edge. The page background stays plain. Mosix floats a glass back button
/// and a capsule of [appBarActions] over the pane; Material keeps a toolbar
/// that shows the title once the header scrolls away. [moreMenu] adds a
/// "More" button that opens those groups as a menu.
///
/// In Material, the artwork and details take the scheme of [paletteSource]
/// (a cover URL or local path) through [PlayerArtworkTheme] and
/// [HeaderPalette]; the toolbar and the page below keep the app scheme.
List<Widget> desktopDetailHeaderSlivers(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext context, double size) artwork,
  String? paletteSource,
  bool circularArtwork = false,
  Widget? subtitle,
  Widget? meta,
  Widget? actions,
  List<Widget>? appBarActions,
  List<List<ContextMenuAction>> Function()? moreMenu,
  String? appBarTitle,
  Widget? leading,
  Color? backgroundColor,
}) {
  final theme = Theme.of(context);
  final mosix = context.isMosix;
  // Lines the artwork up with the description and track table below.
  final inset = wideListInset(context) + 20;
  final more = moreMenu == null ? null : HeaderMoreButton(groups: moreMenu);
  final trailing = [...?appBarActions, ?more];

  Widget details(BuildContext context, BoxConstraints constraints) {
    final side = desktopDetailArtworkSize(constraints.maxWidth);
    const gap = 28.0;
    final textWidth = (constraints.maxWidth - side - gap).clamp(
      0.0,
      double.infinity,
    );
    final radius = circularArtwork ? side / 2 : (mosix ? 12.0 : 20.0);
    // Mosix uses continuous corners on rectangular covers.
    final continuous = mosix && !circularArtwork;
    final corners = BorderRadius.circular(radius);
    final shadows = [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.18),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
    ];
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: mosix
              ? Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                )
              // The text theme keeps the app's on-surface color, so the
              // title reads the header scheme directly.
              : Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
        ),
        if (subtitle != null) ...[const SizedBox(height: 2), subtitle],
        if (meta != null) ...[const SizedBox(height: 8), meta],
      ],
    );
    return SizedBox(
      height: side,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: side,
            height: side,
            decoration: continuous
                ? ShapeDecoration(
                    shape: RoundedSuperellipseBorder(borderRadius: corners),
                    shadows: shadows,
                  )
                : BoxDecoration(borderRadius: corners, boxShadow: shadows),
            child: continuous
                ? ClipRSuperellipse(
                    borderRadius: corners,
                    child: artwork(context, side),
                  )
                : ClipRRect(
                    borderRadius: corners,
                    child: artwork(context, side),
                  ),
          ),
          const SizedBox(width: gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    // Large text scales down instead of overflowing the
                    // artwork's height.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(width: textWidth, child: text),
                    ),
                  ),
                ),
                if (actions != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: actions,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  final back =
      leading ??
      (Navigator.canPop(context)
          ? (mosix
                ? HeaderCircleButton(
                    icon: CupertinoIcons.back,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                  )
                : AppIconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    icon: const AppIcon(Icons.arrow_back),
                    onPressed: () => Navigator.maybePop(context),
                  ))
          : null);
  // The bar's title fades on the fast effects spring of the style.
  final titleFade = AppMotion.effectsFast(
    context,
    AppMotionSpec(context.tokens.motionFast, Curves.linear),
  );

  return [
    SliverLayoutInfoBuilder(
      select: (constraints) =>
          appBarTitle != null || (!mosix && constraints.scrollOffset > 200),
      builder: (context, showTitle) {
        return SliverAppBar(
          pinned: true,
          automaticallyImplyLeading: false,
          toolbarHeight: _toolbarHeight,
          // Mosix controls float over the pane.
          backgroundColor: mosix
              ? Colors.transparent
              : backgroundColor ?? theme.colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: mosix ? 0 : null,
          titleSpacing: 0,
          title: AnimatedOpacity(
            opacity: showTitle ? 1 : 0,
            duration: titleFade.duration,
            curve: titleFade.curve,
            child: Text(
              appBarTitle ?? title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          leadingWidth: _toolbarHeight + 12,
          leading: back == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: Center(child: back),
                ),
          actionsPadding: const EdgeInsetsDirectional.only(end: 16),
          actions: trailing.isEmpty
              ? null
              : mosix
              ? [MosixActionCapsule(children: trailing)]
              : trailing,
        );
      },
    ),
    SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 4, inset, 28),
        child: mosix
            ? LayoutBuilder(builder: details)
            // Kept without a source too, so artwork that arrives later
            // moves the scheme instead of rebuilding the header.
            : PlayerArtworkTheme(
                artUri: paletteSource,
                child: Builder(
                  builder: (context) => HeaderPalette(
                    scheme: Theme.of(context).colorScheme,
                    child: LayoutBuilder(builder: details),
                  ),
                ),
              ),
      ),
    ),
  ];
}
