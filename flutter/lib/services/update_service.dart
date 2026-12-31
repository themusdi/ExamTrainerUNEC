/// Cross-platform update checker using the project's public GitHub Releases.
///
/// Design goals:
/// * stable releases only (drafts and prereleases, including tags such as
///   `v3.0.0-rc1`, are ignored);
/// * semantic-version comparison;
/// * correct per-platform release asset selection with a release-page
///   fallback when no compatible asset exists (iOS never offers a direct
///   install link);
/// * no automatic installation or file replacement;
/// * no GitHub token, no credentials and no blocking of app startup;
/// * bounded network timeout and friendly handling of offline, rate-limit,
///   malformed-response and missing-asset cases;
/// * at most one automatic check per [checkInterval] (24 hours by default).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:url_launcher/url_launcher.dart' as url_launcher;

import '../core/config.dart';
import 'settings_service.dart';

/// Repository whose GitHub Releases are checked.
const String updateRepository = 'themusdi/ExamTrainerUNEC';

/// Settings key used to remember the last automatic check time.
const String updateLastCheckSetting = 'update_last_check';

/// Maximum accepted GitHub API response size (2 MiB).
const int maxUpdateResponseBytes = 2 * 1024 * 1024;

/// Semantic version (major.minor.patch with optional prerelease and build).
///
/// Follows Semantic Versioning 2.0.0 for syntax and precedence. Build metadata
/// is validated but ignored in comparisons, as the specification requires.
class AppSemVer implements Comparable<AppSemVer> {
  const AppSemVer(this.major, this.minor, this.patch, {this.prerelease});

  final int major;
  final int minor;
  final int patch;
  final String? prerelease;

  static final RegExp _pattern = RegExp(
    r'^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'
    r'(?:-((?:0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)'
    r'(?:\.(?:0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*))*))?'
    r'(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$',
  );

  static AppSemVer? tryParse(String input) {
    var text = input.trim();
    if (text.startsWith('v') || text.startsWith('V')) text = text.substring(1);
    final match = _pattern.firstMatch(text);
    if (match == null) return null;
    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;
    return AppSemVer(major, minor, patch, prerelease: match.group(4));
  }

  bool get isPrerelease => prerelease != null;

  @override
  int compareTo(AppSemVer other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    final a = prerelease;
    final b = other.prerelease;
    if (a == null && b == null) return 0;
    if (a == null) return 1; // release > prerelease
    if (b == null) return -1;
    final ai = a.split('.');
    final bi = b.split('.');
    final count = ai.length < bi.length ? ai.length : bi.length;
    for (var i = 0; i < count; i++) {
      final an = int.tryParse(ai[i]);
      final bn = int.tryParse(bi[i]);
      int cmp;
      if (an != null && bn != null) {
        cmp = an.compareTo(bn);
      } else if (an != null) {
        cmp = -1; // numeric identifiers have lower precedence
      } else if (bn != null) {
        cmp = 1;
      } else {
        cmp = ai[i].compareTo(bi[i]);
      }
      if (cmp != 0) return cmp;
    }
    return ai.length.compareTo(bi.length);
  }

  bool operator >(AppSemVer other) => compareTo(other) > 0;
  bool operator >=(AppSemVer other) => compareTo(other) >= 0;
  bool operator <(AppSemVer other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) => other is AppSemVer && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, prerelease);

  @override
  String toString() =>
      '$major.$minor.$patch${prerelease == null ? '' : '-$prerelease'}';
}

/// Operating system and CPU architecture used to choose a release asset.
class UpdatePlatform {
  const UpdatePlatform(this.os, this.arch);

  /// One of `windows`, `linux`, `macos`, `android`, `ios` (or `unknown`).
  final String os;

  /// One of `x64`, `arm64`, `arm`, `ia32` or `unknown`.
  final String arch;

  static UpdatePlatform detect() {
    final osName = _detectOs(Platform.operatingSystem);
    return UpdatePlatform(osName, _detectArch());
  }

  static String _detectOs(String operatingSystem) {
    switch (operatingSystem) {
      case 'windows':
        return 'windows';
      case 'linux':
        return 'linux';
      case 'macos':
        return 'macos';
      case 'android':
        return 'android';
      case 'ios':
        return 'ios';
      default:
        return 'unknown';
    }
  }

