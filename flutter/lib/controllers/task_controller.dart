import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/task_service.dart';
import '../ui/strings.dart';

/// ChangeNotifier around [TaskService] for the app-level progress strip.
///
/// Only one task runs at a time, like `App.run_task`. If a task is already active,
/// [start] throws [TaskBusyException]; the caller shows [AppStrings.busyMessage].
class TaskController extends ChangeNotifier {
  TaskController({TaskService? service}) : _service = service ?? TaskService();

  final TaskService _service;

  bool _busy = false;
  double _fraction = 0;
  String _label = '';
  bool _cancellable = true;
  TaskHandle<Object?>? _current;

  bool get busy => _busy;
  double get fraction => _fraction;
  String get label => _label;
  bool get cancellable => _cancellable;
  bool get serviceBusy => _service.isBusy;

  /// Starts a cancellable task and updates [busy], [fraction] and [label].
  ///
  /// Throws [TaskBusyException] if this controller or the underlying service already has an
  /// active task. Callbacks run after the busy state is cleared, so a callback may start the
  /// next task.
  TaskHandle<T> start<T>({
    required String label,
    required FutureOr<T> Function(TaskProgress progress) work,
    void Function(T result)? onDone,
    void Function(Object error)? onError,
    bool cancellable = true,
  }) {
    if (_busy || _service.isBusy) {
      throw const TaskBusyException(AppStrings.busyMessage);
    }
    _busy = true;
    _fraction = 0;
    _label = label;
    _cancellable = cancellable;
    _current = null;
    notifyListeners();

    final TaskHandle<T> handle;
    try {
      handle = _service.run<T>(
        work: work,
        onProgress: (fraction, text) {
          if (!_busy) return;
          _fraction = fraction.clamp(0.0, 1.0).toDouble();
          if (text.isNotEmpty) _label = text;
          notifyListeners();
        },
        onDone: (result) {
          _finish();
          onDone?.call(result);
        },
        onError: (error) {
          _finish();
          onError?.call(error);
        },
        onCancel: _finish,
      );
    } catch (_) {
      _finish();
      rethrow;
    }
    _current = handle;
    // Callers may ignore the returned future; prevent an unhandled error report.
    handle.future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return handle;
  }

  /// Requests cancellation of the active task, if any.
  void cancel() {
    _current?.cancel();
  }

  void _finish() {
    if (!_busy) return;
    _busy = false;
    _fraction = 0;
    _label = '';
    _cancellable = true;
    _current = null;
    notifyListeners();
  }
}
