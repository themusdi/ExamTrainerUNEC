/// Maps a parsed question bank and saved question state to the Question Viewer model.
library;

import '../data/models/db_models.dart';
import '../pdf/question_bank.dart';
import '../ui/widgets/question_content.dart';

List<QuestionBlock> questionBlocksFromBank(List<BankBlock> blocks) => [
  for (final block in blocks)
    switch (block) {
      BankTextBlock(:final text) => QuestionTextBlock(text),
      BankImageBlock(:final image) => QuestionImageBlock(
        width: image.width,
        height: image.height,
        rgba: image.rgba,
      ),
    },
];

/// Viewer data for [num] in [bank], including the saved favourite / difficult / note state.
///
/// Returns null when the question is not in the bank (`QuestionViewer` shows "not found").
QuestionViewerData? viewerDataFromBank(
  QuestionBank bank,
  int num, {
  QStateRow? qstate,
}) {
  if (!bank.q.containsKey(num)) return null;
  final loaded = bank.load(num);
  return QuestionViewerData(
    num: num,
    stem: questionBlocksFromBank(loaded.stem),
    options: [
      for (final option in loaded.opts)
        QuestionOptionData(
          correct: option.correct,
          blocks: questionBlocksFromBank(option.blocks),
        ),
    ],
    favorite: (qstate?.favorite ?? 0) != 0,
    difficult: (qstate?.difficult ?? 0) != 0,
    note: qstate?.note ?? '',
  );
}
