import 'package:exam_trainer/ui/theme/app_colors.dart';
import 'package:exam_trainer/ui/theme/app_theme.dart';
import 'package:exam_trainer/ui/widgets/app_badge.dart';
import 'package:exam_trainer/ui/widgets/app_card.dart';
import 'package:exam_trainer/ui/widgets/app_chip.dart';
import 'package:exam_trainer/ui/widgets/empty_state.dart';
import 'package:exam_trainer/ui/widgets/flow_grid.dart';
import 'package:exam_trainer/ui/widgets/page_body.dart';
import 'package:exam_trainer/ui/widgets/section_heading.dart';
import 'package:exam_trainer/ui/widgets/stat_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget wrap(Widget child, {double width = 800, double textScale = 1.0}) {
  return MaterialApp(
    theme: buildAppTheme(brightness: Brightness.light, fontBaseSize: 12),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: SizedBox(
          width: width,
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('FlowGrid.columnsFor', () {
    test('matches FlowFrame column rules', () {
      expect(FlowGrid.columnsFor(320, 190), 1);
      expect(FlowGrid.columnsFor(400, 190), 2);
      expect(FlowGrid.columnsFor(640, 190), 3);
      expect(FlowGrid.columnsFor(1200, 190), 6);
      expect(FlowGrid.columnsFor(0, 190), 1);
      expect(FlowGrid.columnsFor(double.infinity, 190), 1);
      expect(FlowGrid.columnsFor(1200, 190, itemCount: 4), 4);
    });
  });

  group('pageHorizontalPadding', () {
    test('follows RESPONSIVE_UI_SPEC breakpoints', () {
      expect(pageHorizontalPadding(320), 16);
      expect(pageHorizontalPadding(599), 16);
      expect(pageHorizontalPadding(600), 24);
      expect(pageHorizontalPadding(1199), 24);
      expect(pageHorizontalPadding(1200), 32);
      expect(pageHorizontalPadding(1920), 32);
    });
  });

  testWidgets('FlowGrid lays children out in rows', (tester) async {
    await tester.pumpWidget(
      wrap(
        const FlowGrid(
          minItemWidth: 190,
          children: [
            SizedBox(height: 40, child: Text('A')),
            SizedBox(height: 40, child: Text('B')),
            SizedBox(height: 40, child: Text('C')),
          ],
        ),
        width: 400,
      ),
    );
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 2 columns at 400 px: A and B share the first row, C starts the second row.
    final a = tester.getTopLeft(find.text('A'));
    final b = tester.getTopLeft(find.text('B'));
    final c = tester.getTopLeft(find.text('C'));
    expect(b.dy, a.dy);
    expect(c.dy, greaterThan(a.dy));
    expect(c.dx, closeTo(a.dx, 0.01));
  });

  testWidgets('StatCard shows value, caption and optional sub text', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const StatCard(
          value: '87.5%',
          caption: 'Overall accuracy',
          sub: 'last 30 days',
        ),
      ),
    );
    expect(find.text('87.5%'), findsOneWidget);
    expect(find.text('Overall accuracy'), findsOneWidget);
    expect(find.text('last 30 days'), findsOneWidget);
  });

  testWidgets('SectionHeading shows title and subtitle', (tester) async {
    await tester.pumpWidget(
      wrap(
        const SectionHeading(
          title: 'Exam history',
          subtitle: 'Every finished exam.',
        ),
      ),
    );
    expect(find.text('Exam history'), findsOneWidget);
    expect(find.text('Every finished exam.'), findsOneWidget);
  });

  testWidgets('EmptyState triggers its action', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      wrap(
        EmptyState(
          icon: Icons.library_books_outlined,
          title: 'Your library is empty',
          message: 'Add one or more PDF files with exam questions.',
          actionLabel: 'Add PDF(s)…',
          onAction: () => tapped++,
        ),
      ),
    );
    expect(find.text('Your library is empty'), findsOneWidget);
    await tester.tap(find.text('Add PDF(s)…'));
    expect(tapped, 1);
  });

  testWidgets('AppBadge grows with the system text scale (audit U-8)', (
    tester,
  ) async {
    final badgeBox = find.descendant(
      of: find.byType(AppBadge),
      matching: find.byType(Container),
    );
    await tester.pumpWidget(wrap(const AppBadge('1')));
    final normal = tester.getSize(badgeBox);
    await tester.pumpWidget(wrap(const AppBadge('1'), textScale: 2.0));
    final large = tester.getSize(badgeBox);
    expect(large.width, greaterThan(normal.width));
    expect(large.width, closeTo(52, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppChip and AppCard render with theme colours', (tester) async {
    await tester.pumpWidget(wrap(const AppCard(child: AppChip('Maths'))));
    expect(find.text('Maths'), findsOneWidget);
    final card = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(AppCard),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.light.card);
    expect(decoration.border, isNotNull);
  });

  testWidgets(
    'AppBadge, chips and cards do not overflow at 320 px and 2x text',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const SingleChildScrollView(
            child: Column(
              children: [
                SectionHeading(
                  title: 'A very long heading that must wrap safely on a small screen',
                ),
                AppCard(child: AppChip('A long category name')),
                EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing here yet',
                  message: 'A message that wraps over multiple lines on a small phone screen.',
                ),
              ],
            ),
          ),
          width: 320,
          textScale: 2.0,
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
