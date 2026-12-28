// Performance test for a generated 1500-question PDF (Python reference test
// test_large_bank_speed uses the same 60 s parse budget).
//
// The large PDF is generated on demand and kept out of git:
//   .venv/bin/python -c "import sys; sys.path.insert(0, 'tests'); \
//     import make_sample_pdf; make_sample_pdf.make('flutter/test/pdf_large/sample_1500.pdf', 1500)"
// The test runs when the file exists and is skipped otherwise.
import 'dart:io';

import 'package:exam_trainer/pdf/pdf_loader.dart';
import 'package:exam_trainer/pdf/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final big = File('test/pdf_large/sample_1500.pdf');

  test(
    '1500-question PDF parses and opens a bank within the 60 s budget',
    () {
      final sha = fileSha256(big.path);
      final temp = Directory.systemTemp.createTempSync('large_bank_test');
      addTearDown(() {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      });
      final stopwatch = Stopwatch()..start();
      final questions = loadQuestions(
        big.path,
        sha,
        temp.path,
        useCache: false,
      );
      final bank = QuestionBank(path: big.path, questions: questions);
      stopwatch.stop();
      expect(bank.numbers, hasLength(1500));
      expect(questions.first.opts, isNotEmpty);
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 60)));

      // Text-only helpers over every question stay fast.
      final textWatch = Stopwatch()..start();
      for (final n in bank.numbers) {
        expect(bank.preview(n), isNotEmpty);
        expect(bank.plain(n)['number'], n);
      }
      textWatch.stop();
      expect(textWatch.elapsed, lessThan(const Duration(seconds: 10)));

      // Every 7th question has a picture; load a sample of them.
      for (final n in [7, 14, 21, 28, 35, 700, 1498]) {
        final loaded = bank.load(n);
        expect(loaded.stem, isNotEmpty);
      }
      expect(bank.debugRenderedPageCacheSize, lessThanOrEqualTo(4));
      expect(bank.debugLoadedQuestionCacheSize, lessThanOrEqualTo(150));
      bank.close();
    },
    skip: big.existsSync()
        ? false
        : 'generated 1500-question PDF not present (see test comment)',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
