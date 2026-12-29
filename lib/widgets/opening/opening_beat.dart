import 'dart:ui';

import 'package:mosix/screens/onboarding/onboarding_motion.dart';
import 'package:mosix/widgets/motion/brand_mark.dart';

/// How far the parts of the mark are from their rest, in steps of
/// [OpeningBeat.legReach]: the two legs of the M, and its still valley.
typedef MarkReach = ({double left, double right, double stem});

/// The legs of the mark while the app loads. The same beat as Android's
/// splash screen, `res/drawable/opening_mark_playing.xml`.
abstract final class OpeningBeat {
  /// Seconds until the beat starts over.
  static const length = 1.8;

  /// One step of a leg, in the units of the mark's artwork.
  static const legReach = 9.0;

  static const left = [
    (0.0, 0.0),
    (0.3, 7.5),
    (0.6, -3.0),
    (0.9, 5.5),
    (1.2, -1.5),
    (1.5, 8.0),
    (1.8, 0.0),
  ];
  static const right = [
    (0.0, 0.0),
    (0.15, -2.5),
    (0.45, 6.5),
    (0.75, -1.0),
    (1.05, 8.0),
    (1.35, -3.0),
    (1.65, 5.0),
    (1.8, 0.0),
  ];
  static const stem = [
    (0.0, 0.0),
    (0.3, 3.0),
    (0.6, -1.0),
    (0.9, 2.4),
    (1.2, -0.6),
    (1.5, 3.2),
    (1.8, 0.0),
  ];

  static MarkReach at(double seconds, [double strength = 1]) {
    final t = seconds % length;
    return (
      left: _of(left, t) * strength,
      right: _of(right, t) * strength,
      stem: _of(stem, t) * strength,
    );
  }

  static double _of(List<(double, double)> keys, double t) {
    for (var i = 1; i < keys.length; i++) {
      final (end, to) = keys[i];
      if (t > end) continue;
      final (start, from) = keys[i - 1];
      return mix(from, to, smooth((t - start) / (end - start)));
    }
    return 0;
  }
}

/// Paints the mark [height] tall around [center], as `BrandMark.paint` does,
/// with its legs at [reach].
void paintPlayingMark(
  Canvas canvas,
  Offset center,
  double height,
  Color color,
  MarkReach reach,
) => BrandMark.paint(
  canvas,
  center - Offset(height * BrandMark.aspectRatio / 2, height / 2),
  height,
  color,
  left: reach.left * OpeningBeat.legReach,
  right: reach.right * OpeningBeat.legReach,
);
