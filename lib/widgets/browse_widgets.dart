import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoButton, CupertinoIcons;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassBackdropGroup;
import 'package:material_ui/material_ui.dart';
import 'package:mosix/theme/app_tokens.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_choice_chip.dart';
import 'package:mosix/widgets/expressive_pressable.dart' show PhonePressable;
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/settings_group.dart';
import 'package:mosix/widgets/sliver_layout_info_builder.dart';

/// Where a page's tiles and chips start, in line with its rows.
double browseTileInset(BuildContext context) =>
    context.isMosix ? 20 : context.tokens.gapLg;

/// Single-choice filter chips in one row that scrolls, with [leading] before
/// them. Desktop wraps the chips, since a mouse cannot swipe a clipped row.
class ChoiceChipRow extends StatelessWidget {
  const ChoiceChipRow({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    required this.inset,
    this.leading,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// The space before the first chip and after the last one.
  final double inset;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final mosix = context.isMosix;
    final chips = [
      ?leading,
      for (final (index, label) in labels.indexed)
        mosix
            ? MosixFilterChip(
                label: label,
                selected: index == selected,
                onTap: () => onSelected(index),
              )
            : AppChoiceChip(
                label: Text(label),
                selected: index == selected,
                singleChoice: true,
                onSelected: (_) => onSelected(index),
              ),
    ];
    // The chips never overlap, so their glass shares one backdrop read.
    return GlassBackdropGroup(
      child: isDesktopPlatform
          ? Padding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: chips,
              ),
            )
          : SingleChildScrollView(
              // Its own slot, or it would restore the page's scroll offset.
              key: const PageStorageKey('choice-chip-row'),
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Row(spacing: 8, children: chips),
            ),
    );
  }
}

/// Labeled tiles in a grid sliver, one per genre or category to open.
class BrowseTileGrid extends StatelessWidget {
  const BrowseTileGrid({
    super.key,
    required this.labels,
    required this.onOpen,
    required this.inset,
    this.minTileWidth = 150,
  });

  final List<String> labels;
  final ValueChanged<int> onOpen;
  final double inset;

  /// The narrowest a tile gets: short labels fit three across a phone.
  final double minTileWidth;

  static const _gap = 8.0;

  /// The narrowest a Mosix column gets: two across a phone.
  static const _plainColumnWidth = 150.0;
  static const _plainColumnGap = 16.0;

  /// Mosix lists what can be opened as plain rows in columns, each over a
  /// hairline, where Material fills a tile. No chevron: in half a phone's
  /// width it cut the longer names short.
  Widget _plainRows(BuildContext context, double width) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final columns =
        ((width + _plainColumnGap) / (_plainColumnWidth + _plainColumnGap))
            .floor()
            .clamp(2, 6);
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: _plainColumnGap,
        // A 44pt row and its hairline.
        mainAxisExtent: MediaQuery.textScalerOf(context).scale(22) + 23,
      ),
      itemCount: labels.length,
      itemBuilder: (context, index) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => onOpen(index),
          child: Column(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    labels[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
          ),
        ),
      ),
    );
  }

  /// A Mosix computer sets them as the reference app's explore buttons:
  /// filled 56pt capsules in columns, a chevron at the end, dimming while
  /// pressed.
  Widget _exploreButtons(BuildContext context, double width) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final columns = ((width + 20) / (300 + 20)).floor().clamp(2, 4);
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 20,
        mainAxisSpacing: 12,
        mainAxisExtent: 56,
      ),
      itemCount: labels.length,
      itemBuilder: (context, index) => CupertinoButton(
        padding: const EdgeInsetsDirectional.only(start: 16, end: 20),
        minimumSize: Size.zero,
        borderRadius: BorderRadius.circular(12),
        // 62 on the reference app's 35 page.
        color: colors.onSurface.withValues(alpha: dark ? 0.12 : 0.05),
        onPressed: () => onOpen(index),
        child: Row(
          children: [
            Expanded(
              child: Text(
                labels[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: family,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              CupertinoIcons.chevron_forward,
              size: 14,
              color: colors.onSurface,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mosix = context.isMosix;
    final fill = mosix
        ? MosixTheme.controlFill(context)
        : settingsGroupColor(context);
    final radius = BorderRadius.circular(mosix ? 12 : 16);
    final height = MediaQuery.textScalerOf(context).scale(20) + 32;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: SliverLayoutInfoBuilder<double>(
        select: (constraints) => constraints.crossAxisExtent,
        builder: (context, width) {
          if (mosix && isDesktopPlatform) {
            return _exploreButtons(context, width);
          }
          if (mosix) return _plainRows(context, width);
          final columns = ((width + _gap) / (minTileWidth + _gap))
              .floor()
              .clamp(2, 8);
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: _gap,
              crossAxisSpacing: _gap,
              mainAxisExtent: height,
            ),
            itemCount: labels.length,
            // A tile gives under a press, as the station cells around it do.
            itemBuilder: (context, index) => PhonePressable(
              builder: (context, onPress) => Material(
                color: fill,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onOpen(index),
                  onHighlightChanged: onPress,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        labels[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
