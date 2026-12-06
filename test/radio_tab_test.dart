import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/screens/radio_tab.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/radio/radio_tab_toolbar.dart';

/// A stand-in page that scrolls like the real ones, led by a computer's
/// toolbar with [buttons] and [search] where the tab gives one.
Widget _page(String name, {List<Widget> buttons = const [], Widget? search}) =>
    Builder(
      builder: (context) => CustomScrollView(
        slivers: [
          ?radioTabHeader(context, buttons: buttons, search: search),
          SliverList.builder(
            itemCount: 30,
            itemBuilder: (_, index) => ListTile(title: Text('$name $index')),
          ),
        ],
      ),
    );

/// A stand-in page that records each time it is created.
class _CountedPage extends StatefulWidget {
  const _CountedPage(this.name, this.created);

  final String name;
  final List<String> created;

  @override
  State<_CountedPage> createState() => _CountedPageState();
}

class _CountedPageState extends State<_CountedPage> {
  @override
  void initState() {
    super.initState();
    widget.created.add(widget.name);
  }

  @override
  Widget build(BuildContext context) => _page(widget.name);
}

Future<AppLocalizations> _pump(
  WidgetTester tester, {
  required bool mosix,
  List<Widget>? pages,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(() => radioTabPage.value = RadioTabPage.stations);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: mosix ? MosixTheme.build(Brightness.dark) : AppTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RadioTab(
          pages: pages ?? [_page('station'), _page('show'), _page('book')],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(RadioTab)));
}

