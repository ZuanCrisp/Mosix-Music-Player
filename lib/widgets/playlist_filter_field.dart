import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';

/// The text field of a playlist's filter sheet. It owns its controller, so the
/// controller lives exactly as long as the field, including while the sheet
/// animates closed.
class PlaylistFilterField extends StatefulWidget {
  const PlaylistFilterField({
    super.key,
    required this.initialValue,
    required this.onChanged,
    this.autofocus = false,
  });

  final String initialValue;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  State<PlaylistFilterField> createState() => _PlaylistFilterFieldState();
}

class _PlaylistFilterFieldState extends State<PlaylistFilterField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    setState(() {});
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    autofocus: widget.autofocus,
    decoration: InputDecoration(
      labelText: context.l10n.playlistFilterTracks,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: context.l10n.libraryFilterReset,
              onPressed: () {
                _controller.clear();
                _changed('');
              },
              icon: const Icon(Icons.close),
            ),
    ),
    onChanged: _changed,
  );
}
