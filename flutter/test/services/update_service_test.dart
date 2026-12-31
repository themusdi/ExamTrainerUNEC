import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:exam_trainer/core/config.dart';
import 'package:exam_trainer/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _release({
  required String tag,
  String name = '',
  String body = '',
  bool draft = false,
  bool prerelease = false,
  List<Map<String, Object?>> assets = const [],
  String htmlUrl =
      'https://github.com/themusdi/ExamTrainerUNEC/releases/tag/v3.1.0',
}) => {
  'tag_name': tag,
  'name': name.isEmpty ? tag : name,
  'body': body,
  'draft': draft,
  'prerelease': prerelease,
  'html_url': htmlUrl,
  'published_at': '2026-12-01T10:00:00Z',
  'assets': assets,
};

Map<String, Object?> _asset(String name) => {
  'name': name,
  'browser_download_url': 'https://example.test/$name',
  'size': 100,
};

List<Map<String, Object?>> _allAssets(String v) => [
  _asset('exam-trainer-$v-windows-x64-setup.exe'),
  _asset('exam-trainer-$v-linux-x86_64.AppImage'),
  _asset('exam-trainer_${v}_amd64.deb'),
  _asset('exam-trainer-$v-macos.dmg'),
  _asset('exam-trainer-$v-android.apk'),
  _asset('exam-trainer-$v-android.aab'),
  _asset('exam-trainer-$v-ios.ipa'),
];

