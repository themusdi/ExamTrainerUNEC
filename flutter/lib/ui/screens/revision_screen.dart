import 'package:material_ui/material_ui.dart';

import '../../controllers/question_list_controller.dart';
import 'question_list_screen.dart';

/// Revision screen (`ui/revision_screen.py::RevisionScreen`).
class RevisionScreen extends StatelessWidget {
  const RevisionScreen({super.key, this.pdfId});

  final int? pdfId;

  @override
  Widget build(BuildContext context) {
    return QuestionListScreen(mode: QuestionListMode.revision, pdfId: pdfId);
  }
}