  static String _detectArch() {
    try {
      final name = Abi.current().toString().toLowerCase();
      if (name.contains('arm64') || name.contains('aarch64')) return 'arm64';
      if (name.contains('x64') || name.contains('amd64')) return 'x64';
      if (name.contains('ia32') || name.contains('x86')) return 'ia32';
      if (name.endsWith('_arm') || name.contains('armv')) return 'arm';
    } catch (_) {
      // Architecture is best effort; asset selection falls back to the
      // release page when it cannot be determined.
    }
    return 'unknown';
  }

  String get label => '$os $arch';
}

class UpdateAsset {
  const UpdateAsset({
    required this.name,
    required this.downloadUrl,
    this.size = 0,
  });

  final String name;
  final String downloadUrl;
  final int size;
}

class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.tagName,
    required this.title,
    required this.htmlUrl,
    required this.notes,
    required this.assets,
    this.publishedAt,
  });

  final AppSemVer version;
  final String tagName;
  final String title;
  final String htmlUrl;
  final String notes;
  final List<UpdateAsset> assets;
  final DateTime? publishedAt;
}

/// Result of one update check. Never throws to callers.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.platform,
    required this.checkedAt,
    this.latestVersion,
    this.release,
    this.asset,
    this.errorMessage,
    this.rateLimited = false,
    this.skipped = false,
  });

  final AppSemVer currentVersion;
  final UpdatePlatform platform;
  final DateTime checkedAt;
  final AppSemVer? latestVersion;
  final UpdateRelease? release;
  final UpdateAsset? asset;
  final String? errorMessage;
  final bool rateLimited;
  final bool skipped;

  bool get isError => errorMessage != null;
  bool get hasStableRelease => release != null;
  bool get updateAvailable =>
      latestVersion != null && !isError && latestVersion! > currentVersion;

  /// Direct download for the selected asset, otherwise the release page.
  String? get downloadUrl => asset?.downloadUrl ?? release?.htmlUrl;
  String? get releasePageUrl => release?.htmlUrl;

  /// Short explanation of what the user can do on this platform.
  String get downloadHint {
    if (updateAvailable && release != null) {
      if (platform.os == 'ios') {
        return 'iOS updates are distributed through the App Store or '
            'TestFlight. Open the release page for details. Exam Trainer '
            'does not install updates automatically.';
      }
      if (asset == null) {
        return 'No installer matching ${platform.label} was found in this '
            'release. Open the release page to choose a download.';
      }
      if (platform.os == 'android') {
        return 'Download the APK from the link and install it manually. '
            'Exam Trainer does not install updates automatically.';
      }
      return 'Download the installer from the link and run it. '
          'Exam Trainer does not install or replace files automatically.';
    }
    return '';
  }

  /// Human-readable status line for Settings.
  String get statusText {
    if (isError) return errorMessage!;
    if (!hasStableRelease) {
      return 'No stable release is available yet.';
    }
    if (updateAvailable) {
      return 'Version $latestVersion is available '
          '(you have $currentVersion).';
    }
    return 'You have the latest stable version ($currentVersion).';
  }
}

class UpdateFetchException implements Exception {
  const UpdateFetchException(this.message, {this.rateLimited = false});

  final String message;
  final bool rateLimited;

  @override
  String toString() => 'UpdateFetchException($message)';
}

/// Checks GitHub Releases without requiring credentials.
class UpdateService {
  UpdateService({
    this.settings,
    Future<String> Function(Uri uri)? fetch,
    DateTime Function()? now,
    String? currentVersion,
    UpdatePlatform? platform,
    Future<bool> Function(Uri uri)? urlOpener,
    this.checkInterval = const Duration(hours: 24),
    this.timeout = const Duration(seconds: 8),
  }) : _fetch = fetch ?? _defaultFetch,
       _now = now ?? DateTime.now,
       currentVersion =
           AppSemVer.tryParse(currentVersion ?? AppConfig.appVersion) ??
           const AppSemVer(0, 0, 0),
       platform = platform ?? UpdatePlatform.detect(),
       _urlOpener = urlOpener ?? _defaultOpenUrl;