void main() {
  group('AppSemVer', () {
    test('parses tags and compares by semantic version', () {
      expect(AppSemVer.tryParse('v3.1.0')!.toString(), '3.1.0');
      expect(AppSemVer.tryParse('3.0.0+3')!.toString(), '3.0.0');
      expect(AppSemVer.tryParse('v3.0.0-rc1')!.isPrerelease, isTrue);
      expect(AppSemVer.tryParse('not-a-version'), isNull);
      expect(AppSemVer.tryParse('3.1'), isNull);
      expect(
        AppSemVer.tryParse('3.1.0')! > AppSemVer.tryParse('3.0.9')!,
        isTrue,
      );
      expect(
        AppSemVer.tryParse('3.10.0')! > AppSemVer.tryParse('3.9.0')!,
        isTrue,
      );
      expect(
        AppSemVer.tryParse('3.0.0')! > AppSemVer.tryParse('3.0.0-rc1')!,
        isTrue,
      );
      expect(
        AppSemVer.tryParse('3.0.0-rc2')! > AppSemVer.tryParse('3.0.0-rc1')!,
        isTrue,
      );
      expect(
        AppSemVer.tryParse('3.0.0') == AppSemVer.tryParse('3.0.0+3'),
        isTrue,
      );
    });
  });

  group('platform asset selection', () {
    final assets = [
      for (final a in _allAssets('3.1.0'))
        UpdateAsset(
          name: a['name']! as String,
          downloadUrl: a['browser_download_url']! as String,
        ),
    ];

    test('selects the matching installer per platform and architecture', () {
      expect(
        selectAsset(assets, const UpdatePlatform('windows', 'x64'))!.name,
        endsWith('windows-x64-setup.exe'),
      );
      expect(
        selectAsset(assets, const UpdatePlatform('linux', 'x64'))!.name,
        endsWith('linux-x86_64.AppImage'),
      );
      expect(
        selectAsset(assets, const UpdatePlatform('macos', 'x64'))!.name,
        endsWith('macos.dmg'),
      );
      expect(
        selectAsset(assets, const UpdatePlatform('android', 'arm64'))!.name,
        endsWith('android.apk'),
      );
      // iOS never gets a direct IPA link.
      expect(selectAsset(assets, const UpdatePlatform('ios', 'arm64')), isNull);
    });

    test('does not offer a wrong-architecture desktop installer', () {
      expect(
        selectAsset(assets, const UpdatePlatform('windows', 'arm64')),
        isNull,
      );
      expect(
        selectAsset(assets, const UpdatePlatform('linux', 'arm64')),
        isNull,
      );
    });

    test('falls back to arch-neutral assets when tokens are absent', () {
      final mac = [
        const UpdateAsset(
          name: 'exam-trainer-3.1.0-macos.dmg',
          downloadUrl: 'https://example.test/mac.dmg',
        ),
      ];
      expect(
        selectAsset(mac, const UpdatePlatform('macos', 'arm64'))!.name,
        contains('macos.dmg'),
      );
    });

    test('linux falls back from AppImage to amd64 deb, not for arm64', () {
      final debOnly = [
        const UpdateAsset(
          name: 'exam-trainer_3.1.0_amd64.deb',
          downloadUrl: 'https://example.test/x.deb',
        ),
      ];
      expect(
        selectAsset(debOnly, const UpdatePlatform('linux', 'x64'))!.name,
        endsWith('.deb'),
      );
      expect(
        selectAsset(debOnly, const UpdatePlatform('linux', 'arm64')),
        isNull,
      );
    });
  });

  group('UpdateService', () {
    test('current version comes from AppConfig', () {
      final service = UpdateService(
        fetch: (_) async => '[]',
        now: () => DateTime.utc(2026, 12, 31),
      );
      expect(AppConfig.appVersion, '3.0.0');
      expect(service.currentVersion.toString(), AppConfig.appVersion);
    });

    test('ignores drafts and prereleases including v3.0.0-rc1', () async {
      final body = jsonEncode([
        _release(tag: 'v3.0.1-rc1', prerelease: true),
        _release(tag: 'v4.0.0', draft: true),
        _release(tag: 'v3.0.0-rc1', prerelease: false), // tag suffix still rc
        _release(tag: 'v2.9.0'),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('windows', 'x64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.isError, isFalse);
      expect(result.latestVersion.toString(), '2.9.0');
      expect(result.updateAvailable, isFalse);
      expect(result.statusText, contains('latest stable version'));
    });

    test('offers a stable update with notes and correct asset', () async {
      final body = jsonEncode([
        _release(
          tag: 'v3.1.0',
          name: 'Exam Trainer 3.1.0',
          body: '## Changes\n- Faster PDF import',
          assets: _allAssets('3.1.0'),
        ),
        _release(tag: 'v3.1.0-rc1', prerelease: true),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('windows', 'x64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.updateAvailable, isTrue);
      expect(result.latestVersion.toString(), '3.1.0');
      expect(result.release!.notes, contains('Faster PDF import'));
      expect(result.asset!.name, endsWith('windows-x64-setup.exe'));
      expect(result.downloadUrl, contains('windows-x64-setup.exe'));
      expect(result.downloadHint, contains('does not install'));
    });

    test('iOS links to the release page and never to an IPA', () async {
      final body = jsonEncode([
        _release(tag: 'v3.1.0', assets: _allAssets('3.1.0')),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('ios', 'arm64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.updateAvailable, isTrue);
      expect(result.asset, isNull);
      expect(result.downloadUrl, result.releasePageUrl);
      expect(result.downloadHint, contains('App Store'));
    });

    test('missing platform asset falls back to the release page', () async {
      final body = jsonEncode([
        _release(
          tag: 'v3.1.0',
          assets: [_asset('exam-trainer-3.1.0-linux-x86_64.AppImage')],
        ),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('windows', 'x64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.asset, isNull);
      expect(result.downloadUrl, result.releasePageUrl);
      expect(result.downloadHint, contains('No installer matching'));
    });

    test('no stable release is not an error', () async {
      final body = jsonEncode([_release(tag: 'v3.0.0-rc1', prerelease: true)]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.isError, isFalse);
      expect(result.hasStableRelease, isFalse);
      expect(result.statusText, contains('No stable release'));
    });

    test('manual check can ignore a cached recent automatic check', () async {
      var calls = 0;
      final now = DateTime.utc(2026, 12, 31, 12);
      final service = UpdateService(
        fetch: (_) async {
          calls++;
          return jsonEncode([
            _release(tag: 'v3.1.0', assets: _allAssets('3.1.0')),
          ]);
        },
        now: () => now,
        platform: const UpdatePlatform('linux', 'x64'),
      );
      await service.checkForUpdates(manual: true);
      expect(calls, 1);
      await service.checkForUpdates(); // within 24h -> cached
      expect(calls, 1);
      await service.checkForUpdates(manual: true); // manual -> always fetches
      expect(calls, 2);
    });

    test(
      'handles rate limits, offline mode, timeout and malformed responses',
      () async {
        Future<UpdateCheckResult> run(
          Future<String> Function(Uri) fetch,
        ) async {
          final service = UpdateService(
            fetch: fetch,
            now: () => DateTime.utc(2026, 12, 31),
            timeout: const Duration(milliseconds: 20),
          );
          return (await service.checkForUpdates(manual: true))!;
        }

        var r = await run(
          (_) async => throw const UpdateFetchException(
            'GitHub rate limit reached. Try again later.',
            rateLimited: true,
          ),
        );
        expect(r.isError, isTrue);
        expect(r.rateLimited, isTrue);
        expect(r.statusText, contains('rate limit'));

        r = await run((_) async => throw const SocketException('offline'));
        expect(r.isError, isTrue);
        expect(r.statusText, contains('No internet connection'));

        r = await run((_) => Completer<String>().future);
        expect(r.isError, isTrue);
        expect(r.statusText, contains('timed out'));

        r = await run((_) async => 'not json');
        expect(r.isError, isTrue);
        expect(r.statusText, contains('unexpected response'));

        r = await run((_) async => '{"message":"bad"}');
        expect(r.isError, isTrue);

        r = await run((_) async => '[]');
        expect(r.isError, isFalse);
        expect(r.hasStableRelease, isFalse);
      },
    );

    test('ignores malformed asset entries and bad release entries', () async {
      final body = jsonEncode([
        42,
        {'tag_name': 'bad'},
        _release(
          tag: 'v3.1.0',
          assets: [
            {'name': 'only-name'},
            _asset('exam-trainer-3.1.0-windows-x64-setup.exe'),
          ],
        ),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('windows', 'x64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.updateAvailable, isTrue);
      expect(result.asset!.name, endsWith('.exe'));
    });

    test('openUrl only accepts http(s) links', () async {
      final opened = <Uri>[];
      final service = UpdateService(
        fetch: (_) async => '[]',
        urlOpener: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      expect(await service.openUrl('https://example.test/release'), isTrue);
      expect(opened.single.toString(), 'https://example.test/release');
      expect(await service.openUrl('file:///etc/passwd'), isFalse);
      expect(await service.openUrl('http://example.test/release'), isFalse);
      expect(await service.openUrl('not a url'), isFalse);
      expect(opened, hasLength(1));
    });
  });
}
