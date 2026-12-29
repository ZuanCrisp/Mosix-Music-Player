import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/theme/app_theme.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/settings_group.dart';

import 'support/app_icon_finder.dart';

void main() {
  for (final mosix in [false, true]) {
    final style = mosix ? 'Mosix' : 'Material';
    final arrow = mosix ? CupertinoIcons.forward : Icons.chevron_right;

    testWidgets('a choice row shows a check or nothing, never the page arrow '
        '($style)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: mosix ? MosixTheme.build(Brightness.light) : AppTheme.light(),
          home: Scaffold(
            body: SettingsGroup(
              children: [
                SettingsItem(title: 'Opens a page', onTap: () {}),
                SettingsItem(
                  title: 'Picked',
                  selected: true,
                  trailing: const SettingsChoiceMark(selected: true),
                  onTap: () {},
                ),
                SettingsItem(
                  title: 'Not picked',
                  trailing: const SettingsChoiceMark(selected: false),
                  onTap: () {},
                  showDivider: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      Finder inRow(String title, Finder what) => find.descendant(
        of: find.ancestor(
          of: find.text(title),
          matching: find.byType(SettingsItem),
        ),
        matching: what,
      );

      expect(inRow('Opens a page', findAppIcon(arrow)), findsOneWidget);
      for (final title in ['Picked', 'Not picked']) {
        expect(inRow(title, findAppIcon(arrow)), findsNothing);
      }
      expect(inRow('Picked', findAppIcon(Icons.check)), findsOneWidget);
      final unpicked = inRow('Not picked', findAppIcon(Icons.check));
      if (mosix) {
        expect(unpicked, findsNothing);
      } else {
        // Material fades the check out where it leaves.
        final fade = find.ancestor(
          of: unpicked,
          matching: find.byType(AnimatedOpacity),
        );
        expect(tester.widget<AnimatedOpacity>(fade.first).opacity, 0);
      }
      // The empty slot is as wide as the check, so the titles wrap alike.
      expect(
        tester.getSize(inRow('Picked', find.byType(SettingsChoiceMark))).width,
        tester
            .getSize(inRow('Not picked', find.byType(SettingsChoiceMark)))
            .width,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