  final SettingsService? settings;
  final Future<String> Function(Uri uri) _fetch;
  final DateTime Function() _now;
  final Future<bool> Function(Uri uri) _urlOpener;
  final AppSemVer currentVersion;
  final UpdatePlatform platform;
  final Duration checkInterval;
  final Duration timeout;

  UpdateCheckResult? _lastResult;
  DateTime? _lastCheckAt;

  /// Last result from this service instance (may be null before first check).
  UpdateCheckResult? get lastResult => _lastResult;

  static Uri get releasesUri => Uri.https(
    'api.github.com',
    '/repos/$updateRepository/releases',
    {'per_page': '100'},
  );

  /// Checks for updates. Automatic calls are skipped if less than
  /// [checkInterval] passed since the last stored check.
  ///
  /// Pass `manual: true` for the Settings action. The returned future never
  /// throws; failures are returned as an error [UpdateCheckResult].
  Future<UpdateCheckResult?> checkForUpdates({bool manual = false}) async {
    if (!manual) {
      try {
        final last = await _lastCheckTime();
        final now = _now();
        if (last != null && now.difference(last) < checkInterval) {
          return _lastResult;
        }
      } catch (_) {
        // A damaged setting must not block the check or the app.
      }
    }
    final checkedAt = _now();
    UpdateCheckResult result;
    try {
      final body = await _fetch(releasesUri).timeout(timeout);
      result = _parseResponse(body, checkedAt);
    } on TimeoutException {
      result = _error(
        checkedAt,
        'The update check timed out. Check your connection and try again.',
      );
    } on UpdateFetchException catch (e) {
      result = _error(checkedAt, e.message, rateLimited: e.rateLimited);
    } on SocketException {
      result = _error(
        checkedAt,
        'No internet connection. Update checks will work again when you are '
        'online.',
      );
    } on HttpException {
      result = _error(
        checkedAt,
        'The update server could not be reached. Try again later.',
      );
    } on FormatException {
      result = _error(
        checkedAt,
        'The update server returned an unexpected response.',
      );
    } catch (_) {
      result = _error(checkedAt, 'The update check failed. Try again later.');
    }
    _lastResult = result;
    await _storeLastCheck(checkedAt);
    return result;
  }

  UpdateCheckResult _error(
    DateTime checkedAt,
    String message, {
    bool rateLimited = false,
  }) => UpdateCheckResult(
    currentVersion: currentVersion,
    platform: platform,
    checkedAt: checkedAt,
    errorMessage: message,
    rateLimited: rateLimited,
  );

