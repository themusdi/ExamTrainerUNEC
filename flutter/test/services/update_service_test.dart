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
  _asset('exam-trainer-$v-macos-x64.dmg'),
  _asset('exam-trainer-$v-android.apk'),
  _asset('exam-trainer-$v-android.aab'),
  _asset('exam-trainer-$v-ios.ipa'),
];

List<UpdateAsset> _updateAssets(List<String> names) => [
  for (final name in names)
    UpdateAsset(name: name, downloadUrl: 'https://example.test/$name'),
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
      expect(
        AppSemVer.tryParse('3.0.0+20130313144700') ==
            AppSemVer.tryParse('3.0.0+exp.sha.5114f85'),
        isTrue,
      );
    });

    test('follows the full SemVer prerelease precedence chain', () {
      final chain = [
        '1.0.0-alpha',
        '1.0.0-alpha.1',
        '1.0.0-alpha.beta',
        '1.0.0-beta',
        '1.0.0-beta.2',
        '1.0.0-beta.11',
        '1.0.0-rc.1',
        '1.0.0',
      ].map((s) => AppSemVer.tryParse(s)!).toList();
      for (var i = 0; i < chain.length - 1; i++) {
        expect(
          chain[i] < chain[i + 1],
          isTrue,
          reason: '${chain[i]} < ${chain[i + 1]}',
        );
        expect(
          chain[i + 1] > chain[i],
          isTrue,
          reason: '${chain[i + 1]} > ${chain[i]}',
        );
      }
      // Numeric identifiers have lower precedence than alphanumeric ones.
      expect(
        AppSemVer.tryParse('1.0.0-1')! < AppSemVer.tryParse('1.0.0-alpha')!,
        isTrue,
      );
    });

    test('rejects invalid SemVer syntax', () {
      for (final bad in [
        '',
        'v',
        '1',
        '1.2',
        '1.2.3.4',
        '01.2.3',
        '1.02.3',
        '1.2.03',
        '+1.2.3',
        '1.2.3-',
        '1.2.3+',
        '1.2.3-rc..1',
        '1.2.3-01',
        '1.2.3-rc_1',
        '1.2.3+build..1',
        '1.2.3+build_1',
        '1.2.3-rc+build+again',
        'release-1.2.3',
      ]) {
        expect(AppSemVer.tryParse(bad), isNull, reason: bad);
      }
    });
  });

  group('platform asset selection', () {
    final assets = _updateAssets([
      for (final a in _allAssets('3.1.0')) a['name']! as String,
    ]);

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
        endsWith('macos-x64.dmg'),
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
      expect(
        selectAsset(assets, const UpdatePlatform('macos', 'arm64')),
        isNull,
      );
      expect(
        selectAsset(assets, const UpdatePlatform('macos', 'arm64'))?.name,
        isNot(contains('x64')),
      );
    });

    test('Windows picks the matching x64/arm64 installer', () {
      final both = _updateAssets([
        'exam-trainer-3.1.0-windows-x64-setup.exe',
        'exam-trainer-3.1.0-windows-arm64-setup.exe',
      ]);
      expect(
        selectAsset(both, const UpdatePlatform('windows', 'x64'))!.name,
        endsWith('windows-x64-setup.exe'),
      );
      expect(
        selectAsset(both, const UpdatePlatform('windows', 'arm64'))!.name,
        endsWith('windows-arm64-setup.exe'),
      );
      // An x86_64 token is not an ia32/x86 installer.
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-windows-x64-setup.exe']),
          const UpdatePlatform('windows', 'ia32'),
        ),
        isNull,
      );
      // Arch-neutral desktop names are not assumed to fit a known arch.
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-windows-setup.exe']),
          const UpdatePlatform('windows', 'x64'),
        ),
        isNull,
      );
    });

    test('macOS distinguishes Apple Silicon and Intel DMGs', () {
      final both = _updateAssets([
        'exam-trainer-3.1.0-macos-x64.dmg',
        'exam-trainer-3.1.0-macos-arm64.dmg',
      ]);
      expect(
        selectAsset(both, const UpdatePlatform('macos', 'arm64'))!.name,
        endsWith('macos-arm64.dmg'),
      );
      expect(
        selectAsset(both, const UpdatePlatform('macos', 'x64'))!.name,
        endsWith('macos-x64.dmg'),
      );
      // An arch-neutral/legacy DMG is not offered to either architecture.
      final neutral = _updateAssets(['exam-trainer-3.1.0-macos.dmg']);
      expect(
        selectAsset(neutral, const UpdatePlatform('macos', 'arm64')),
        isNull,
      );
      expect(
        selectAsset(neutral, const UpdatePlatform('macos', 'x64')),
        isNull,
      );
    });

    test('macOS universal DMG is offered to Intel and Apple Silicon', () {
      final universal = _updateAssets([
        'exam-trainer-3.1.0-macos-universal.dmg',
      ]);
      expect(
        selectAsset(universal, const UpdatePlatform('macos', 'arm64'))!.name,
        endsWith('macos-universal.dmg'),
      );
      expect(
        selectAsset(universal, const UpdatePlatform('macos', 'x64'))!.name,
        endsWith('macos-universal.dmg'),
      );
      // Universal means x86_64 + arm64, not a 32-bit or unknown architecture.
      expect(
        selectAsset(universal, const UpdatePlatform('macos', 'ia32')),
        isNull,
      );
      expect(
        selectAsset(universal, const UpdatePlatform('macos', 'unknown')),
        isNull,
      );
    });

    test('linux picks arm64 AppImage and never offers it to x64', () {
      final both = _updateAssets([
        'exam-trainer-3.1.0-linux-x86_64.AppImage',
        'exam-trainer-3.1.0-linux-arm64.AppImage',
      ]);
      expect(
        selectAsset(both, const UpdatePlatform('linux', 'arm64'))!.name,
        endsWith('linux-arm64.AppImage'),
      );
      expect(
        selectAsset(both, const UpdatePlatform('linux', 'x64'))!.name,
        endsWith('linux-x86_64.AppImage'),
      );
    });

    test('linux falls back from AppImage to amd64 deb, not for arm64', () {
      final debOnly = _updateAssets(['exam-trainer_3.1.0_amd64.deb']);
      expect(
        selectAsset(debOnly, const UpdatePlatform('linux', 'x64'))!.name,
        endsWith('.deb'),
      );
      expect(
        selectAsset(debOnly, const UpdatePlatform('linux', 'arm64')),
        isNull,
      );
      // x64 device with only an arm64 AppImage also falls through to amd64 deb.
      final mixed = _updateAssets([
        'exam-trainer-3.1.0-linux-arm64.AppImage',
        'exam-trainer_3.1.0_amd64.deb',
      ]);
      expect(
        selectAsset(mixed, const UpdatePlatform('linux', 'x64'))!.name,
        endsWith('amd64.deb'),
      );
      // arm64 with only an x64 AppImage and deb gets no direct asset.
      final x64Only = _updateAssets([
        'exam-trainer-3.1.0-linux-x86_64.AppImage',
        'exam-trainer_3.1.0_amd64.deb',
      ]);
      expect(
        selectAsset(x64Only, const UpdatePlatform('linux', 'arm64')),
        isNull,
      );
      // Arch-neutral Linux archives are rejected for known architectures.
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-linux.AppImage']),
          const UpdatePlatform('linux', 'x64'),
        ),
        isNull,
      );
    });

    test('Android accepts the fat APK but never the AAB', () {
      expect(
        selectAsset(assets, const UpdatePlatform('android', 'arm64'))!.name,
        endsWith('.apk'),
      );
      expect(
        selectAsset(assets, const UpdatePlatform('android', 'x64'))!.name,
        endsWith('.apk'),
      );
      final aabOnly = _updateAssets([
        'exam-trainer-3.1.0-android.aab',
        'exam-trainer-3.1.0-android-x64.apk',
      ]);
      expect(
        selectAsset(aabOnly, const UpdatePlatform('android', 'arm64')),
        isNull,
      );
      expect(
        selectAsset(aabOnly, const UpdatePlatform('android', 'x64'))!.name,
        endsWith('.apk'),
      );
      final armOnly = _updateAssets(['exam-trainer-3.1.0-android-arm64.apk']);
      expect(
        selectAsset(armOnly, const UpdatePlatform('android', 'arm64'))!.name,
        endsWith('arm64.apk'),
      );
      expect(
        selectAsset(armOnly, const UpdatePlatform('android', 'x64')),
        isNull,
      );
    });

    test('unknown architecture only accepts a neutral Android APK', () {
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-linux-x86_64.AppImage']),
          const UpdatePlatform('linux', 'unknown'),
        ),
        isNull,
      );
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-android.apk']),
          const UpdatePlatform('android', 'unknown'),
        )!.name,
        endsWith('.apk'),
      );
      expect(
        selectAsset(
          _updateAssets(['exam-trainer-3.1.0-android-x64.apk']),
          const UpdatePlatform('android', 'unknown'),
        ),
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

    test('rejects non-HTTPS release and asset links', () async {
      final body = jsonEncode([
        _release(
          tag: 'v3.2.0',
          htmlUrl: 'http://example.test/release',
          assets: _allAssets('3.2.0'),
        ),
        _release(
          tag: 'v3.1.0',
          assets: [
            {
              'name': 'exam-trainer-3.1.0-windows-x64-setup.exe',
              'browser_download_url': 'http://example.test/exam-trainer-3.1.0-windows-x64-setup.exe',
              'size': 1,
            },
          ],
        ),
      ]);
      final service = UpdateService(
        fetch: (_) async => body,
        now: () => DateTime.utc(2026, 12, 31),
        platform: const UpdatePlatform('windows', 'x64'),
      );
      final result = (await service.checkForUpdates(manual: true))!;
      expect(result.latestVersion.toString(), '3.1.0');
      expect(result.asset, isNull);
      expect(result.downloadUrl, result.releasePageUrl);
    });

    test('publishes a GitHub releases URI that asks for stable releases', () {
      final uri = UpdateService.releasesUri;
      expect(uri.scheme, 'https');
      expect(uri.host, 'api.github.com');
      expect(uri.path, '/repos/themusdi/ExamTrainerUNEC/releases');
      expect(uri.queryParameters['per_page'], '100');
    });
  });

  group('GitHub HTTP fetch', () {
    late HttpServer server;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        try {
          final response = request.response;
          switch (request.uri.path) {
            case '/ok':
              response.statusCode = 200;
              response.headers.contentType = ContentType.json;
              response.write('[]');
            case '/rate-403':
              response.statusCode = 403;
              response.headers.set('x-ratelimit-remaining', '0');
              response.write('{"message":"API rate limit exceeded"}');
            case '/rate-429':
              response.statusCode = 429;
            case '/rate-retry':
              response.statusCode = 403;
              response.headers.set('retry-after', '60');
            case '/forbidden':
              response.statusCode = 403;
              response.write('{"message":"forbidden"}');
            case '/missing':
              response.statusCode = 404;
            case '/error':
              response.statusCode = 500;
            case '/huge':
              response.statusCode = 200;
              response.add(List<int>.filled(maxUpdateResponseBytes + 1, 0x20));
            case '/bad-utf8':
              response.statusCode = 200;
              response.add([0xff, 0xfe]);
            default:
              response.statusCode = 404;
          }
          await response.close();
        } catch (_) {
          // The client may close early after the size limit is exceeded.
        }
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Uri local(String path) => Uri.parse('http://127.0.0.1:${server.port}$path');

    Future<UpdateFetchException> fetchError(String path) async {
      try {
        await UpdateService.fetchReleases(local(path));
      } on UpdateFetchException catch (e) {
        return e;
      }
      throw StateError('Expected UpdateFetchException for $path');
    }

    test('returns the 200 response body', () async {
      expect(await UpdateService.fetchReleases(local('/ok')), '[]');
    });

    test('classifies primary and secondary rate limits', () async {
      var e = await fetchError('/rate-403');
      expect(e.rateLimited, isTrue);
      expect(e.message, contains('rate limit'));
      e = await fetchError('/rate-429');
      expect(e.rateLimited, isTrue);
      e = await fetchError('/rate-retry');
      expect(e.rateLimited, isTrue);
      e = await fetchError('/forbidden');
      expect(e.rateLimited, isFalse);
      expect(e.message, contains('refused'));
    });

    test(
      'maps missing releases, server errors, size cap and bad UTF-8',
      () async {
        expect((await fetchError('/missing')).message, contains('No releases'));
        expect((await fetchError('/error')).message, contains('HTTP 500'));
        expect(
          (await fetchError('/huge')).message,
          contains('unexpected response'),
        );
        expect(
          (await fetchError('/bad-utf8')).message,
          contains('unexpected response'),
        );
      },
    );
  });
}
