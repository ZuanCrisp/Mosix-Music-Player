import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/l10n.dart';
import 'package:mosix/services/audio_analysis_cache.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/widgets/app_content_card.dart';
import 'package:mosix/widgets/audio_analysis_widget.dart';
import 'package:mosix/widgets/expressive_pressable.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  const ffmpeg = MethodChannel('flutter.arthenica.com/ffmpeg_kit_event');
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('analysis-card-');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => '${root.path}/support',
    );
    // A kept result without its picture has it drawn again.
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ffmpeg,
      (_) async => null,
    );
  });

  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(ffmpeg, null);
    await root.delete(recursive: true);
  });

  AudioAnalysisData data(String path, {required int bits}) => AudioAnalysisData(
    filePath: path,
    fileSize: 4,
    codec: bits > 0 ? 'flac' : 'mp3',
    sampleRate: 44100,
    channels: 2,
    bitsPerSample: bits,
    duration: 200,
    bitrate: 320000,
    bitDepth: bits > 0 ? '$bits-bit' : 'N/A',
    dynamicRange: 12,
    peakAmplitude: -1,
    rmsLevel: -13,
    totalSamples: 8820000,
  );

  Future<void> show(WidgetTester tester, {required int bits}) async {
    final path = '${root.path}/song.${bits > 0 ? 'flac' : 'mp3'}';
    await tester.runAsync(() async {
      await File(path).writeAsBytes([1, 2, 3, 4]);
      await AudioAnalysisDiskCache.saveToCache(path, data(path, bits: bits));
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioAnalysisCard(filePath: path),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 50 && find.text('Codec: ').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.text('Codec: '), findsOneWidget);
  }

  testWidgets('a lossy file shows no bit depth', (tester) async {
    await show(tester, bits: 0);
    expect(find.text('Bit Depth: '), findsNothing);
    expect(find.text('N/A'), findsNothing);
  });

  testWidgets('a lossless file shows its bit depth', (tester) async {
    await show(tester, bits: 24);
    expect(find.text('Bit Depth: '), findsOneWidget);
    expect(find.text('24-bit'), findsOneWidget);
  });

  testWidgets('a result the page has is shown at once', (tester) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint());
    final image = recorder.endRecording().toImageSync(8, 4);
    addTearDown(image.dispose);
    final path = '${root.path}/song.flac';
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AudioAnalysisCard(
                filePath: path,
                data: data(path, bits: 24),
                image: image,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Codec: '), findsOneWidget);
    expect(find.text('-120 dBFS'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(image.debugDisposed, isFalse);
  });

  for (final mosix in [false, true]) {
    for (final phone in [true, false]) {
      testWidgets('the ${mosix ? 'Mosix' : 'Material'} entry box on '
          '${phone ? 'a phone' : 'a tablet'}', (tester) async {
        tester.view
          ..physicalSize = phone ? const Size(390, 844) : const Size(800, 1280)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: mosix ? MosixTheme.build(Brightness.light) : null,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: AudioAnalysisCard(filePath: '${root.path}/none.flac'),
              ),
            ),
          ),
        );
        // It is there before the kept results were looked through, and eases
        // to whatever comes next.
        final title = find.text('Audio Quality Analysis');
        expect(title, findsOneWidget);
        expect(
          find.ancestor(of: title, matching: find.byType(AnimatedSize)),
          findsOneWidget,
        );
        final shape =
            tester.widget<AppContentCard>(find.byType(AppContentCard)).shape
                as RoundedRectangleBorder;
        // A Material box matches the groups around it at every size.
        expect(shape.side.style, mosix ? BorderStyle.solid : BorderStyle.none);
        // The box that starts the analysis gives under a press.
        expect(
          find.ancestor(of: title, matching: find.byType(ExpressivePressable)),
          mosix ? findsNothing : findsOneWidget,
        );
      });
    }
  }
}
