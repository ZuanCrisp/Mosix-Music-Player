import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mosix/services/desktop_updater.dart';
import 'package:mosix/services/update_checker.dart';

import 'support/preference_blob_fixture.dart';

const _version = 'v5.3.0';

const _desktopAssetNames = [
  'Mosix-$_version-arm64.apk',
  'Mosix-$_version-macos-universal.dmg',
  'Mosix-$_version-windows-x64-setup.exe',
  'Mosix-$_version-windows-x64-portable.zip',
  'Mosix-$_version-windows-arm64-setup.exe',
  'Mosix-$_version-linux-x86_64.AppImage',
  'Mosix-$_version-linux-aarch64.AppImage',
  'Mosix-$_version-linux-amd64.deb',
  'Mosix-$_version-linux-arm64.deb',
  'SHA256SUMS.txt',
];

List<ReleaseAsset> _assets(Iterable<String> names) => [
  for (final name in names)
    ReleaseAsset(name: name, url: 'https://example.test/$name'),
];

const _appImageHost = UpdateHost(
  os: 'linux',
  arch: 'x64',
  linuxPackage: LinuxPackageKind.appImage,
  appImagePath: '/home/user/Applications/Mosix.AppImage',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('selectDesktopAsset', () {
    final all = _assets(_desktopAssetNames);

    for (final (host, expected) in [
      (
        const UpdateHost(os: 'macos', arch: 'arm64'),
        'Mosix-$_version-macos-universal.dmg',
      ),
      (
        const UpdateHost(os: 'macos', arch: 'x64'),
        'Mosix-$_version-macos-universal.dmg',
      ),
      (
        const UpdateHost(os: 'windows', arch: 'x64'),
        'Mosix-$_version-windows-x64-setup.exe',
      ),
      (
        const UpdateHost(os: 'windows', arch: 'arm64'),
        'Mosix-$_version-windows-arm64-setup.exe',
      ),
      (_appImageHost, 'Mosix-$_version-linux-x86_64.AppImage'),
      (
        const UpdateHost(
          os: 'linux',
          arch: 'arm64',
          linuxPackage: LinuxPackageKind.appImage,
          appImagePath: '/opt/apps/Mosix.AppImage',
        ),
        'Mosix-$_version-linux-aarch64.AppImage',
      ),
    ]) {
      test('${host.os} ${host.arch} picks $expected', () {
        expect(UpdateChecker.selectDesktopAsset(all, host)?.name, expected);
      });
    }

    test('Windows on Arm falls back to the x64 installer', () {
      final withoutArm = _assets(
        _desktopAssetNames.where((name) => !name.contains('windows-arm64')),
      );
      expect(
        UpdateChecker.selectDesktopAsset(
          withoutArm,
          const UpdateHost(os: 'windows', arch: 'arm64'),
        )?.name,
        'Mosix-$_version-windows-x64-setup.exe',
      );
    });

    test('an x64 host never gets an arm64 package', () {
      final armOnly = _assets([
        'Mosix-$_version-windows-arm64-setup.exe',
        'Mosix-$_version-linux-aarch64.AppImage',
      ]);
      expect(
        UpdateChecker.selectDesktopAsset(
          armOnly,
          const UpdateHost(os: 'windows', arch: 'x64'),
        ),
        isNull,
      );
      expect(UpdateChecker.selectDesktopAsset(armOnly, _appImageHost), isNull);
    });

    for (final package in [
      LinuxPackageKind.deb,
      LinuxPackageKind.flatpak,
      LinuxPackageKind.bundle,
    ]) {
      test('Linux ${package.name} installs do not self-update', () {
        final host = UpdateHost(
          os: 'linux',
          arch: 'x64',
          linuxPackage: package,
        );
        expect(host.installKind, UpdateInstallKind.releasePage);
        expect(UpdateChecker.selectDesktopAsset(all, host), isNull);
      });
    }
  });

  group('detectLinuxPackage', () {
    test('APPIMAGE marks an AppImage', () {
      expect(
        UpdateHost.detectLinuxPackage(
          environment: {'APPIMAGE': '/home/user/Mosix.AppImage'},
          resolvedExecutable: '/tmp/.mount_MosixAbc/usr/lib/mosix/mosix',
        ),
        LinuxPackageKind.appImage,
      );
    });

    test('a system path without APPIMAGE is the deb', () {
      expect(
        UpdateHost.detectLinuxPackage(
          environment: const {},
          resolvedExecutable: '/usr/lib/mosix/mosix',
        ),
        LinuxPackageKind.deb,
      );
    });

    test('Flatpak wins over everything else', () {
      expect(
        UpdateHost.detectLinuxPackage(
          environment: {'FLATPAK_ID': 'com.zuancrisp.mosix'},
          resolvedExecutable: '/app/lib/mosix/mosix',
        ),
        LinuxPackageKind.flatpak,
      );
      expect(
        UpdateHost.detectLinuxPackage(
          environment: const {},
          resolvedExecutable: '/app/lib/mosix/mosix',
          flatpakInfoExists: true,
        ),
        LinuxPackageKind.flatpak,
      );
    });

    test('an extracted bundle elsewhere is a plain bundle', () {
      expect(
        UpdateHost.detectLinuxPackage(
          environment: {'APPIMAGE': ''},
          resolvedExecutable: '/home/user/mosix/mosix',
        ),
        LinuxPackageKind.bundle,
      );
    });
  });

  test('sha256FromChecksums reads sha256sum and shasum output', () {
    final a = List.filled(64, 'a').join();
    final b = List.filled(64, 'B').join();
    final sums =
        '$a  Mosix-v5.3.0-linux-x86_64.AppImage\n'
        '$b *Mosix-v5.3.0-macos-universal.dmg\r\n'
        'not a checksum line\n';
    expect(
      UpdateChecker.sha256FromChecksums(
        sums,
        'Mosix-v5.3.0-linux-x86_64.AppImage',
      ),
      a,
    );
    expect(
      UpdateChecker.sha256FromChecksums(
        sums,
        'Mosix-v5.3.0-macos-universal.dmg',
      ),
      b.toLowerCase(),
    );
    expect(UpdateChecker.sha256FromChecksums(sums, 'missing.exe'), isNull);
  });

  group('checkForUpdate on desktop', () {
    late PreferenceBlobFixture blobs;
    setUp(() async {
      blobs = await PreferenceBlobFixture.create();
      SharedPreferences.setMockInitialValues({});
    });
    tearDown(() => blobs.close());

    Map<String, Object?> release() => {
      'tag_name': _version,
      'prerelease': false,
      'body': '- Desktop builds',
      'published_at': '2026-10-20T00:00:00Z',
      'html_url': 'https://example.test/releases/$_version',
      'assets': [
        for (final name in _desktopAssetNames)
          {'name': name, 'browser_download_url': 'https://example.test/$name'},
      ],
    };

    UpdateChecker checker(UpdateHost host) => UpdateChecker(
      installedVersion: '5.2.1',
      host: host,
      client: MockClient(
        (_) async => http.Response(jsonEncode([release()]), 200),
      ),
    );

    test('desktop and Android read the same repository', () async {
      final requested = <Uri>[];
      UpdateChecker recording(UpdateHost host) => UpdateChecker(
        installedVersion: '5.2.1',
        host: host,
        client: MockClient((request) async {
          requested.add(request.url);
          return http.Response('[]', 200);
        }),
      );
      await recording(_appImageHost).checkForUpdate();
      await recording(UpdateHost.android).checkForUpdate();
      expect(requested.map((url) => url.path), [
        '/repos/ZuanCrisp/Mosix-Music-Player/releases',
        '/repos/ZuanCrisp/Mosix-Music-Player/releases',
      ]);
    });

    test(
      'desktop follows the -desktop releases, Android the phone ones',
      () async {
        Map<String, Object?> tagged(String tag, List<String> names) => {
          'tag_name': tag,
          'prerelease': false,
          'body': '- $tag',
          'html_url': 'https://example.test/releases/$tag',
          'assets': [
            for (final name in names)
              {
                'name': name,
                'browser_download_url': 'https://example.test/$name',
              },
          ],
        };
        // Newest first, as GitHub lists them: the desktop release was
        // published after the phone one of the same version.
        final releases = jsonEncode([
          tagged('v5.3.0-desktop', [
            'Mosix-v5.3.0-linux-x86_64.AppImage',
            'SHA256SUMS.txt',
          ]),
          tagged('v5.3.0', ['Mosix-v5.3.0-arm64.apk']),
        ]);
        UpdateChecker on(UpdateHost host) => UpdateChecker(
          installedVersion: '5.2.1',
          host: host,
          client: MockClient((_) async => http.Response(releases, 200)),
        );

        final desktop = await on(_appImageHost).checkForUpdate();
        expect(desktop?.version, '5.3.0');
        expect(desktop?.assetName, 'Mosix-v5.3.0-linux-x86_64.AppImage');

        final phone = await on(UpdateHost.android).checkForUpdate();
        expect(phone?.version, '5.3.0');
        expect(phone?.assetName, isNull);
        expect(phone?.downloadUrl, 'https://example.test/releases/v5.3.0');
      },
    );

    test('an AppImage gets its package, checksums and target path', () async {
      final update = await checker(_appImageHost).checkForUpdate();
      expect(update?.installKind, UpdateInstallKind.linuxAppImage);
      expect(update?.assetName, 'Mosix-$_version-linux-x86_64.AppImage');
      expect(update?.checksumsUrl, 'https://example.test/SHA256SUMS.txt');
      expect(update?.appImagePath, _appImageHost.appImagePath);
      expect(update?.apkDownloadUrl, isNull);
      expect(update?.hasDesktopPackage, isTrue);
    });

    test('a deb install gets the release page only', () async {
      final update = await checker(
        const UpdateHost(
          os: 'linux',
          arch: 'x64',
          linuxPackage: LinuxPackageKind.deb,
        ),
      ).checkForUpdate();
      expect(update?.installKind, UpdateInstallKind.releasePage);
      expect(update?.assetUrl, isNull);
      expect(update?.hasDesktopPackage, isFalse);
      expect(update?.downloadUrl, 'https://example.test/releases/$_version');
    });

    test('Windows gets the installer', () async {
      final update = await checker(
        const UpdateHost(os: 'windows', arch: 'x64'),
      ).checkForUpdate();
      expect(update?.installKind, UpdateInstallKind.windowsInstaller);
      expect(update?.assetName, 'Mosix-$_version-windows-x64-setup.exe');
    });
  });

  group('DesktopUpdater', () {
    late Directory temp;
    final payload = utf8.encode('verified package bytes');
    final payloadSha = sha256.convert(payload).toString();
    const assetName = 'Mosix-$_version-linux-x86_64.AppImage';
    const channel = MethodChannel('com.zuancrisp.mosix/backend');

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('mosix-updater-test');
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    UpdateInfo info({String? digest, bool withChecksums = true}) => UpdateInfo(
      version: '5.3.0',
      changelog: '',
      downloadUrl: 'https://example.test/releases/$_version',
      installKind: UpdateInstallKind.linuxAppImage,
      assetName: assetName,
      assetUrl: 'https://example.test/$assetName',
      assetSha256: digest,
      checksumsUrl: withChecksums
          ? 'https://example.test/SHA256SUMS.txt'
          : null,
      appImagePath: '${temp.path}/Mosix.AppImage',
    );

    MockClient client(String checksums) => MockClient((request) async {
      if (request.url.path.endsWith('SHA256SUMS.txt')) {
        return http.Response(checksums, 200);
      }
      return http.Response.bytes(payload, 200);
    });

    test('downloads and verifies against SHA256SUMS.txt', () async {
      final updater = DesktopUpdater(
        client: client('$payloadSha  $assetName\n'),
        downloadDirectory: temp,
      );
      final file = await updater.download(info());
      expect(await file.readAsBytes(), payload);
      expect(File('${file.path}.part').existsSync(), isFalse);
    });

    test(
      'uses the native digest and rejects its mismatch before publishing',
      () async {
        var hashes = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'runNativeDataJob');
              final arguments = call.arguments as Map;
              final request =
                  jsonDecode(arguments['request_json'] as String) as Map;
              expect(request['operation'], 'hash_file');
              final file = File(request['path'] as String);
              expect(file.path, endsWith('.part'));
              expect(await file.readAsBytes(), payload);
              hashes++;
              return {'sha256': '0' * 64};
            });
        final updater = DesktopUpdater(
          client: client('$payloadSha  $assetName\n'),
          downloadDirectory: temp,
        );
        await expectLater(
          updater.download(info()),
          throwsA(isA<DesktopUpdateException>()),
        );
        expect(hashes, 1);
        expect(temp.listSync(), isEmpty);
      },
    );

    test('rejects a package whose digest does not match', () async {
      final updater = DesktopUpdater(
        client: client('${List.filled(64, 'c').join()}  $assetName\n'),
        downloadDirectory: temp,
      );
      await expectLater(
        updater.download(info()),
        throwsA(isA<DesktopUpdateException>()),
      );
      expect(temp.listSync(), isEmpty);
    });

    test('rejects SHA256SUMS.txt and GitHub digests that disagree', () async {
      final updater = DesktopUpdater(
        client: client('$payloadSha  $assetName\n'),
        downloadDirectory: temp,
      );
      await expectLater(
        updater.download(info(digest: List.filled(64, 'd').join())),
        throwsA(isA<DesktopUpdateException>()),
      );
    });

    test('rejects a package SHA256SUMS.txt does not list', () async {
      final updater = DesktopUpdater(
        client: client('$payloadSha  other-file.exe\n'),
        downloadDirectory: temp,
      );
      await expectLater(
        updater.download(info()),
        throwsA(isA<DesktopUpdateException>()),
      );
    });

    test('falls back to the GitHub digest without SHA256SUMS.txt', () async {
      final updater = DesktopUpdater(
        client: client(''),
        downloadDirectory: temp,
      );
      final file = await updater.download(
        info(digest: payloadSha, withChecksums: false),
      );
      expect(await file.readAsBytes(), payload);
      await expectLater(
        updater.download(info(withChecksums: false)),
        throwsA(isA<DesktopUpdateException>()),
      );
    });

    test('replaces the AppImage in place', () async {
      final target = File('${temp.path}/Mosix.AppImage')
        ..writeAsStringSync('old');
      final downloaded = File('${temp.path}/download.AppImage')
        ..writeAsStringSync('new');
      await DesktopUpdater().replaceAppImage(downloaded, target.path);
      expect(target.readAsStringSync(), 'new');
      expect(downloaded.existsSync(), isFalse);
      expect(target.statSync().mode & 0x1ff, 0x1ed); // 0755
      expect(temp.listSync().map((entry) => entry.uri.pathSegments.last), [
        'Mosix.AppImage',
      ]);
    }, skip: Platform.isWindows ? 'POSIX permissions only' : false);
  });
}