  UpdateCheckResult _parseResponse(String body, DateTime checkedAt) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return _error(
        checkedAt,
        'The update server returned an unexpected response.',
      );
    }
    if (decoded is! List) {
      return _error(
        checkedAt,
        'The update server returned an unexpected response.',
      );
    }
    UpdateRelease? best;
    for (final entry in decoded) {
      if (entry is! Map) continue;
      if (entry['draft'] == true || entry['prerelease'] == true) continue;
      final tag = entry['tag_name'];
      if (tag is! String) continue;
      final version = AppSemVer.tryParse(tag);
      if (version == null || version.isPrerelease) continue;
      final htmlUrl = entry['html_url'];
      if (htmlUrl is! String || !_isHttpsUrl(htmlUrl)) continue;
      final assets = <UpdateAsset>[];
      final rawAssets = entry['assets'];
      if (rawAssets is List) {
        for (final asset in rawAssets) {
          if (asset is! Map) continue;
          final name = asset['name'];
          final url = asset['browser_download_url'];
          if (name is! String || url is! String || !_isHttpsUrl(url)) continue;
          final size = asset['size'];
          assets.add(
            UpdateAsset(
              name: name,
              downloadUrl: url,
              size: size is num ? size.toInt() : 0,
            ),
          );
        }
      }
      DateTime? publishedAt;
      final published = entry['published_at'];
      if (published is String) publishedAt = DateTime.tryParse(published);
      final release = UpdateRelease(
        version: version,
        tagName: tag,
        title: entry['name'] is String && (entry['name'] as String).isNotEmpty
            ? entry['name'] as String
            : tag,
        htmlUrl: htmlUrl,
        notes: entry['body'] is String ? entry['body'] as String : '',
        assets: assets,
        publishedAt: publishedAt,
      );
      if (best == null || release.version > best.version) {
        best = release;
      }
    }
    if (best == null) {
      return UpdateCheckResult(
        currentVersion: currentVersion,
        platform: platform,
        checkedAt: checkedAt,
      );
    }
    final asset = selectAsset(best.assets, platform);
    return UpdateCheckResult(
      currentVersion: currentVersion,
      platform: platform,
      checkedAt: checkedAt,
      latestVersion: best.version,
      release: best,
      asset: asset,
    );
  }

  /// Opens a download or release-page URL with the platform's browser/store.
  Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      return false;
    }
    try {
      return await _urlOpener(uri);
    } catch (_) {
      return false;
    }
  }

  Future<DateTime?> _lastCheckTime() async {
    final settings = this.settings;
    if (settings == null) return _lastCheckAt;
    final raw = settings.get(updateLastCheckSetting);
    if (raw is String) return DateTime.tryParse(raw);
    return _lastCheckAt;
  }

  Future<void> _storeLastCheck(DateTime when) async {
    _lastCheckAt = when;
    final settings = this.settings;
    if (settings == null) return;
    try {
      await settings.set(
        updateLastCheckSetting,
        when.toUtc().toIso8601String(),
      );
    } catch (_) {
      // A settings failure must never turn a completed check into an error.
    }
  }

  static Future<bool> _defaultOpenUrl(Uri uri) => url_launcher.launchUrl(
    uri,
    mode: url_launcher.LaunchMode.externalApplication,
  );

  static Future<String> _defaultFetch(Uri uri) => fetchReleases(uri);

  /// Fetches the releases JSON with a bounded response size and friendly HTTP
  /// errors. Public so tests can point it at a local HTTP server.
  static Future<String> fetchReleases(Uri uri, {HttpClient? client}) async {
    final httpClient =
        client ??
        (HttpClient()
          ..connectionTimeout = const Duration(seconds: 8)
          ..userAgent = 'ExamTrainer/${AppConfig.appVersion}');
    final ownsClient = client == null;
    try {
      final request = await httpClient.getUrl(uri);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      request.headers.set('X-GitHub-Api-Version', '2022-11-28');
      final response = await request.close();
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > maxUpdateResponseBytes) {
          // Leaving the await-for cancels the response stream.
          throw const UpdateFetchException(
            'The update server returned an unexpected response.',
          );
        }
        bytes.addAll(chunk);
      }
      String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        throw const UpdateFetchException(
          'The update server returned an unexpected response.',
        );
      }
      if (response.statusCode == 200) return text;
      if (response.statusCode == 403 || response.statusCode == 429) {
        final remaining = response.headers.value('x-ratelimit-remaining');
        final retryAfter = response.headers.value('retry-after');
        final mentionsLimit = text.toLowerCase().contains('rate limit');
        final isLimit =
            response.statusCode == 429 ||
            remaining == '0' ||
            retryAfter != null ||
            mentionsLimit;
        throw UpdateFetchException(
          isLimit
              ? 'GitHub rate limit reached. Try again later.'
              : 'GitHub refused the update request. Try again later.',
          rateLimited: isLimit,
        );
      }
      if (response.statusCode == 404) {
        throw const UpdateFetchException(
          'No releases were found for this project.',
        );
      }
      throw UpdateFetchException(
        'The update server returned HTTP ${response.statusCode}. '
        'Try again later.',
      );
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }
}

bool _isHttpsUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

String _normAssetName(String name) => name.toLowerCase();

bool _hasBoundaryToken(String name, String token) =>
    RegExp('(^|[^a-z0-9])${RegExp.escape(token)}(?=\$|[^a-z0-9])')
        .hasMatch(name);

