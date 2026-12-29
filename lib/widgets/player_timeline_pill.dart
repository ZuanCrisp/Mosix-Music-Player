import 'package:material_ui/material_ui.dart';
import 'package:mosix/theme/mosix_theme.dart';

/// The line the times and the pills between them stand on under the Mosix
/// player's timeline: the height of the audio format plate at the default
/// text size.
const double mosixTimelineLineHeight = 23;

/// How far that line is drawn up into the timeline's touch band, so it sits
/// close under the track.
const double mosixTimelineLineLift = 12;

/// A line of text on the Mosix timeline line, such as a time. It is drawn
/// down by the plate's own padding, so both texts share a line, and keeps
/// its height: a row of times alone is as tall as it was.
class MosixTimelineText extends StatelessWidget {
  const MosixTimelineText({super.key, required this.child});

  /// The audio format plate's padding above its text.
  static const double inset = 3;

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Transform.translate(offset: const Offset(0, inset), child: child);
}

/// Centers [child] on the Mosix timeline line.
class MosixTimelineLine extends StatelessWidget {
  const MosixTimelineLine({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: mosixTimelineLineHeight),
    child: Center(widthFactor: 1, heightFactor: 1, child: child),
  );
}

/// The touch target of a pill under the player's timeline. Material centers
/// the pill in it. Mosix sets the pill at its top, on the timeline line:
/// the target then reaches down from the pill and never up over the track.
class PlayerTimelinePillBox extends StatelessWidget {
  const PlayerTimelinePillBox({super.key, required this.child});

  final Widget child;

  /// The height it keeps clear for a finger.
  static double heightOf(BuildContext context) => context.isMosix ? 44 : 48;

  @override
  Widget build(BuildContext context) {
    final mosix = context.isMosix;
    final target = heightOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: target, minWidth: target),
      child: mosix
          ? Align(
              alignment: Alignment.topCenter,
              widthFactor: 1,
              child: MosixTimelineLine(child: child),
            )
          : Center(widthFactor: 1, child: child),
    );
  }
}
