import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/widgets/mosix_playback_button.dart';
import 'package:mosix/widgets/player_collection_actions.dart';

class MosixPlayerFavoriteButton extends ConsumerStatefulWidget {
  const MosixPlayerFavoriteButton({
    super.key,
    required this.mediaItem,
    this.compact = false,
    this.color,
    this.iconSize,
    this.padding = const EdgeInsets.all(8),
  });

  final MediaItem mediaItem;
  final bool compact;
  final Color? color;
  final double? iconSize;
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<MosixPlayerFavoriteButton> createState() =>
      _MosixPlayerFavoriteButtonState();
}

class _MosixPlayerFavoriteButtonState
    extends ConsumerState<MosixPlayerFavoriteButton> {
  bool _saving = false;

  Future<void> _toggle() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await togglePlayerItemLoved(context, ref, widget.mediaItem);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PlayerItemLoved(
    item: widget.mediaItem,
    builder: (context, loved) => Semantics(
      toggled: loved,
      child: MosixPlaybackButton(
        icon: loved ? CupertinoIcons.star_fill : CupertinoIcons.star,
        tooltip: loved
            ? context.l10n.trackOptionRemoveFromLoved
            : context.l10n.trackOptionAddToLoved,
        color: widget.color ?? Theme.of(context).colorScheme.onSurface,
        iconSize: widget.iconSize ?? (widget.compact ? 28 : 24),
        padding: widget.padding,
        onPressed: _saving ? null : _toggle,
      ),
    ),
  );
}
