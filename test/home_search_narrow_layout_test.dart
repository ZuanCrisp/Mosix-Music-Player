import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/models/extension.dart';
import 'package:mosix/screens/home_tab.dart';
import 'package:mosix/widgets/animation_utils.dart';
import 'package:mosix/widgets/cached_cover_image.dart';
import 'package:mosix/widgets/mosix_chrome.dart';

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
<<<<<<< HEAD
/// The Material values were re-recorded when Inter became the fallback for
/// symbols missing from Google Sans Flex; nothing else changed.
=======
/// The Material phone, landscape and tablet values were re-recorded for the
/// refreshed look's neutral surfaces, bold type, pills and plain result rows.
/// The Mosix and desktop values, stale since their last recording, were
/// re-recorded with it; that refresh did not change what they paint.
/// The Material phone and landscape values were re-recorded when the result
/// rows became boxed connected runs again; the others did not change.
/// The Material phone, landscape and tablet values were re-recorded when the
/// refreshed look took the scheme's tinted surfaces and selected container
/// back; only colours changed, the others did not change.
/// The Material phone and landscape values were re-recorded when the pinned
/// bar became see-through and took the page's title; the others did not.
/// The Material phone and landscape values were re-recorded when result row
/// boxes gained the press's ink surface, an unclipped, unpainted shape.
/// The Material desktop value was re-recorded when a Material computer took
/// the refreshed theme; the Mosix values did not change.
/// The Material tablet and desktop values were re-recorded when an artist
/// without a picture took the tonal placeholder there; the others did not.
/// The Material phone, tablet and desktop values were re-recorded when every
/// refreshed bar became see-through, header lines only; Mosix did not change.
/// The Material tablet and desktop values were re-recorded when their
/// filter chips took the phone's pill; the phone and Mosix did not change.
/// The Material desktop value was re-recorded when a computer's root header
/// grew 12 dp to rest its title whole; the rows below only moved down.
/// The Material tablet and desktop values were re-recorded when Search took
/// the phone's boxed runs and headings there; the phone and Mosix did not.
/// The Mosix desktop value was re-recorded when a song without a cover took
/// the cover's 4dp clip around its placeholder, for the artwork repair.
/// The Material values were re-recorded when a revealed row's fade became an
/// animated layer; without the old full-opacity lines they are the same.
/// The Material values were re-recorded when the section headings moved to
/// the page title's edge; the Mosix values did not change.
/// The Material values were re-recorded when the provider and Sort buttons
/// took the sizes of Flutter's Expressive buttons, and with them all but the
/// Mosix desktop value when the Tracks filter was named Songs.
/// The Material values were re-recorded when the page's ground moved behind
/// its scaffold, for the colours of an extension's page; the scaffold's own
/// line is the only one that changed.

>>>>>>> theirs
/// A narrow layout must paint exactly these.
/// A deliberate change to
/// the phone rows records new values; the failure prints the fingerprint.
const _baseFingerprints = {
<<<<<<< HEAD
  'phone Material': '671f5007bd4e03d4a4a162e964d075f1e374ff82',
  'phone Mosix': '77a774285bc7c74bf9f9e33f41f813ead652c542',
  'landscape phone Material': '3031b0c93633aae0205175dda04e824058dc7837',
  'landscape phone Mosix': '53fa75a06649e4ed64cf685c71e7f9a069acc988',
  'portrait tablet Material': 'e815046fe5014a4d9fcd1a6d7b2f6120eafe6bdd',
  'portrait tablet Mosix': 'c97a25b634fb5f5daee252f0b8a99f2e38712247',
  'narrow desktop window Material': '6fa630e3cb61a1d6d732adab2302696b43e88efb',
  'narrow desktop window Mosix': '4b1a2773fa57cf4ac5a420a3b3a922ef0cac45d0',
=======
  'phone Material': '5801b547d1f3150788b82ae8b3af770d5d9e568f',
  'phone Mosix': 'be9583d2edb6278275ae1c1c59f817eccb297926',
  'landscape phone Material': 'a1bc6dbc2cc779488eec49e2dd7e5b7d327b64ab',
  'landscape phone Mosix': '3c02aed48366a31a3d008a1aeb4f4e85d02d9ecd',
  'portrait tablet Material': '7f82b6a0d5f51ba8b717dc5e5511efbc7e0489a1',
  'portrait tablet Mosix': 'f17543567aee71b5e957e55a4aeca3aa802c6779',
  'narrow desktop window Material': '9812b6a48818e4ef47325e01197f3b7270c75c71',
  'narrow desktop window Mosix': 'b0438fd3669f6db9f9cffd9a264c5c58285e5789',
>>>>>>> theirs
};

void main() {
  for (final mosix in [false, true]) {
    testWidgets('results land where the skeleton had them (Mosix: $mosix)', (
      tester,
    ) async {
      Future<void> search({required bool holdLoading}) => pumpSearchFixture(
        tester,
        size: const Size(411, 900),
        mosix: mosix,
        results: SearchFixtureResults(holdLoading: holdLoading),
        filters: searchFixtureAllFilters,
      );
      await search(holdLoading: true);

      final cover = find.descendant(
        of: find.byType(HomeSearchSkeleton),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SkeletonBox &&
              widget.width == widget.height &&
              widget.width > 40,
        ),
      );
      final loading = tester.getCenter(cover.first).dy;
      final heading = find.descendant(
        of: find.byType(HomeSearchSkeleton),
        matching: find.byWidgetPredicate(
          (widget) => widget is SkeletonBox && widget.height == 16,
        ),
      );
      // The page title's edge.
      final edge = mosix ? 20.0 : 24.0;
      expect(tester.getTopLeft(heading.first).dx, edge);

      await search(holdLoading: false);
      expect(
        tester.getCenter(find.byType(LocalOrNetworkCoverImage).first).dy,
        closeTo(loading, 1),
      );
      expect(tester.getTopLeft(find.text('Artists').last).dx, edge);
    });
  }

  testWidgets('an extension names the common filters in the app language', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('id')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpSearchFixture(
      tester,
      size: const Size(800, 900),
      mosix: true,
      filters: const [
        SearchFilter(id: 'song', label: 'Songs'),
        SearchFilter(id: 'albums', label: 'Albums'),
        SearchFilter(id: 'video', label: 'Videos'),
      ],
    );
    final chips = [
      for (final chip in tester.widgetList<MosixFilterChip>(
        find.byType(MosixFilterChip),
      ))
        chip.label,
    ];
    final l10n = lookupAppLocalizations(const Locale('id'));
    expect(chips, [
      l10n.historyFilterAll,
      l10n.searchSongs,
      l10n.searchAlbums,
      'Videos',
    ]);
  });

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