/// `x86` is not the same architecture token as `x86_64`.
bool _hasStandaloneX86(String name) =>
    RegExp(r'(^|[^a-z0-9])x86(?=$|[^a-z0-9])').hasMatch(name) &&
    !_hasBoundaryToken(name, 'x86_64');

const List<String> _allArchTokens = [
  'x64',
  'x86_64',
  'amd64',
  'universal',
  'x86',
  'ia32',
  'win32',
  'arm64',
  'aarch64',
  'armv7',
  'arm',
];

bool _isArchTokenPresent(String name) {
  final n = _normAssetName(name);
  for (final token in _allArchTokens) {
    if (token == 'x86') {
      if (_hasStandaloneX86(n)) return true;
    } else if (_hasBoundaryToken(n, token)) {
      return true;
    }
  }
  return false;
}

bool _archMatches(String name, String arch) {
  final n = _normAssetName(name);
  // `universal` is an explicit claim that the file contains both x86_64 and
  // arm64 slices. It is not an arch-neutral name, and it does not cover 32-bit
  // architectures.
  const tokensByArch = <String, List<String>>{
    'x64': ['x64', 'x86_64', 'amd64', 'universal'],
    'arm64': ['arm64', 'aarch64', 'universal'],
    'ia32': ['x86', 'ia32', 'win32'],
    'arm': ['arm', 'armv7'],
  };
  final tokens = tokensByArch[arch];
  if (tokens == null) return false;
  for (final token in tokens) {
    if (token == 'x86') {
      if (_hasStandaloneX86(n)) return true;
    } else if (_hasBoundaryToken(n, token)) {
      return true;
    }
  }
  return false;
}

/// Picks a matching asset. When [allowNeutral] is false, an asset without an
/// architecture token is not assumed to fit: the caller falls back to the
/// release page instead of offering a possibly wrong installer.
UpdateAsset? _pick(
  List<UpdateAsset> candidates,
  String arch, {
  bool allowNeutral = false,
}) {
  if (candidates.isEmpty) return null;
  if (arch != 'unknown') {
    final exact = [
      for (final a in candidates)
        if (_archMatches(a.name, arch)) a,
    ];
    if (exact.isNotEmpty) return exact.first;
  }
  if (!allowNeutral) return null;
  final archNeutral = [
    for (final a in candidates)
      if (!_isArchTokenPresent(a.name)) a,
  ];
  if (archNeutral.isNotEmpty) return archNeutral.first;
  // Every asset names a different architecture: do not offer a wrong one.
  return null;
}

/// Selects the correct release asset for [platform], or null when no safe
/// match exists (the caller then links to the release page instead).
UpdateAsset? selectAsset(List<UpdateAsset> assets, UpdatePlatform platform) {
  bool has(String name, List<String> suffixes) {
    final n = _normAssetName(name);
    return suffixes.any(n.endsWith);
  }

  switch (platform.os) {
    case 'windows':
      final list = [
        for (final a in assets)
          if (has(a.name, ['.exe']) &&
              _normAssetName(a.name).contains('windows'))
            a,
      ];
      return _pick(list, platform.arch);
    case 'linux':
      final appImages = [
        for (final a in assets)
          if (has(a.name, ['.appimage'])) a,
      ];
      final appImage = _pick(appImages, platform.arch);
      if (appImage != null) return appImage;
      if (platform.arch == 'arm64' || platform.arch == 'arm') return null;
      final debs = [
        for (final a in assets)
          if (has(a.name, ['.deb'])) a,
      ];
      // The .deb is amd64; never offer it to ARM Linux.
      return _pick(debs, platform.arch);
    case 'macos':
      final dmg = [
        for (final a in assets)
          if (has(a.name, ['.dmg'])) a,
      ];
      return _pick(dmg, platform.arch);
    case 'android':
      final apks = [
        for (final a in assets)
          if (has(a.name, ['.apk'])) a,
      ];
      // The published APK is a fat APK containing arm64-v8a, armeabi-v7a
      // and x86_64, so an arch-neutral APK is safe on any Android device.
      return _pick(apks, platform.arch, allowNeutral: true);
    case 'ios':
      // An IPA cannot be installed directly by a user; always use the
      // release page / App Store instructions.
      return null;
    default:
      return null;
  }
}
