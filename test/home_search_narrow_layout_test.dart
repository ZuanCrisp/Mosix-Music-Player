import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/screens/home_tab.dart';

import 'support/search_results_fixture.dart';

/// What the Search tab paints, as text: every painting box with its global
/// rect and paint attributes, in paint order. Layout-only wrappers are left
/// out, so moving code between widgets keeps the fingerprint while any
/// change to the pixels changes it.
String _paintFingerprint(WidgetTester tester) {
  final lines = <String>[];
  String rect(RenderBox box) {
    final r = box.localToGlobal(Offset.zero) & box.size;
    return '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)} '
        '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';
  }

  void visit(RenderObject object) {
    if (object is RenderBox && object.hasSize) {
      final description = switch (object) {
        RenderParagraph() =>
          'text ${object.text.toStringDeep(minLevel: DiagnosticLevel.info)}',
        RenderDecoratedBox() => 'box ${object.decoration}',
        RenderPhysicalShape() =>
          'shape ${object.color} ${object.elevation} ${object.clipper}',
        RenderPhysicalModel() =>
          'model ${object.color} ${object.elevation} ${object.borderRadius}',
        RenderClipRRect() => 'clip ${object.borderRadius}',
        RenderClipPath() => 'path ${object.clipper}',
        RenderClipOval() => 'oval',
        RenderImage() => 'image',
        RenderOpacity() => 'opacity ${object.opacity}',
        RenderCustomPaint() =>
          'paint ${object.painter?.runtimeType} '
              '${object.foregroundPainter?.runtimeType}',
        _ => null,
      };
      if (description != null) lines.add('${rect(object)} $description');
    }
    object.visitChildren(visit);
  }

  visit(tester.renderObject(find.byType(HomeTab)));
  return lines.join('\n');
}

/// SHA-1 of each fingerprint, recorded on the base layout (commit 44cbb57b)
/// before search results gained cover grids and shelves on wide screens, with
/// the Material values re-recorded when sort and view became a grouped
/// toolbar, the Material desktop value when Home took M3's 24dp window
/// margin, the Mosix values when blue became the default accent, and all
/// values after Search became its own tab and Mosix search rows and filter
/// chips dropped content-layer Liquid Glass. Re-recorded when a short window
/// kept its title in the toolbar (landscape phones), Mosix tab titles moved
/// under the status bar and the desktop search bar cleared the title bar.
/// The Mosix phone and tablet values were re-recorded for the reference
/// phone's 20pt margin, 44pt search field and higher tab title.
/// A narrow layout must paint exactly these.
/// A deliberate change to
/// the phone rows records new values; the failure prints the fingerprint.
const _baseFingerprints = {
  'phone Material': '626980f9bd20df8bab6ea9801af4a443382b677c',
  'phone Mosix': '77a774285bc7c74bf9f9e33f41f813ead652c542',
  'landscape phone Material': '447d352a8108de7cf949d2f62f94f17a9811ba6a',
  'landscape phone Mosix': '53fa75a06649e4ed64cf685c71e7f9a069acc988',
  'portrait tablet Material': '8ca861072d7c1d1c2de404e16f2fc753c9f44a52',
  'portrait tablet Mosix': 'c97a25b634fb5f5daee252f0b8a99f2e38712247',
  'narrow desktop window Material': 'f9a1688de56a7c829a9f11857f2590e2d70b31b7',
  'narrow desktop window Mosix': '4b1a2773fa57cf4ac5a420a3b3a922ef0cac45d0',
};

void main() {
  for (final (name, size, desktop) in [
    ('phone', const Size(430, 1400), false),
    ('landscape phone', const Size(932, 430), false),
    ('portrait tablet', const Size(800, 1280), false),
    ('narrow desktop window', const Size(820, 1400), true),
  ]) {
    for (final mosix in [false, true]) {
      final key = '$name ${mosix ? 'Mosix' : 'Material'}';
      testWidgets('Search results on a $key paint the base layout', (
        tester,
      ) async {
        await pumpSearchFixture(
          tester,
          size: size,
          mosix: mosix,
          desktop: desktop,
        );
        expect(find.text('Found artist 0'), findsOneWidget);
        // A Mosix computer sets collections as flat rows in columns.
        expect(
          find.byType(SliverGrid),
          desktop && mosix ? findsWidgets : findsNothing,
        );

        final fingerprint = _paintFingerprint(tester);
        final hash = sha1.convert(utf8.encode(fingerprint)).toString();
        final expected = _baseFingerprints[key];
        if (hash != expected) debugPrint('$key: $hash\n$fingerprint');
        expect(hash, expected);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
