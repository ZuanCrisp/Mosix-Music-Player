import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosix/l10n/app_localizations.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/services/user_profile_store.dart';
import 'package:mosix/providers/library_collections_provider.dart';
import 'package:mosix/providers/music_player_provider.dart';
import 'package:mosix/providers/settings_provider.dart';
import 'package:mosix/services/link/desktop/link_desktop_host.dart';
import 'package:mosix/services/playback_deck.dart' show playbackOutputVolume;
import 'package:mosix/services/shell_navigation_service.dart';
import 'package:mosix/theme/mosix_theme.dart';
import 'package:mosix/utils/desktop_platform.dart';
import 'package:mosix/widgets/app_snack_bar.dart';
import 'package:mosix/widgets/desktop/desktop_commands.dart';
import 'package:mosix/widgets/desktop/desktop_inspector.dart';
import 'package:mosix/widgets/desktop/desktop_navigation.dart';
import 'package:mosix/widgets/desktop/desktop_player_bar.dart';
import 'package:mosix/widgets/desktop/desktop_window.dart';
import 'package:mosix/widgets/player_volume_control.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';

class _Controller implements MusicPlayerController {
  final calls = <String>[];

  @override
  Future<void> dismiss() async => calls.add('dismiss');

  @override
  Future<void> togglePlayPause(bool isPlaying) async =>
      calls.add(isPlaying ? 'pause' : 'play');

  @override
  Future<void> next() async => calls.add('next');

  @override
  Future<void> previous() async => calls.add('previous');

  @override
  Future<void> setShuffle(bool enabled) async => calls.add('shuffle $enabled');

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode mode) async =>
      calls.add('repeat ${mode.name}');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);
}

const _track = MediaItem(
  id: 'track',
  title: 'A song',
  artist: 'An artist',
  duration: Duration(minutes: 3),
);

