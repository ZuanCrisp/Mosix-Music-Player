import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_sliver_header.dart';
import 'package:mosix/widgets/desktop/desktop_window.dart';

void main() {
  tearDown(() {
    debugDesktopPlatformOverride = null;
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
  });

  double glyphAlpha(WidgetTester tester) => tester
      .widget<IconButton>(find.byType(IconButton))
      .style!
      .foregroundColor!
      .resolve({})!
      .a;

  testWidgets('a toolbar disc grays while another app is in front', (
    tester,
  ) async {
    debugDesktopPlatformOverride = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: MosixTheme.build(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: MosixToolbarDisc(
              tooltip: 'Sort',
              icon: Icons.sort,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(glyphAlpha(tester), 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(desktopWindowActive.value, isFalse);
    expect(glyphAlpha(tester), lessThan(0.5));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(glyphAlpha(tester), 1);
  });

  testWidgets('a phone or tablet keeps the active look', (tester) async {
    debugDesktopPlatformOverride = false;
    desktopWindowActive;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(desktopWindowActive.value, isTrue);
  });
}
