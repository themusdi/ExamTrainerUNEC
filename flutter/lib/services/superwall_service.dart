/// Superwall subscription infrastructure and paywall integration.
///
/// The iOS public API key is a public client key. Override either key with
/// `--dart-define=SUPERWALL_IOS_API_KEY=...` or
/// `--dart-define=SUPERWALL_ANDROID_API_KEY=...`. Both keys are public client
/// keys; the Android key is not a secret.
library;

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:superwallkit_flutter/superwallkit_flutter.dart';

import '../core/config.dart';

/// Placement names used by the app. Keep these stable: Superwall campaigns
/// match them exactly.
class SuperwallPlacements {
  const SuperwallPlacements._();

  static const String examCompleted = 'app_metric_exam_completed';
}

/// Starts Superwall on iOS and Android. Desktop platforms are a no-op.
class SuperwallService {
  const SuperwallService._();

  static const String iosPublicApiKey = String.fromEnvironment(
    'SUPERWALL_IOS_API_KEY',
    defaultValue: 'pk_l8JlzILf46sa_Rgki47ch',
  );

  static const String androidPublicApiKey = String.fromEnvironment(
    'SUPERWALL_ANDROID_API_KEY',
    defaultValue: 'pk_4fDBEUxhzdWOfG2mow6gk',
  );

  /// Custom URL scheme registered in Info.plist and AndroidManifest.xml.
  static const String deepLinkScheme = 'examtrainer';

  static bool _configured = false;
  static bool _ready = false;
  static SubscriptionStatus _subscriptionStatus = SubscriptionStatus.unknown;
  // Both streams live for the whole app process; the app never signs out.
  // ignore: cancel_subscriptions
  static StreamSubscription<SubscriptionStatus>? _statusSubscription;
  // ignore: cancel_subscriptions
  static StreamSubscription<Uri>? _linkSubscription;
  static Uri? _pendingLink;

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static bool get isConfigured => _configured;

  /// True after the native SDK reports that configuration completed.
  static bool get isReady => _ready;

  /// Latest known subscription status for the current Superwall user.
  static SubscriptionStatus get subscriptionStatus => _subscriptionStatus;

  static String get _apiKey {
    if (kIsWeb) return '';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => iosPublicApiKey,
      TargetPlatform.android => androidPublicApiKey,
      _ => '',
    };
  }

  /// Configures Superwall once. Safe to call on every launch and on desktop.
  static void configure() {
    if (_configured || !isSupported) return;
    final key = _apiKey;
    if (!key.startsWith('pk_')) return;
    _configured = true;
    try {
      Superwall.configure(key, completion: _onConfigured);
      _statusSubscription ??= Superwall.shared.subscriptionStatus.listen(
        (status) => _subscriptionStatus = status,
        onError: (Object _) {},
      );
    } catch (_) {
      _configured = false;
      _ready = false;
    }
  }

  static void _onConfigured() {
    _ready = true;
    final pending = _pendingLink;
    _pendingLink = null;
    if (pending != null) {
      unawaited(_handleDeepLink(pending));
    }
    unawaited(setUserAttributes());
  }

  /// Sets non-personal app attributes for audience targeting.
  static Future<void> setUserAttributes() async {
    if (!isSupported || !_ready) return;
    try {
      await Superwall.shared.setUserAttributes(<String, Object?>{
        'app_version': AppConfig.appVersion,
        'platform': defaultTargetPlatform.name,
      });
    } catch (_) {
      // User attributes must never break the app.
    }
  }

  /// Records an app event as a Superwall placement. A dashboard campaign can
  /// present a paywall for it; without one the call only tracks the event.
  static Future<void> registerPlacement(
    String placement, {
    Map<String, Object>? params,
  }) async {
    if (!isSupported || !_ready) return;
    try {
      await Superwall.shared.registerPlacement(placement, params: params);
    } catch (_) {
      // Superwall failures must never break the app.
    }
  }

  /// Forwards incoming URL scheme / App Links to Superwall.
  static void startDeepLinkHandling() {
    if (!isSupported || !_configured || _linkSubscription != null) return;
    try {
      final links = AppLinks();
      unawaited(
        links
            .getInitialLink()
            .then((uri) {
              if (uri != null) unawaited(_handleDeepLink(uri));
            })
            .catchError((Object _) {}),
      );
      _linkSubscription = links.uriLinkStream.listen(
        (uri) => unawaited(_handleDeepLink(uri)),
        onError: (Object _) {},
      );
    } catch (_) {
      _linkSubscription = null;
    }
  }

  static Future<void> _handleDeepLink(Uri uri) async {
    if (!_ready) {
      _pendingLink = uri;
      return;
    }
    try {
      await Superwall.shared.handleDeepLink(uri);
    } catch (_) {
      // A bad deep link must never break the app.
    }
  }

  /// Records a finished exam. Never blocks or changes exam flow.
  static void recordExamCompleted() {
    if (!isSupported || !_ready) return;
    unawaited(registerPlacement(SuperwallPlacements.examCompleted));
  }
}
