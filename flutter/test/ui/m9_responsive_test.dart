import 'package:exam_trainer/app/routes.dart';
import 'package:exam_trainer/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../m8_test_utils.dart';
import '../m9_test_utils.dart';

void main() {
  testWidgets(
    'Stats and Settings have no overflow across sizes, scales and themes and scroll to the end',
    (tester) async {
      const sizes = [
        Size(320, 568),
        Size(390, 844),
        Size(568, 320),
        Size(600, 900),
        Size(840, 900),
        Size(1280, 900),
      ];
      for (final theme in ['light', 'dark']) {
        final env = await createM9StatsEnv(
          prefix: 'm9_ui_resp_${theme}_',
          theme: theme,
        );
        addTearDown(env.dispose);
        await seedM9Stats(env);
        for (final route in [AppRoutes.stats, AppRoutes.settings]) {
          for (final size in sizes) {
            for (final scale in const [1.0, 1.5, 2.0]) {
              final reason =
                  '$route $theme ${size.width.toInt()}x${size.height.toInt()} '
                  'scale $scale';
              await pumpM8(
                tester,
                env,
                size: size,
                textScale: scale,
                route: route,
                settle: false,
              );
              if (route == AppRoutes.stats) {
                await waitForM8(
                  tester,
                  () => find
                      .byKey(const ValueKey('stats-score-chart'))
                      .evaluate()
                      .isNotEmpty,
                  reason: 'stats loaded $reason',
                );
              }
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: 'initial $reason');

              final bottomKey = route == AppRoutes.stats
                  ? 'stats-export'
                  : 'settings-clear-history';
              final bottom = find.byKey(ValueKey(bottomKey));
              await tester.ensureVisible(bottom);
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason: 'scrolled $reason',
              );

              // Primary buttons meet the touch target (desktop buttons are 40 dp tall).
              final minHeight = size.width >= 1200 ? 40.0 : 48.0;
              for (final key
                  in route == AppRoutes.stats
                      ? ['stats-export']
                      : [
                          'settings-backup',
                          'settings-open-folder',
                          'settings-clear-history',
                        ]) {
                final finder = find.byKey(ValueKey(key));
                await tester.ensureVisible(finder);
                await tester.pump();
                expect(
                  tester.getSize(finder).height,
                  greaterThanOrEqualTo(minHeight),
                  reason: '$key touch target $reason',
                );
              }
            }
          }
        }
      }
    },
  );

  testWidgets(
    'keyboard Tab moves focus through Statistics and Settings controls',
    (tester) async {
      final env = await createM9StatsEnv(prefix: 'm9_ui_resp_keys_');
      addTearDown(env.dispose);
      await seedM9Stats(env);
      for (final route in [AppRoutes.stats, AppRoutes.settings]) {
        await pumpM8(tester, env, route: route, settle: false);
        if (route == AppRoutes.stats) {
          await waitForM8(
            tester,
            () => find
                .byKey(const ValueKey('stats-score-chart'))
                .evaluate()
                .isNotEmpty,
            reason: 'stats loaded',
          );
        }
        await tester.pumpAndSettle();
        final seen = <String>{};
        for (var i = 0; i < 12; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final focus = FocusManager.instance.primaryFocus;
          if (focus != null) {
            seen.add(
              '${focus.debugLabel}-${focus.context?.widget.runtimeType}-'
              '${focus.context?.hashCode}',
            );
          }
        }
        expect(seen.length, greaterThan(3), reason: '$route focus traversal');
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('Stats and Settings screens render on a short landscape phone', (
    tester,
  ) async {
    final env = await createM9StatsEnv(
      prefix: 'm9_ui_resp_land_',
      theme: 'dark',
    );
    addTearDown(env.dispose);
    await seedM9Stats(env);
    await pumpM8(
      tester,
      env,
      size: const Size(568, 320),
      route: AppRoutes.stats,
      settle: false,
    );
    await waitForM8(
      tester,
      () =>
          find.byKey(const ValueKey('stats-score-chart')).evaluate().isNotEmpty,
      reason: 'landscape stats',
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.statistics), findsWidgets);
    expect(find.byKey(const ValueKey('stats-score-chart')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('stats-export')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
