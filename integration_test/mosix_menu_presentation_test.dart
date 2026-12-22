import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mosix/providers/runtime_profile_provider.dart';
import 'package:mosix/services/custom_font_service.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/mosix_chrome.dart';
import 'package:mosix/widgets/mosix_context_menu.dart';
import 'package:mosix/widgets/mosix_glass_preparation.dart';

import 'performance_probe.dart';

void main() {
  final binding = PerformanceTestBinding.ensureInitialized();
  for (final brightness in Brightness.values) {
    testWidgets('anchored squircle glass with imported font ($brightness)', (
      tester,
    ) async {
      final probe = PerformanceProbe(
        binding,
        tester,
        suite: 'menu_650_${brightness.name}',
      );
      final capture = GlobalKey();
      final button = GlobalKey();
      final temporary = await (await getTemporaryDirectory()).createTemp(
        'font-ui-test-',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final fonts = CustomFontService(directory: () async => temporary);
      final bytes = await rootBundle.load('assets/fonts/InterVariable.ttf');
      final id = await fonts.import(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final family = await fonts.restore(id);
      expect(family, isNotNull);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mosixGlassLevelProvider.overrideWithValue(MosixGlassLevel.liquid),
            mosixBlurEnabledProvider.overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: MosixTheme.build(
              brightness,
              glassClarity: 1,
              fontFamily: family,
            ),
            builder: (_, child) => RepaintBoundary(
              key: capture,
              child: MosixGlassPreparation(child: child!),
            ),
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xff524584),
                          Color(0xffaa6858),
                          Color(0xff355e65),
                        ],
                      ),
                    ),
                  ),
                  const Center(
                    child: Text(
                      'Your music\nYour library',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 120,
                    right: 24,
                    child: Builder(
                      builder: (context) => IconButton(
                        key: button,
                        icon: const Icon(Icons.more_horiz),
                        onPressed: () => showMosixContextMenu<void>(
                          context: context,
                          anchor: mosixMenuAnchor(button.currentContext!),
                          builder: (menuContext) => MosixContextMenu(
                            quickActions: [
                              MosixMenuAction(
                                icon: Icons.favorite_border,
                                label: 'Favorite',
                                onPressed: () {},
                              ),
                              MosixMenuAction(
                                icon: Icons.share_outlined,
                                label: 'Share',
                                onPressed: () {},
                              ),
                            ],
                            groups: [
                              [
                                MosixMenuAction(
                                  icon: Icons.queue_music,
                                  label: 'Add to playlist',
                                  onPressed: () {},
                                ),
                                MosixMenuAction(
                                  icon: Icons.album_outlined,
                                  label: 'Go to album',
                                  subtitle: 'Example album',
                                  onPressed: () {},
                                ),
                                MosixMenuAction(
                                  icon: Icons.person_outline,
                                  label: 'Go to artist',
                                  onPressed: () {},
                                ),
                              ],
                              [
                                MosixMenuAction(
                                  icon: Icons.close,
                                  label: 'Close',
                                  onPressed: () => Navigator.pop(menuContext),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await probe.wait(const Duration(milliseconds: 500));

      Future<void> captureMenu(String phase) async {
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(capture),
          );
          final image = await boundary.toImage(
            pixelRatio: tester.view.devicePixelRatio,
          );
          try {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            final report = binding.reportData ??= <String, dynamic>{};
            final screenshots =
                (report['screenshots'] ??= <Object?>[]) as List<Object?>;
            screenshots.add({
              'screenshotName': 'menu-$phase-${brightness.name}',
              'bytes': png.buffer.asUint8List(
                png.offsetInBytes,
                png.lengthInBytes,
              ),
            });
          } finally {
            image.dispose();
          }
        });
      }

      Future<void> open({bool captureOpening = false}) async {
        await tester.tap(find.byKey(button));
        if (captureOpening) {
          await probe.wait(const Duration(milliseconds: 64));
          final menu = find.byType(MosixContextMenu);
          final motion = ModalRoute.of(tester.element(menu))!.animation!;
          // A timer can fire before the first frame on a busy emulator.
          // Capture after the glass actually starts moving.
          for (var frame = 0; motion.value < 0.28 && frame < 20; frame++) {
            await probe.wait(const Duration(milliseconds: 16));
          }
          final panel = find.byType(MosixGlassPanel);
          expect(tester.getSize(panel).width, greaterThan(0));
          expect(
            tester.getSize(panel).width,
            lessThan(tester.getSize(menu).width),
          );
          expect(tester.widget<MosixGlassPanel>(panel).glassProgress, 1);
          await captureMenu('opening');
        }
        await probe.wait(const Duration(milliseconds: 450));
        expect(find.byType(MosixContextMenu), findsOneWidget);
      }

      Future<void> close({bool captureClosing = false}) async {
        final menu = find.byType(MosixContextMenu);
        final motion = ModalRoute.of(tester.element(menu))!.animation!;
        await tester.tap(find.text('Close'));
        if (captureClosing) {
          for (var frame = 0; motion.value > 0.72 && frame < 20; frame++) {
            await probe.wait(const Duration(milliseconds: 16));
          }
          expect(motion.status, AnimationStatus.reverse);
          expect(motion.value, greaterThan(0));
          await captureMenu('closing');
        }
        await probe.wait(const Duration(milliseconds: 450));
        expect(find.byType(MosixContextMenu), findsNothing);
      }

      await probe.measure('open_close', () async {
        await open();
        await close();
      });
      await open(captureOpening: true);
      final menuContext = tester.element(find.byType(MosixContextMenu));
      expect(Theme.of(menuContext).textTheme.bodyLarge?.fontFamily, family);
      await captureMenu('settled');
      await close(captureClosing: true);
      await probe.finish();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