void main() {
  late _Controller controller;
  late List<double> volumeWrites;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDesktopPlatformOverride = true;
    debugDesktopTitleBarInContentOverride = false;
    desktopPlayerDismissed.value = false;
    controller = _Controller();
    volumeWrites = [];
  });

  tearDown(() {
    debugDesktopPlatformOverride = null;
    debugDesktopTitleBarInContentOverride = null;
    desktopPlayerDismissed.value = false;
    desktopInspectorPanel.value = null;
    desktopNowPlayingOpen.value = false;
    playbackOutputVolume.value = 1;
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    double width = 1400,
    MediaItem? item = _track,
    bool playing = false,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            () => FixedSettingsNotifier(const AppSettings()),
          ),
          currentMediaItemProvider.overrideWithBuild(
            (ref, notifier) => Stream.value(item),
          ),
          playbackStateProvider.overrideWith(
            (ref) => Stream.value(
              PlaybackState(
                playing: playing,
                processingState: AudioProcessingState.ready,
              ),
            ),
          ),
          activeRemotePlaybackProvider.overrideWithValue(null),
          linkDevicesAvailableProvider.overrideWithValue(false),
          musicPlayerControllerProvider.overrideWithValue(controller),
          systemVolumeProvider.overrideWith((ref) => Stream.value(0.5)),
          systemVolumeWriterProvider.overrideWithValue((value) async {
            volumeWrites.add(value);
            playbackOutputVolume.value = value;
          }),
          desktopSidebarPlaylistsProvider.overrideWithValue(const []),
          desktopSidebarProfileProvider.overrideWithValue(
            const UserProfile(name: 'Ada Lovelace'),
          ),
          playerCollectionTrackProvider.overrideWith(
            (ref, item) async => Track(
              id: item.id,
              name: item.title,
              artistName: item.artist ?? '',
              albumName: item.album ?? '',
              duration: item.duration?.inSeconds ?? 0,
            ),
          ),
          libraryCollectionsProvider.overrideWith(_Collections.new),
        ],
        child: MaterialApp(
          theme: MosixTheme.build(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AppScaffoldMessenger(child: child!),
          home: Scaffold(
            body: DesktopShellLayout(
              destinations: [
                for (final tab in desktopDestinationTabs(
                  showStore: true,
                  showRadio: false,
                ))
                  DesktopDestination(
                    tab: tab,
                    icon: Icons.circle_outlined,
                    selectedIcon: Icons.circle,
                    label: tab.name,
                  ),
              ],
              selected: ShellTab.home,
              onSelected: (_) {},
              body: const Center(child: Text('content')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final docked = find.byKey(const ValueKey('desktop-player-docked'));
  Finder control(String name) => find.byKey(ValueKey('desktop-player-$name'));

  testWidgets('docks along the bottom of a wide window', (tester) async {
    for (final width in [
      DesktopPlayerBar.dockedMinWidth,
      1100.0,
      1400.0,
      2200.0,
    ]) {
      await pumpShell(tester, width: width);
      final bar = tester.getRect(docked);
      expect(bar.height, DesktopPlayerBar.dockedHeight);
      expect(bar.bottom, 800);
      expect(bar.left, 0);
      expect(bar.width, width);
      // The page and the sidebar end where the bar starts.
      final page = tester.getRect(
        find.byKey(const ValueKey('desktop-content')),
      );
      expect(page.bottom, bar.top);
      expect(tester.getRect(find.byType(DesktopSidebar)).bottom, bar.top);
      // The play button stands in the middle of the window.
      expect(tester.getCenter(control('play')).dx, closeTo(width / 2, 1));
      expect(find.byType(DesktopPlayerBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a narrow window floats the capsule instead', (tester) async {
    for (final width in [540.0, 600.0, 859.0]) {
      await pumpShell(tester, width: width);
      expect(docked, findsNothing);
      expect(find.byType(DesktopPlayerBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a resize does not build the sidebar again', (tester) async {
    await pumpShell(tester);
    final sidebar = tester.widget(find.byType(DesktopSidebar));
    final bar = tester.widget(docked);
    tester.view.physicalSize = const Size(1300, 800);
    await tester.pumpAndSettle();
    expect(tester.widget(find.byType(DesktopSidebar)), same(sidebar));
    expect(tester.widget(docked), same(bar));
  });

  testWidgets('its buttons drive the player', (tester) async {
    await pumpShell(tester, playing: true);
    await tester.tap(control('play'));
    await tester.tap(control('shuffle'));
    await tester.tap(control('repeat'));
    await tester.pumpAndSettle();
    expect(controller.calls, ['pause', 'shuffle true', 'repeat all']);
    // Playing music is never dismissed by accident.
    expect(control('dismiss'), findsNothing);
  });

  testWidgets('lyrics and Up Next open beside the page, above the bar', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(control('up-next'));
    await tester.pumpAndSettle();
    expect(desktopInspectorPanel.value, DesktopInspectorPanel.upNext);
    final panel = tester.getRect(find.byType(DesktopInspector));
    expect(panel.bottom, lessThanOrEqualTo(tester.getRect(docked).top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the speaker mutes and brings the level back', (tester) async {
    playbackOutputVolume.value = 0.5;
    await pumpShell(tester);
    expect(find.byType(PlayerVolumeControl), findsOneWidget);
    await tester.tap(control('volume'));
    await tester.pumpAndSettle();
    await tester.tap(control('volume'));
    await tester.pumpAndSettle();
    expect(volumeWrites, [0, 0.5]);
  });

  testWidgets('a paused song can be dismissed, an idle bar has no song', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(control('dismiss'));
    await tester.pump();
    expect(controller.calls, ['dismiss']);
    expect(desktopPlayerDismissed.value, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    desktopPlayerDismissed.value = false;
    await pumpShell(tester, item: null);
    expect(control('summary'), findsNothing);
    expect(control('favorite'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
