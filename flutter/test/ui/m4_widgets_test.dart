import 'package:exam_trainer/ui/theme/app_colors.dart';
import 'package:exam_trainer/ui/widgets/adaptive_table.dart';
import 'package:exam_trainer/ui/widgets/app_badge.dart';
import 'package:exam_trainer/ui/widgets/app_card.dart';
import 'package:exam_trainer/ui/widgets/app_chart.dart';
import 'package:exam_trainer/ui/widgets/app_chip.dart';
import 'package:exam_trainer/ui/widgets/app_focus_ring.dart';
import 'package:exam_trainer/ui/widgets/app_search_field.dart';
import 'package:exam_trainer/ui/widgets/option_row.dart';
import 'package:exam_trainer/ui/widgets/question_card.dart';
import 'package:exam_trainer/ui/widgets/question_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'm4_test_utils.dart';

FocusRingPainter? activeFocusPainter(WidgetTester tester) {
  final matches = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.foregroundPainter is FocusRingPainter,
  );
  if (matches.evaluate().isEmpty) return null;
  final paint = tester.widget<CustomPaint>(matches.first);
  return paint.foregroundPainter as FocusRingPainter;
}

OptionRow buildOption(
  String letter,
  String text, {
  OptionState state = OptionState.normal,
  VoidCallback? onTap,
  Key? key,
}) {
  return OptionRow(
    key: key,
    letter: letter,
    blocks: [QuestionTextBlock(text)],
    state: state,
    onTap: onTap,
  );
}

Widget _countCell(String row) => const Text('4');