void main() {
  for (final mosix in [false, true]) {
    final style = mosix ? 'Mosix' : 'Material';

    testWidgets('Radio switches between its three pages ($style)', (
      tester,
    ) async {
      final l10n = await _pump(tester, mosix: mosix);
      final switcher = mosix
          ? find.byType(MosixSegmentedControl)
          : find.byType(TabBar);
      expect(switcher, findsOneWidget);
      expect(find.byType(mosix ? TabBar : MosixSegmentedControl), findsNothing);
      expect(find.text(l10n.navRadio), findsWidgets);
      expect(find.text('station 0'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: switcher,
          matching: find.text(l10n.libraryPodcasts),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('show 0'), findsOneWidget);
      expect(find.text('station 0'), findsNothing);
      expect(radioTabPage.value, RadioTabPage.podcasts);

      // A link that opens a book picks the page first.
      radioTabPage.value = RadioTabPage.audiobooks;
      await tester.pumpAndSettle();
      expect(find.text('book 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Mosix pages follow a swipe, and the selection moves as the '
      'page passes halfway', (tester) async {
    await _pump(tester, mosix: true);
    int selected() => tester
        .widget<MosixSegmentedControl>(find.byType(MosixSegmentedControl))
        .selectedIndex;
    final finger = await tester.startGesture(
      tester.getCenter(find.text('station 2')),
    );
    await finger.moveBy(const Offset(-40, 0));
    await finger.moveBy(const Offset(-100, 0));
    await tester.pump();
    // Both pages show under the finger, the new one beside the old.
    expect(find.text('station 2'), findsOneWidget);
    expect(find.text('show 2'), findsOneWidget);
    expect(selected(), 0);
    await finger.moveBy(const Offset(-120, 0));
    await tester.pump();
    expect(selected(), 1);
    expect(radioTabPage.value, RadioTabPage.stations);
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('station 2'), findsNothing);
    expect(radioTabPage.value, RadioTabPage.podcasts);
    expect(selected(), 1);

    // The page swiped to scrolls with the header, as one opened by a tap.
    await tester.drag(find.text('show 6'), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('show 0'), findsNothing);
    await tester.fling(find.text('show 14'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('station 2'), findsOneWidget);
    expect(radioTabPage.value, RadioTabPage.stations);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short Mosix swipe goes back to the page it left', (
    tester,
  ) async {
    await _pump(tester, mosix: true);
    await tester.drag(find.text('station 2'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.text('station 2'), findsOneWidget);
    expect(find.text('show 2'), findsNothing);
    expect(radioTabPage.value, RadioTabPage.stations);
    expect(
      tester
          .widget<MosixSegmentedControl>(find.byType(MosixSegmentedControl))
          .selectedIndex,
      0,
    );
  });

  testWidgets('on a desktop, Mosix pages change only by the segmented '
      'control', (tester) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    await _pump(tester, mosix: true);
    await tester.fling(find.text('station 2'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('station 2'), findsOneWidget);
    expect(radioTabPage.value, RadioTabPage.stations);
  });

  testWidgets('a Mosix computer takes a compact control, centered', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    await _pump(tester, mosix: true);
    tester.view.physicalSize = const Size(1000, 900);
    await tester.pumpAndSettle();
    final control = find.byType(MosixSegmentedControl);
    expect(tester.widget<MosixSegmentedControl>(control).compact, isTrue);
    final rect = tester.getRect(control);
    expect(rect.height, 36);
    // As wide as its labels, not the page.
    expect(rect.width, lessThanOrEqualTo(480));
    expect(rect.center.dx, closeTo(500, 0.5));
  });

  testWidgets('on a Mosix computer the title leaves with the page', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    final l10n = await _pump(tester, mosix: true);
    tester.view.physicalSize = const Size(1000, 900);
    await tester.pumpAndSettle();
    expect(find.text(l10n.navRadio).hitTestable(), findsOneWidget);
    final title = tester.getRect(find.text(l10n.navRadio));
    // Under the toolbar's row.
    expect(title.top, greaterThanOrEqualTo(52));

    await tester.drag(find.text('station 3'), const Offset(0, -700));
    await tester.pumpAndSettle();
    // No bar keeps a small title, as on the reference app's Radio page.
    expect(find.text(l10n.navRadio).hitTestable(), findsNothing);
    // The toolbar stays, and with it the switcher.
    final control = find.byType(MosixSegmentedControl);
    expect(tester.getRect(control).center.dy, closeTo(26, 0.5));
    await tester.tap(
      find.descendant(of: control, matching: find.text(l10n.libraryPodcasts)),
    );
    await tester.pumpAndSettle();
    expect(radioTabPage.value, RadioTabPage.podcasts);
  });

  testWidgets('a Mosix computer sets the page tools in the toolbar, after '
      'the switcher', (tester) async {
    debugDesktopPlatformOverride = true;
    addTearDown(() => debugDesktopPlatformOverride = null);
    const add = Key('add');
    const search = Key('search');
    await _pump(
      tester,
      mosix: true,
      pages: [
        _page(
          'station',
          buttons: [
            IconButton(
              key: add,
              tooltip: 'Add',
              icon: const Icon(Icons.add),
              onPressed: () {},
            ),
          ],
          search: const SizedBox(key: search, height: 36, width: 400),
        ),
        _page('show'),
        _page('book'),
      ],
    );
    tester.view.physicalSize = const Size(1400, 900);
    await tester.pumpAndSettle();
    final control = tester.getRect(find.byType(MosixSegmentedControl));
    final button = tester.getRect(find.byKey(add));
    final field = tester.getRect(find.byKey(search));
    expect(control.center.dx, closeTo(700, 0.5));
    // The toolbar's round button and short field, at its end.
    expect(button.size, const Size.square(37));
    expect(field.width, 220);
    expect(field.right, 1400 - 8);
    expect(button.right, lessThan(field.left));
    for (final rect in [control, button, field]) {
      expect(rect.center.dy, closeTo(26, 0.5));
    }

    // A narrow window moves the switcher off the tools.
    tester.view.physicalSize = const Size(640, 900);
    await tester.pumpAndSettle();
    final narrow = tester.getRect(find.byType(MosixSegmentedControl));
    expect(narrow.right, lessThan(tester.getRect(find.byKey(add)).left));
    expect(tester.takeException(), isNull);
    // A Mac's density: buttons keep no touch padding.
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a Mosix page left and returned to is not built again', (
    tester,
  ) async {
    final created = <String>[];
    final l10n = await _pump(
      tester,
      mosix: true,
      pages: [
        for (final name in ['station', 'show', 'book'])
          _CountedPage(name, created),
      ],
    );
    Future<void> open(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await open(l10n.libraryPodcasts);
    await open(l10n.libraryLiveRadio);
    await open(l10n.libraryAudiobooks);
    await open(l10n.libraryPodcasts);
    expect(created, ['station', 'show', 'book']);
    expect(find.text('show 0'), findsOneWidget);
    expect(find.text('station 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a kept Mosix page stays where it was scrolled', (tester) async {
    await _pump(tester, mosix: true);
    // A link can open another page while the header is folded away.
    Future<void> open(RadioTabPage page) async {
      radioTabPage.value = page;
      await tester.pumpAndSettle();
    }

    await tester.drag(find.text('station 6'), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('station 0'), findsNothing);
    final left = tester.getTopLeft(find.text('station 12'));

    await open(RadioTabPage.podcasts);
    expect(find.text('show 0'), findsOneWidget);
    await tester.drag(find.text('show 6'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('show 0'), findsNothing);

    await open(RadioTabPage.stations);
    expect(tester.getTopLeft(find.text('station 12')), left);
    await open(RadioTabPage.podcasts);
    expect(find.text('show 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Material pages also follow a swipe', (tester) async {
    await _pump(tester, mosix: false);
    await tester.fling(find.text('station 2'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('show 2'), findsOneWidget);
    expect(radioTabPage.value, RadioTabPage.podcasts);
  });
}
