import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassAccessibilityScope, LiquidGlassWidgets;
import 'package:mosix/controllers/mosix_glass_warmup.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/theme/mosix_theme.dart';

/// Starts the one-time preparation when the full glass theme is enabled,
/// including switching to Mosix or enabling blur after the app has started.
class MosixGlassPreparation extends ConsumerWidget {
  const MosixGlassPreparation({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contrastBlocked = ref.watch(
      mosixGlassContrastBlockedProvider(MediaQuery.highContrastOf(context)),
    );
    if (!MosixGlassWarmup.isReady &&
        context.isMosix &&
        ref.watch(mosixGlassLevelProvider) == MosixGlassLevel.liquid &&
        MosixTheme.glassClarityOf(context) > 0.2 &&
        !contrastBlocked) {
      unawaited(MosixGlassWarmup.prepare(View.of(context)));
    }
    // The glass package follows the app's theme rather than the system's,
    // and the app's own rule for when contrast turns glass off.
    return LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: GlassAccessibilityScope(
        reduceTransparency: contrastBlocked,
        child: child,
      ),
    );
  }
}
