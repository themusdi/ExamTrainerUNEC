/// Lightweight error types shared by the PDF loader, database and services.
///
/// Mirrors the exception types of `pdf_parser.py`, `database.py` and the
/// service modules:
/// * [PdfLoadError] - friendly message to show to the user.
/// * [CancelledError] - raised from a progress callback to abort a task.
/// * [DatabaseError] - database open/version problems with user-facing text.
/// * [ValueError] - validation errors equivalent to Python `ValueError`.
library;

/// A problem with a PDF that can be shown to the user as is.
class PdfLoadError implements Exception {
  const PdfLoadError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Raised from a progress callback to abort a running parse.
class CancelledError implements Exception {
  const CancelledError([this.message = 'Cancelled']);

  final String message;

  @override
  String toString() => message;
}

/// A problem with the SQLite database that can be shown to the user as is.
class DatabaseError implements Exception {
  const DatabaseError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Validation error with the same message text as the Python ValueError.
class ValueError implements Exception {
  const ValueError(this.message);

  final String message;

  @override
  String toString() => message;
}
