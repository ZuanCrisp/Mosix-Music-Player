import 'package:material_ui/material_ui.dart';

/// The app's mark: the M of `logo.svg`, in one color.
///
/// Drawn rather than decoded, so it is sharp at any size and on screen in
/// the first frame that asks for it.
abstract final class BrandMark {
  /// Width over height of the mark's box, as in the supplied artwork.
  static const double aspectRatio = _width / _height;

  // The artwork's box, in its own units.
  static const double _left = 170;
  static const double _top = 190;
  static const double _width = 684;
  static const double _height = 700;

  static final Path _valley = Path()
    ..addPolygon(const [
      Offset(170, 190),
      Offset(512, 515),
      Offset(854, 190),
      Offset(854, 354),
      Offset(512, 665),
      Offset(170, 354),
    ], true);

  // The legs' tops stay hidden in the valley while the legs move.
  static final Path _leftLeg = Path()
    ..addPolygon(const [
      Offset(170, 272),
      Offset(300, 393),
      Offset(300, 890),
      Offset(170, 760),
    ], true);
  static final Path _rightLeg = Path()
    ..addPolygon(const [
      Offset(854, 272),
      Offset(724, 393),
      Offset(724, 890),
      Offset(854, 760),
    ], true);

  static Path _shape(double left, double right) => Path.combine(
    PathOperation.union,
    Path.combine(
      PathOperation.union,
      _valley,
      left == 0 ? _leftLeg : _leftLeg.shift(Offset(0, left)),
    ),
    right == 0 ? _rightLeg : _rightLeg.shift(Offset(0, right)),
  );

  static final Path _still = _shape(0, 0);

  /// Paints the mark [height] tall with its box's top left at [topLeft].
  /// A [blurSigma] above zero softens it, in logical pixels. [left] and
  /// [right] move its legs down, in the artwork's units.
  static void paint(
    Canvas canvas,
    Offset topLeft,
    double height,
    Color color, {
    double blurSigma = 0,
    double left = 0,
    double right = 0,
  }) {
    if (height <= 0 || color.a == 0) return;
    final scale = height / _height;
    final paint = Paint()..color = color;
    if (blurSigma > 0.05) {
      // In the artwork's units, so the blur keeps its size as it scales.
      paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma / scale);
    }
    canvas
      ..save()
      ..translate(topLeft.dx, topLeft.dy)
      ..scale(scale)
      ..translate(-_left, -_top)
      ..drawPath(left == 0 && right == 0 ? _still : _shape(left, right), paint)
      ..restore();
  }
}
