/// Data passed between the worker part (`prepare`) and main-thread library
/// methods, mirroring `library.OpenData`.
library;

import '../../pdf/pdf_loader.dart' show questionsFromJson, questionsToJson;
import '../../pdf/pdf_models.dart';
import '../../pdf/pdf_parser.dart' show fingerprint;

class OpenData {
  const OpenData({
    required this.path,
    required this.sha,
    required this.size,
    required this.mtime,
    this.questions = const [],
  });

  final String path;
  final String sha;
  final int size;
  final double mtime;
  final List<PdfQuestion> questions;

  /// Serialisable form for isolate transfer.
  Map<String, Object?> toJson() => {
    'path': path,
    'sha': sha,
    'size': size,
    'mtime': mtime,
    'questions': questionsToJson(questions),
  };

  factory OpenData.fromJson(Map<String, Object?> data) => OpenData(
    path: data['path']! as String,
    sha: data['sha']! as String,
    size: (data['size']! as num).toInt(),
    mtime: (data['mtime']! as num).toDouble(),
    questions: questionsFromJson(data['questions']),
  );
}

/// First question wins when a number appears twice (as in QuestionBank).
Map<int, String> questionFps(List<PdfQuestion> questions) {
  final out = <int, String>{};
  for (final q in questions) {
    out.putIfAbsent(q.num, () => fingerprint(q));
  }
  return out;
}
