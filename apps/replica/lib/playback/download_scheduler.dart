import 'dart:async';

import '../core/backend_request.dart';

enum DownloadPriority { playback, prefetch, manual, automatic }

class DownloadScheduler {
  DownloadScheduler({this.maxConcurrent = 3, this.maxBackground = 2});

  final int maxConcurrent;
  final int maxBackground;
  final Map<String, _DownloadTask> _tasks = {};
  int _running = 0;
  int _sequence = 0;
  bool _disposed = false;

  Future<String?> schedule(
    String id,
    DownloadPriority priority,
    Future<String?> Function(BackendRequestToken token) run,
  ) {
    if (_disposed) return Future.value();
    final existing = _tasks[id];
    if (existing != null) {
      promote(id, priority);
      return existing.result.future;
    }
    final task = _DownloadTask(id, priority, _sequence++, run);
    _tasks[id] = task;
    scheduleMicrotask(_drain);
    return task.result.future;
  }

  void promote(
    String id, [
    DownloadPriority priority = DownloadPriority.playback,
  ]) {
    final task = _tasks[id];
    if (task == null || priority.index >= task.priority.index) return;
    task.priority = priority;
    _drain();
  }

  void cancel(String id) {
    final task = _tasks.remove(id);
    if (task == null) return;
    task.token.cancel();
    if (!task.result.isCompleted) task.result.complete();
    _drain();
  }

  void _drain() {
    if (_disposed) return;
    final pending = _tasks.values.where((task) => !task.started).toList()
      ..sort((a, b) {
        final priority = a.priority.index.compareTo(b.priority.index);
        return priority == 0 ? a.sequence.compareTo(b.sequence) : priority;
      });
    for (final task in pending) {
      if (_running >= maxConcurrent) break;
      if (task.priority != DownloadPriority.playback &&
          _running >= maxBackground) {
        continue;
      }
      task.started = true;
      _running++;
      unawaited(_execute(task));
    }
  }

  Future<void> _execute(_DownloadTask task) async {
    try {
      task.token.check();
      final path = await task.run(task.token);
      if (!task.result.isCompleted) {
        task.result.complete(task.token.isCancelled ? null : path);
      }
    } catch (error, stack) {
      if (!task.result.isCompleted) {
        if (error is BackendRequestCancelled) {
          task.result.complete();
        } else {
          task.result.completeError(error, stack);
        }
      }
    } finally {
      _running--;
      if (identical(_tasks[task.id], task)) _tasks.remove(task.id);
      _drain();
    }
  }

  void dispose() {
    _disposed = true;
    for (final id in _tasks.keys.toList()) {
      cancel(id);
    }
  }
}

class _DownloadTask {
  _DownloadTask(this.id, this.priority, this.sequence, this.run);

  final String id;
  DownloadPriority priority;
  final int sequence;
  final Future<String?> Function(BackendRequestToken token) run;
  final token = BackendRequestToken();
  final result = Completer<String?>();
  bool started = false;
}
