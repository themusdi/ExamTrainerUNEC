import 'package:exam_trainer/ui/theme/app_colors.dart';
import 'package:exam_trainer/ui/widgets/app_badge.dart';
import 'package:exam_trainer/ui/widgets/app_chip.dart';
import 'package:exam_trainer/ui/widgets/option_row.dart';
import 'package:exam_trainer/ui/widgets/question_card.dart';
import 'package:exam_trainer/ui/widgets/question_content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'golden_fonts.dart';
import 'm4_test_utils.dart';

/// Baseline golden for the M4 design system: palette, typography, buttons, chips,
/// question card and option states. The same content is rendered in both themes.
Future<void> _loadAppFonts() => loadGoldenFonts();

Widget _baseline(Brightness brightness, Key boundaryKey) {
  final colors = brightness == Brightness.dark
      ? AppColors.dark
      : AppColors.light;
  return m4App(
    brightness: brightness,
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        return Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: Container(
              width: 420,
              color: colors.bg,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Exam Trainer',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Design system baseline',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        onPressed: () {},
                        child: const Text('Primary'),
                      ),
                      OutlinedButton(
                        onPressed: () {},
                        child: const Text('Secondary'),
                      ),
                      TextButton(onPressed: () {}, child: const Text('Text')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const AppBadge('1'),
                      const AppChip('Selected', selected: true, onTap: _noop),
                      const AppChip('Category', onTap: _noop),
                      AppChip(
                        'Flag',
                        background: colors.flag,
                        foreground: colors.text,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const QuestionCard(
                    header: 'Question 3 of 10',
                    stem: [
                      QuestionTextBlock(
                        'Which statement about the exam rules is correct?',
                      ),
                    ],
                    note: 'Saved note for review.',
                  ),
                  const SizedBox(height: 12),
                  const OptionRow(
                    letter: 'A',
                    blocks: [QuestionTextBlock('Normal option')],
                    onTap: _noop,
                  ),
                  const SizedBox(height: 8),
                  const OptionRow(
                    letter: 'B',
                    blocks: [QuestionTextBlock('Selected option')],
                    state: OptionState.selected,
                    onTap: _noop,
                  ),
                  const SizedBox(height: 8),
                  const OptionRow(
                    letter: 'C',
                    blocks: [QuestionTextBlock('Correct answer')],
                    state: OptionState.correct,
                  ),
                  const SizedBox(height: 8),
                  const OptionRow(
                    letter: 'D',
                    blocks: [QuestionTextBlock('Wrong answer')],
                    state: OptionState.wrong,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

void _noop() {}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadAppFonts();
  });

  testWidgets('design system baseline matches the light golden', (
    tester,
  ) async {
    setTestWindow(tester, size: const Size(900, 900));
    const key = ValueKey('baseline');
    await tester.pumpWidget(_baseline(Brightness.light, key));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m4_design_system_light.png'),
    );
  });

  testWidgets('design system baseline matches the dark golden', (tester) async {
    setTestWindow(tester, size: const Size(900, 900));
    const key = ValueKey('baseline');
    await tester.pumpWidget(_baseline(Brightness.dark, key));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/m4_design_system_dark.png'),
    );
  });
}
