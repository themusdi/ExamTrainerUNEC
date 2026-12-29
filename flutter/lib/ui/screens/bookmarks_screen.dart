import 'package:material_ui/material_ui.dart';

import '../../controllers/question_list_controller.dart';
import 'question_list_screen.dart';

/// Bookmarks & notes screen (`ui/revision_screen.py::BookmarksScreen`).
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key, this.pdfId});

  final int? pdfId;

  @override
  Widget build(BuildContext context) {
    return QuestionListScreen(mode: QuestionListMode.bookmarks, pdfId: pdfId);
  }
}