void main() {
  group('focus ring and focusable surfaces', () {
    testWidgets(
      'AppFocusSurface shows a visible focus ring and is keyboard operable',
      (tester) async {
        final handle = tester.ensureSemantics();
        var tapped = 0;
        await tester.pumpWidget(
          m4App(
            child: Center(
              child: AppFocusSurface(
                onTap: () => tapped++,
                padding: const EdgeInsets.all(8),
                semanticsLabel: 'Focus target',
                child: const Text('Focus me'),
              ),
            ),
          ),
        );
        expect(activeFocusPainter(tester), isNull);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final painter = activeFocusPainter(tester);
        expect(painter, isNotNull);
        expect(painter!.color, AppColors.light.focus);
        expect(painter.strokeWidth, 2.5);
        expect(painter.offset, 2);
        expect(
          AppColors.contrast(painter.color, AppColors.light.card),
          greaterThanOrEqualTo(3.0),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(tapped, 1);
        expect(tester.takeException(), isNull);
        handle.dispose();
      },
    );

    testWidgets(
      'focus ring meets 3:1 contrast in dark theme on a focused chip',
      (tester) async {
        var tapped = 0;
        await tester.pumpWidget(
          m4App(
            brightness: Brightness.dark,
            child: Center(
              child: AppChip('Filter', onTap: () => tapped++, selected: true),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final painter = activeFocusPainter(tester);
        expect(painter, isNotNull);
        expect(painter!.color, AppColors.dark.focus);
        expect(
          AppColors.contrast(painter.color, AppColors.dark.card),
          greaterThanOrEqualTo(3.0),
        );
        await tester.tap(find.text('Filter'));
        expect(tapped, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('interactive controls have at least a 48 dp touch target', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        m4App(
          width: 320,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppChip('Chip', onTap: () => taps++),
                OptionRow(
                  letter: 'A',
                  blocks: const [QuestionTextBlock('An option')],
                  onTap: () => taps++,
                ),
                FilledButton(
                  onPressed: () => taps++,
                  child: const Text('Action'),
                ),
                IconButton(
                  tooltip: 'Icon action',
                  onPressed: () => taps++,
                  icon: const Icon(Icons.info_outline),
                ),
                const AppSearchField(),
              ],
            ),
          ),
        ),
      );
      for (final finder in [
        find.byType(AppChip),
        find.byType(OptionRow),
        find.widgetWithText(FilledButton, 'Action'),
        find.byTooltip('Icon action'),
        find.byType(TextField),
      ]) {
        final size = tester.getSize(finder);
        expect(size.height, greaterThanOrEqualTo(48), reason: '$finder height');
        expect(size.width, greaterThanOrEqualTo(48), reason: '$finder width');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'theme fields show a focused border with the accent focus colour',
      (tester) async {
        await tester.pumpWidget(m4App(child: const Center(child: TextField())));
        final theme = Theme.of(tester.element(find.byType(TextField)))
            .inputDecorationTheme;
        expect(theme.focusedBorder!.borderSide.color, AppColors.light.focus);
        expect(theme.focusedBorder!.borderSide.width, 2);
        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('OptionRow', () {
    testWidgets(
      'renders normal, selected, correct and wrong states with state icons',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          m4App(
            width: 700,
            child: Column(
              children: [
                buildOption('A', 'Normal option', key: const Key('norm')),
                buildOption(
                  'B',
                  'Selected option',
                  state: OptionState.selected,
                  onTap: () {},
                  key: const Key('sel'),
                ),
                buildOption(
                  'C',
                  'Correct option',
                  state: OptionState.correct,
                  key: const Key('ok'),
                ),
                buildOption(
                  'D',
                  'Wrong option',
                  state: OptionState.wrong,
                  key: const Key('bad'),
                ),
              ],
            ),
          ),
        );
        Color colorOf(Key key) {
          final material = tester.widget<Material>(
            find
                .descendant(
                  of: find.byKey(key),
                  matching: find.byType(Material),
                )
                .first,
          );
          return material.color!;
        }

        expect(colorOf(const Key('norm')), AppColors.light.card);
        expect(colorOf(const Key('sel')), AppColors.light.sel);
        expect(colorOf(const Key('ok')), AppColors.light.ok);
        expect(colorOf(const Key('bad')), AppColors.light.bad);
        expect(
          find.descendant(
            of: find.byKey(const Key('ok')),
            matching: find.byIcon(Icons.check_circle),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('bad')),
            matching: find.byIcon(Icons.cancel),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('norm')),
            matching: find.byIcon(Icons.check_circle),
          ),
          findsNothing,
        );

        final semantics = tester
            .getSemantics(find.byKey(const Key('ok')))
            .getSemanticsData();
        expect(semantics.label, contains('Option C'));
        expect(semantics.label, contains('Correct option'));
        expect(semantics.label, contains('correct answer'));
        final selectedData = tester
            .getSemantics(find.byKey(const Key('sel')))
            .getSemanticsData();
        expect(selectedData.label, 'Option B: Selected option. selected');
        expect(selectedData.flagsCollection.isSelected.toBoolOrNull(), isTrue);
        expect(selectedData.flagsCollection.isButton, isTrue);
        expect(selectedData.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
        handle.dispose();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tap anywhere on the row selects the option and focus is visible',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          m4App(
            width: 800,
            child: Center(
              child: OptionRow(
                letter: 'A',
                blocks: const [
                  QuestionTextBlock('A long option text that wraps'),
                ],
                onTap: () => taps++,
              ),
            ),
          ),
        );
        final row = find.byType(OptionRow);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
        await tester.tap(find.text('A long option text that wraps'));
        expect(taps, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(activeFocusPainter(tester)?.color, AppColors.light.focus);
        await tester.tap(find.text('A'));
        expect(taps, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('does not overflow at 320 px and 2x text with a long option', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        m4App(
          textScale: 2.0,
          child: SingleChildScrollView(
            child: OptionRow(
              letter: 'H',
              blocks: const [
                QuestionTextBlock(
                  'A very long answer variant with Azerbaijani letters ə ğ ı ö ş ü ç Ə İ and a supercalifragilisticexpialidocious word',
                ),
              ],
              onTap: () {},
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(OptionRow)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('QuestionBlocks and QuestionCard', () {
    testWidgets(
      'renders text and decodes a picture block at the Python display scale',
      (tester) async {
        final rgba = Uint8List.fromList(List<int>.filled(4 * 2 * 4, 255));
        await tester.pumpWidget(
          m4App(
            width: 300,
            child: QuestionBlocks(
              maxWidth: 100,
              blocks: [
                const QuestionTextBlock('Stem text'),
                QuestionImageBlock(width: 4, height: 2, rgba: Uint8List(0)),
              ],
            ),
          ),
        );
        // The empty RGBA data shows the fallback text (no crash).
        expect(find.text('Stem text'), findsOneWidget);
        expect(find.text('[picture not available]'), findsOneWidget);

        await tester.pumpWidget(
          m4App(
            width: 300,
            child: QuestionBlocks(
              maxWidth: 100,
              blocks: [
                const QuestionTextBlock('Stem text'),
                QuestionImageBlock(width: 4, height: 2, rgba: rgba),
              ],
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        final raw = find.byType(RawImage);
        expect(raw, findsOneWidget);
        final imageWidget = tester.widget<RawImage>(raw);
        // 4 px * 0.75 = 3 dp, 2 px * 0.75 = 1 dp (Python int truncation).
        expect(imageWidget.width, 3);
        expect(imageWidget.height, 1);
        expect(find.bySemanticsLabel('Question picture'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuestionCard stacks header tools on narrow width and wraps text',
      (tester) async {
        var headerTaps = 0;
        await tester.pumpWidget(
          m4App(
            width: 340,
            textScale: 1.0,
            child: SingleChildScrollView(
              child: QuestionCard(
                header: '#12 marked',
                headerTrailing: [
                  IconButton(
                    tooltip: 'Favourite',
                    onPressed: () {},
                    icon: const Icon(Icons.star_border),
                  ),
                  IconButton(
                    tooltip: 'Note',
                    onPressed: () {},
                    icon: const Icon(Icons.edit_note),
                  ),
                ],
                stem: const [
                  QuestionTextBlock(
                    'A long stem that must wrap over several lines without any overflow on a small phone with large text.',
                  ),
                ],
                note: 'Remember this formula before the exam.',
                footer: OutlinedButton(
                  onPressed: () {},
                  child: const Text('Footer'),
                ),
                onHeaderTap: () => headerTaps++,
              ),
            ),
          ),
        );
        expect(find.text('#12 marked'), findsOneWidget);
        expect(find.textContaining('Remember this formula'), findsOneWidget);
        expect(find.text('Footer'), findsOneWidget);
        final header = tester.getTopLeft(find.text('#12 marked'));
        final tool = tester.getTopLeft(find.byTooltip('Favourite'));
        expect(tool.dy, greaterThan(header.dy));
        await tester.tap(find.text('#12 marked'));
        expect(headerTaps, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuestionCard and option rows do not overflow at 320 px and 2x text',
      (tester) async {
        setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
        await tester.pumpWidget(
          m4App(
            textScale: 2.0,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  QuestionCard(
                    header: 'Question with a very long header #123456',
                    headerTrailing: [
                      OutlinedButton(
                        onPressed: () {},
                        child: const Text('Open'),
                      ),
                    ],
                    stem: const [
                      QuestionTextBlock(
                        'Uzun sual mətni: ə ğ ı ö ş ü ç Ə İ və daha çox sözlərlə davam edən uzun bir cümlə.',
                      ),
                    ],
                    note: 'A long note that also has to wrap safely on a small screen at large text scale.',
                  ),
                  buildOption(
                    'A',
                    'Variant with a long text that wraps on a narrow screen',
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AdaptiveTable', () {
    const columns = <AppTableColumn<String>>[
      AppTableColumn(label: 'Name', cell: Text.new, width: 220),
      AppTableColumn(label: 'Count', cell: _countCell, width: 80),
    ];
    final rows = ['Row A', 'Row B'];

    testWidgets('wide layout shows a DataTable with horizontal scrolling', (
      tester,
    ) async {
      String? selected;
      await tester.pumpWidget(
        m4App(
          child: AdaptiveTable<String>(
            columns: columns,
            rows: rows,
            rowKey: (row) => row,
            selectedKeys: const {'Row A'},
            onSelect: (row) => selected = row,
            minTableWidth: 1200,
          ),
        ),
      );
      expect(find.byType(DataTable), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
        findsOneWidget,
      );
      final dataTable = tester.widget<DataTable>(find.byType(DataTable));
      expect(dataTable.rows.first.selected, isTrue);
      await tester.tap(find.text('Row B'));
      expect(selected, 'Row B');
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow layout switches to cards and keeps selection working', (
      tester,
    ) async {
      String? selected;
      await tester.pumpWidget(
        m4App(
          width: 400,
          child: AdaptiveTable<String>(
            columns: columns,
            rows: rows,
            rowKey: (row) => row,
            onSelect: (row) => selected = row,
          ),
        ),
      );
      expect(find.byType(DataTable), findsNothing);
      expect(find.text('Name'), findsNWidgets(2));
      expect(find.text('Row A'), findsOneWidget);
      await tester.tap(find.text('Row B'));
      expect(selected, 'Row B');
      expect(tester.takeException(), isNull);
    });

    testWidgets('supports custom card builder, onOpen and empty state', (
      tester,
    ) async {
      String? opened;
      await tester.pumpWidget(
        m4App(
          width: 400,
          child: AdaptiveTable<String>(
            columns: columns,
            rows: rows,
            rowKey: (row) => row,
            onOpen: (row) => opened = row,
            cardBuilder: (context, row, selected) => Text('CARD $row'),
          ),
        ),
      );
      expect(find.text('CARD Row A'), findsOneWidget);
      await tester.tap(find.text('CARD Row B'));
      expect(opened, 'Row B');

      await tester.pumpWidget(
        m4App(
          width: 400,
          child: AdaptiveTable<String>(
            columns: columns,
            rows: const [],
            rowKey: (row) => row,
            emptyText: 'Nothing here yet',
          ),
        ),
      );
      expect(find.text('Nothing here yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 320 px 2x text in card mode', (tester) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        m4App(
          textScale: 2.0,
          child: SingleChildScrollView(
            child: AdaptiveTable<String>(
              columns: [
                AppTableColumn(
                  label: 'Very long column label',
                  cell: (row) => Text('$row with a long value that wraps'),
                ),
              ],
              rows: rows,
              rowKey: (row) => row,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('AppSearchField', () {
    testWidgets(
      'reports typing, submits, and clears through the clear button',
      (tester) async {
        final handle = tester.ensureSemantics();
        final changed = <String>[];
        String? submitted;
        await tester.pumpWidget(
          m4App(
            width: 360,
            child: AppSearchField(
              onChanged: changed.add,
              onSubmitted: (value) => submitted = value,
            ),
          ),
        );
        expect(find.text('Search…'), findsOneWidget);
        expect(find.byTooltip('Clear search'), findsNothing);
        await tester.enterText(find.byType(TextField), 'algebra');
        await tester.pump();
        expect(changed.last, 'algebra');
        expect(find.byTooltip('Clear search'), findsOneWidget);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(submitted, 'algebra');
        await tester.tap(find.byTooltip('Clear search'));
        await tester.pump();
        expect(changed.last, '');
        expect(find.byTooltip('Clear search'), findsNothing);
        final semantics = tester.getSemantics(find.byType(AppSearchField));
        expect(semantics.label, contains('Search'));
        handle.dispose();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'uses an external controller and does not overflow at 320 px 2x',
      (tester) async {
        setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
        final controller = TextEditingController(text: 'initial');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          m4App(
            width: 288,
            textScale: 2.0,
            child: AppSearchField(controller: controller),
          ),
        );
        expect(controller.text, 'initial');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AppChart', () {
    test('niceMax matches ui/charts.py::ChartCanvas._nice', () {
      expect(ChartMath.niceMax(0), 1);
      expect(ChartMath.niceMax(-5), 1);
      expect(ChartMath.niceMax(1), 1);
      expect(ChartMath.niceMax(1.1), 2);
      expect(ChartMath.niceMax(2), 2);
      expect(ChartMath.niceMax(2.1), 5);
      expect(ChartMath.niceMax(5), 5);
      expect(ChartMath.niceMax(6), 10);
      expect(ChartMath.niceMax(10), 10);
      expect(ChartMath.niceMax(11), 20);
      expect(ChartMath.niceMax(100), 100);
      expect(ChartMath.niceMax(101), 200);
    });

    test('formatAxisValue follows Python :g style for common values', () {
      expect(ChartMath.formatAxisValue(0), '0');
      expect(ChartMath.formatAxisValue(2.5), '2.5');
      expect(ChartMath.formatAxisValue(12.5), '12.5');
      expect(ChartMath.formatAxisValue(100), '100');
      expect(ChartMath.formatAxisValue(1000000), '1e+06');
      expect(ChartMath.formatAxisValue(0.00001), '1e-05');
      expect(ChartMath.formatAxisValue(1.25e7), '1.25e+07');
    });

    test('axis font scales with body text and clamps 10..14', () {
      expect(ChartMath.axisFontSize(12), 10);
      expect(ChartMath.axisFontSize(16), 12);
      expect(ChartMath.axisFontSize(20), 14);
      expect(ChartMath.axisFontSize(30), 14);
    });

    test('x labels are thinned to at least 40 dp apart and measured width', () {
      expect(ChartMath.xLabelStep(count: 30, span: 300, slotWidth: 10), 4);
      expect(
        ChartMath.xLabelStep(
          count: 10,
          span: 400,
          slotWidth: 40,
          maxLabelWidth: 70,
        ),
        2,
      );
      expect(ChartMath.xLabelStep(count: 0, span: 300, slotWidth: 10), 1);
      expect(ChartMath.xLabelStep(count: 5, span: 0, slotWidth: 10), 1);
    });

    testWidgets('shows empty text when there is no data', (tester) async {
      await tester.pumpWidget(
        m4App(
          child: const AppChart(
            kind: AppChartKind.bar,
            labels: ['Mon', 'Tue'],
            values: [null, null],
            emptyText: 'No data yet',
          ),
        ),
      );
      expect(find.text('No data yet'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('No data yet')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders bar and line charts with a semantics summary', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        m4App(
          child: const Column(
            children: [
              SizedBox(
                width: 600,
                child: AppChart(
                  kind: AppChartKind.bar,
                  labels: ['Mon', 'Tue', 'Wed'],
                  values: [3, null, 8],
                  yMax: 10,
                  unit: '%',
                ),
              ),
              SizedBox(
                width: 600,
                child: AppChart(
                  kind: AppChartKind.line,
                  labels: ['Mon', 'Tue', 'Wed'],
                  values: [50, 75, 100],
                  colors: [Color(0xFF1E5BD0)],
                ),
              ),
            ],
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AppChart),
          matching: find.byType(CustomPaint),
        ),
        findsNWidgets(2),
      );
      expect(find.bySemanticsLabel(RegExp('Bar chart')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Line chart')), findsOneWidget);
      final summary = find.bySemanticsLabel(RegExp('Bar chart'));
      expect(tester.getSemantics(summary).label, contains('Tue: no data'));
      handle.dispose();
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not overflow at 320 px and 2x text with many labels', (
      tester,
    ) async {
      setTestWindow(tester, size: const Size(320, 568), textScale: 2.0);
      await tester.pumpWidget(
        m4App(
          width: 288,
          textScale: 2.0,
          child: SingleChildScrollView(
            child: AppChart(
              kind: AppChartKind.line,
              labels: [for (var i = 1; i <= 30; i++) 'Day $i'],
              values: [for (var i = 1; i <= 30; i++) i * 3.5],
              unit: '%',
              height: 170,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('AppBadge and cards stay usable with selected chip states', (
    tester,
  ) async {
    await tester.pumpWidget(
      m4App(
        width: 400,
        child: AppCard(
          child: Column(
            children: [
              const AppBadge('3'),
              AppChip('Selected', onTap: () {}, selected: true),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Selected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
