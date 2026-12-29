/// Background tasks with progress and cancellation, mirroring `tasks.py`.
///
/// CPU-heavy work (PDF hashing/parsing) runs in a separate isolate. Results
/// and progress are delivered on the calling isolate. Cancelling a task stops
/// further callbacks, like the Python runner.
library;

import 'dart:async';
import 'dart:isolate';

import '../core/result.dart';
import '../data/models/open_data.dart';
import 'library_worker.dart';

/// Cancellation flag shared with a task's progress callback.
class Task {
  bool _cancelled = false;

  bool get cancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

/// Progress callback passed to task work. Throws [CancelledError] after
/// [Task.cancel] was called.
class TaskProgress {
  TaskProgress(this.task, this._onProgress);

  final Task task;
  final void Function(double fraction, String text)? _onProgress;

  void call(double fraction, [String text = '']) {
    if (task.cancelled) throw const CancelledError();
    _onProgress?.call(fraction, text);
  }
}

/// Handle returned when a task starts.
class TaskHandle<T> {
  TaskHandle(this.task, this.future, {this.cancelAction});

  final Task task;
  final Future<T> future;
  final void Function()? cancelAction;
  bool _cancelRequested = false;

  /// Completes with the result, or with [CancelledError] when cancelled.
  void cancel() {
    if (_cancelRequested) return;
    _cancelRequested = true;
    task.cancel();
    cancelAction?.call();
  }
}

/// Raised when a second task is started while another task is active.
///
/// Mirrors `App.run_task`: the Python app shows "Please wait until the current task has
/// finished." and does not start the new task.
class TaskBusyException implements Exception {
  const TaskBusyException([
    this.message = 'Please wait until the current task has finished.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Runs work in the current isolate (`run`) or in a worker isolate
/// (`runIsolate`). Callbacks run on the caller isolate.
///
/// Only one task can be active at a time; starting another one throws
/// [TaskBusyException].
class TaskService {
  bool _active = false;

  /// True while a task started by this service is running.
  bool get isBusy => _active;

  /// Generic async task in the current isolate; cancellation is observed
  /// through [TaskProgress].
  TaskHandle<T> run<T>({
    required FutureOr<T> Function(TaskProgress progress) work,
    void Function(T result)? onDone,
    void Function(Object error)? onError,
    void Function(double fraction, String text)? onProgress,
    void Function()? onCancel,
  }) {
    if (_active) throw const TaskBusyException();
    _active = true;
    final task = Task();
    final done = Completer<T>();
    var cancelReported = false;
    void finishActive() => _active = false;
    Future<void>(() async {
      var last = 0.0;
      final started = DateTime.now();
      try {
        final result = await work(
          TaskProgress(task, (frac, text) {
            if (task.cancelled) return;
            final now = DateTime.now();
            if (frac >= 1 ||
                now.difference(started).inMilliseconds / 1000.0 - last > 0.05) {
              last = now.difference(started).inMilliseconds / 1000.0;
              onProgress?.call(frac, text);
            }
          }),
        );
        if (task.cancelled) {
          finishActive();
          if (!cancelReported) {
            cancelReported = true;
            onCancel?.call();
          }
          done.completeError(const CancelledError());
          return;
        }
        finishActive();
        onDone?.call(result);
        if (!done.isCompleted) done.complete(result);
      } on CancelledError catch (e) {
        finishActive();
        if (!cancelReported) {
          cancelReported = true;
          onCancel?.call();
        }
        if (!done.isCompleted) done.completeError(e);
      } catch (e) {
        finishActive();
        if (!task.cancelled) onError?.call(e);
        if (!done.isCompleted) done.completeError(e);
      }
    });
    return TaskHandle(task, done.future);
  }

  /// Runs a known worker operation in a new isolate.
  ///
  /// Supported [op] values: `'libraryPrepare'` and `'slowProgress'`.
  TaskHandle<T> runIsolate<T>({
    required String op,
    Map<String, Object?> args = const {},
    required T Function(Object? value) decode,
    void Function(T result)? onDone,
    void Function(Object error)? onError,
    void Function(double fraction, String text)? onProgress,
    void Function()? onCancel,
  }) {
    if (_active) throw const TaskBusyException();
    _active = true;
    final task = Task();
    final done = Completer<T>();
    ReceivePort? port;
    Isolate? isolate;
    var finished = false;
    var cancelReported = false;

    void cleanup() {
      if (finished) return;
      finished = true;
      _active = false;
      port?.close();
      isolate?.kill(priority: Isolate.immediate);
      isolate = null;
    }

    void cancelNow() {
      if (cancelReported) return;
      cancelReported = true;
      cleanup();
      onCancel?.call();
      if (!done.isCompleted) done.completeError(const CancelledError());
    }

    Future<void>(() async {
      port = ReceivePort();
      try {
        isolate = await Isolate.spawn<List<Object?>>(_workerEntry, [
          port!.sendPort,
          op,
          args,
        ], errorsAreFatal: true);
        if (task.cancelled) {
          cancelNow();
          return;
        }
        await for (final message in port!) {
          if (task.cancelled) continue;
          final m = message as Map<String, Object?>;
          final kind = m['kind'];
          if (kind == 'progress') {
            onProgress?.call(
              (m['frac'] as num?)?.toDouble() ?? 0.0,
              m['text']?.toString() ?? '',
            );
          } else if (kind == 'done') {
            final value = decode(m['value']);
            if (task.cancelled) {
              cancelNow();
              return;
            }
            cleanup();
            onDone?.call(value);
            if (!done.isCompleted) done.complete(value);
            return;
          } else if (kind == 'error') {
            if (task.cancelled) {
              cleanup();
              return;
            }
            final error = _decodeError(m);
            cleanup();
            onError?.call(error);
            if (!done.isCompleted) done.completeError(error);
            return;
          }
        }
        if (!task.cancelled && !done.isCompleted) {
          cleanup();
          final error = StateError('The background task ended unexpectedly.');
          onError?.call(error);
          done.completeError(error);
        }
      } catch (e) {
        cleanup();
        if (!task.cancelled) onError?.call(e);
        if (!done.isCompleted) done.completeError(e);
      }
    });

    return TaskHandle(task, done.future, cancelAction: cancelNow);
  }

  /// Runs [Library.prepare] in a worker isolate with progress and cancel.
  TaskHandle<OpenData> prepareInIsolate({
    required String path,
    String? knownSha,
    int? knownSize,
    double? knownMtime,
    required String cacheDir,
    bool useCache = true,
    void Function(OpenData result)? onDone,
    void Function(Object error)? onError,
    void Function(double fraction, String text)? onProgress,
    void Function()? onCancel,
  }) {
    return runIsolate<OpenData>(
      op: 'libraryPrepare',
      args: {
        'path': path,
        'knownSha': knownSha,
        'knownSize': knownSize,
        'knownMtime': knownMtime,
        'cacheDir': cacheDir,
        'useCache': useCache,
      },
      decode: (value) =>
          OpenData.fromJson((value as Map).cast<String, Object?>()),
      onDone: onDone,
      onError: onError,
      onProgress: onProgress,
      onCancel: onCancel,
    );
  }

  Object _decodeError(Map<String, Object?> m) {
    final type = m['type']?.toString();
    final message = m['message']?.toString() ?? 'Unknown error';
    if (type == 'PdfLoadError') return PdfLoadError(message);
    if (type == 'CancelledError') return const CancelledError();
    if (type == 'ValueError') return ValueError(message);
    if (type == 'DatabaseError') return DatabaseError(message);
    return Exception(message);
  }
}

/// Isolate entry point. Must be a top-level function.
Future<void> _workerEntry(List<Object?> args) async {
  final mainPort = args[0] as SendPort;
  final op = args[1] as String;
  final a = (args[2] as Map).cast<String, Object?>();
  final started = DateTime.now();
  var last = 0.0;

  void sendProgress(double frac, String text) {
    final now = DateTime.now();
    final elapsed = now.difference(started).inMilliseconds / 1000.0;
    if (frac >= 1 || elapsed - last > 0.05) {
      last = elapsed;
      mainPort.send({'kind': 'progress', 'frac': frac, 'text': text});
    }
  }

  try {
    Object? value;
    if (op == 'libraryPrepare') {
      final data = prepareOpenData(
        path: a['path']! as String,
        knownSha: a['knownSha'] as String?,
        knownSize: (a['knownSize'] as num?)?.toInt(),
        knownMtime: (a['knownMtime'] as num?)?.toDouble(),
        cacheDir: a['cacheDir']! as String,
        useCache: a['useCache'] as bool? ?? true,
        progress: sendProgress,
      );
      value = data.toJson();
    } else if (op == 'slowProgress') {
      final steps = (a['steps'] as num?)?.toInt() ?? 10;
      final delayMs = (a['delayMs'] as num?)?.toInt() ?? 20;
      for (var i = 1; i <= steps; i++) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
        sendProgress(i / steps, 'step $i / $steps');
      }
      value = a['result'];
    } else {
      throw ArgumentError('Unknown task operation: $op');
    }
    mainPort.send({'kind': 'done', 'value': value});
  } on PdfLoadError catch (e) {
    mainPort.send({
      'kind': 'error',
      'type': 'PdfLoadError',
      'message': e.message,
    });
  } on CancelledError catch (e) {
    mainPort.send({
      'kind': 'error',
      'type': 'CancelledError',
      'message': e.message,
    });
  } on ValueError catch (e) {
    mainPort.send({
      'kind': 'error',
      'type': 'ValueError',
      'message': e.message,
    });
  } on DatabaseError catch (e) {
    mainPort.send({
      'kind': 'error',
      'type': 'DatabaseError',
      'message': e.message,
    });
  } catch (e) {
    mainPort.send({'kind': 'error', 'type': 'Error', 'message': e.toString()});
  }
}
