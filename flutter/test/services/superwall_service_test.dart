import 'package:exam_trainer/services/superwall_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superwallkit_flutter/superwallkit_flutter.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('Superwall stays disabled on desktop and exposes public config', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(SuperwallService.isSupported, isFalse);
    expect(SuperwallService.iosPublicApiKey, startsWith('pk_'));
    expect(SuperwallService.deepLinkScheme, 'examtrainer');
    expect(SuperwallPlacements.examCompleted, 'app_metric_exam_completed');

    SuperwallService.configure();
    SuperwallService.startDeepLinkHandling();
    SuperwallService.recordExamCompleted();

    expect(SuperwallService.isConfigured, isFalse);
    expect(SuperwallService.isReady, isFalse);
    expect(SuperwallService.subscriptionStatus, SubscriptionStatus.unknown);
  });

  test('Android has a configured public API key', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(SuperwallService.isSupported, isTrue);
    expect(SuperwallService.androidPublicApiKey, startsWith('pk_'));
    // Unit tests have no native Superwall plugin, so configure cannot complete.
    expect(SuperwallService.configure, returnsNormally);
    expect(SuperwallService.isReady, isFalse);
  });
}
