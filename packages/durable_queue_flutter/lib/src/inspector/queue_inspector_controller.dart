/// @docImport 'queue_inspector.dart';
library;

import 'dart:async';

import 'package:durable_queue/durable_queue.dart';
import 'package:flutter/foundation.dart';

/// The data behind a [QueueInspector]: task counts per status, a filtered
/// list of tasks, and the actions a person debugging the queue needs.
///
/// It reloads after queue events and hold changes, at most once per
/// [refreshDelay], and notifies its listeners. Use it on its own to build a
/// different screen, or in tests.
///
/// Each reload reads the counts and the tasks of the selected status, so on
/// a queue with a long history select a status rather than [filter] null,
/// and purge finished tasks you no longer need.
class QueueInspectorController extends ChangeNotifier {
  /// Creates a controller for [queue], limited to [group] when given.
  ///
  /// [maxTasks] bounds the list; [refreshDelay] is the shortest time
  /// between two reloads caused by queue activity.
  QueueInspectorController(
    this.queue, {
    this.group,
    TaskStatus? filter,
    this.maxTasks = 200,
    this.refreshDelay = const Duration(milliseconds: 300),
  }) : _filter = filter {
    if (maxTasks < 1) {
      throw ArgumentError.value(maxTasks, 'maxTasks', 'Must be at least 1');
    }
  }

  /// The queue being inspected.
  final DurableQueue queue;

  /// Only tasks in this group, or every task when null.
  final String? group;

  /// The most tasks [tasks] holds.
  final int maxTasks;

  /// The shortest time between two reloads caused by queue activity.
  final Duration refreshDelay;

  Map<TaskStatus, int> _counts = const {};
  List<StoredTask> _tasks = const [];
  int _matching = 0;
  TaskStatus? _filter;
  var _loading = false;
  Object? _error;
  String? _message;
  StreamSubscription<QueueEvent>? _events;
  StreamSubscription<TaskHoldChanged>? _holds;
  Timer? _pending;
  var _reloadAgain = false;
  var _started = false;
  var _disposed = false;

  /// Tasks per status, every status included.
  Map<TaskStatus, int> get counts => _counts;

  /// Tasks with [filter]'s status (every status when null), most recently
  /// changed first, at most [maxTasks].
  List<StoredTask> get tasks => _tasks;

  /// How many tasks match [filter]; more than [tasks] holds when the list
  /// was cut at [maxTasks].
  int get matching => _matching;

  /// The status shown in [tasks], or null for every status.
  TaskStatus? get filter => _filter;

  /// Whether a reload is running.
  bool get loading => _loading;

  /// The error of the last reload, if it failed.
  Object? get error => _error;

  /// The outcome of the last action, for example "Task abc retried".
  String? get message => _message;

  /// Loads the queue and reloads after its events, until [dispose].
  /// Calling it again does nothing.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    _events = queue.events.listen((_) => _schedule());
    _holds = queue.holdChanges.listen((_) => _schedule());
    await refresh();
  }

  /// Shows tasks with [status], or every task when null.
  Future<void> select(TaskStatus? status) async {
    if (status == _filter) return;
    _filter = status;
    _tasks = const [];
    _notify();
    await refresh();
  }

  /// Reloads the counts and the tasks now.
  Future<void> refresh() async {
    if (_disposed) return;
    if (_loading) {
      _reloadAgain = true;
      return;
    }
    _loading = true;
    _notify();
    try {
      do {
        _reloadAgain = false;
        final counts = await queue.counts(group: group);
        final tasks = [...await queue.getTasks(status: _filter, group: group)];
        if (_disposed) return;
        tasks.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        _counts = {
          for (final status in TaskStatus.values) status: 0,
          ...counts,
        };
        _matching = tasks.length;
        _tasks = List.unmodifiable(tasks.take(maxTasks));
        _error = null;
      } while (_reloadAgain && !_disposed);
    } on Object catch (error) {
      _error = error;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Puts a failed or cancelled task back in the queue.
  Future<void> retry(String id) =>
      _act(() => queue.retry(id), 'Task ${_short(id)} queued again');

  /// Puts every failed task back in the queue.
  Future<void> retryFailed() => _act(() async {
    final ids = await queue.retryFailed(group: group);
    return ids.length;
  }, null);

  /// Cancels a task that has not finished.
  Future<void> cancel(String id) => _act(
    () => queue.cancel(id),
    'Cancellation of task ${_short(id)} requested',
  );

  /// Holds a task, so it does not start until released.
  Future<void> hold(String id) =>
      _act(() => queue.hold(id), 'Task ${_short(id)} held');

  /// Releases a held task.
  Future<void> release(String id) =>
      _act(() => queue.release(id), 'Task ${_short(id)} released');

  /// Deletes a finished task.
  Future<void> delete(String id) =>
      _act(() => queue.delete(id), 'Task ${_short(id)} deleted');

  Future<void> _act(Future<Object?> Function() action, String? done) async {
    try {
      final result = await action();
      _message = done ?? 'Retried $result failed task${result == 1 ? '' : 's'}';
    } on Object catch (error) {
      _message = '$error';
    }
    _notify();
    await refresh();
  }

  void _schedule() {
    if (_disposed || _pending != null) return;
    _pending = Timer(refreshDelay, () {
      _pending = null;
      unawaited(refresh());
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String _short(String id) => id.length > 8 ? id.substring(0, 8) : id;

  @override
  void dispose() {
    _disposed = true;
    _pending?.cancel();
    unawaited(_events?.cancel());
    unawaited(_holds?.cancel());
    super.dispose();
  }
}
