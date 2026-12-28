import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import '../events/queue_event.dart';
import '../queue/durable_queue.dart';
import '../task/stored_task.dart';
import '../task/task_failure.dart';
import '../task/task_status.dart';

/// Answers the `durable_queue_devtools` panel over the VM service, in debug
/// and profile builds. Not part of the public API.
///
/// Every reply carries [protocol]. The panel and the app can have different
/// versions: add fields freely, and raise it only when an old panel would
/// misread a reply.
///
/// Payloads are left out unless a request asks for one task's payload.
/// Reading them is no wider than what a debugger attached to the same build
/// can already see.
abstract final class DevToolsService {
  /// The version of the replies.
  static const protocol = 1;

  /// The prefix of the service extension methods.
  static const prefix = 'ext.durable_queue.';

  /// The kind of the VM service event with new queue activity.
  static const activityEvent = 'durable_queue:activity';

  /// The most tasks in one reply.
  static const maxTasks = 500;

  /// How long activity is collected before it is posted.
  static const _activityDelay = Duration(milliseconds: 250);

  /// The most entries in one [activityEvent].
  static const _maxActivity = 100;

  static const _release = bool.fromEnvironment('dart.vm.product');

  static final _queues = <int, WeakReference<DurableQueue>>{};
  static final _watched = <int>{};
  static var _nextId = 1;
  static var _registered = false;

  /// Makes [queue] visible to DevTools. Does nothing in release builds.
  static void add(DurableQueue queue) {
    if (_release) return;
    _queues.removeWhere((_, reference) => reference.target == null);
    _queues[_nextId++] = WeakReference(queue);
    if (_registered) return;
    _registered = true;
    // The root zone, so that requests do not run inside a zone that belongs
    // to the code that created the first queue, such as a test's.
    Zone.root.run(() {
      for (final method in const ['queues', 'tasks', 'task', 'chain', 'act']) {
        developer.registerExtension('$prefix$method', (_, parameters) async {
          try {
            final reply = await handle(method, parameters);
            return developer.ServiceExtensionResponse.result(jsonEncode(reply));
          } on Object catch (error) {
            return developer.ServiceExtensionResponse.error(
              developer.ServiceExtensionResponse.extensionError,
              '$error',
            );
          }
        });
      }
    });
  }

  /// The reply to [method], as JSON.
  static Future<Map<String, Object?>> handle(
    String method,
    Map<String, String> parameters,
  ) async {
    final reply = switch (method) {
      'queues' => _describeQueues(),
      'tasks' => await _tasks(_find(parameters), parameters),
      'task' => await _task(_find(parameters), parameters),
      'chain' => await _chain(_find(parameters), _id(parameters)),
      'act' => await _act(_find(parameters), parameters),
      _ => throw ArgumentError.value(method, 'method', 'Unknown'),
    };
    return {'protocol': protocol, ...reply};
  }

  static DurableQueue _find(Map<String, String> parameters) {
    final queue = _queues[int.tryParse(parameters['queue'] ?? '')]?.target;
    if (queue == null) throw StateError('This queue no longer exists');
    return queue;
  }

  static String _id(Map<String, String> parameters) =>
      parameters['id'] ?? (throw ArgumentError('id is missing'));

  static Map<String, Object?> _describeQueues() {
    final queues = <Map<String, Object?>>[];
    for (final MapEntry(key: id, value: reference) in _queues.entries) {
      final queue = reference.target;
      if (queue == null || queue.isClosed) continue;
      _watch(id, queue);
      queues.add({
        'id': id,
        'label': queue.debugLabel,
        'runState': queue.runState.name,
        'maxConcurrentTasks': queue.maxConcurrentTasks,
      });
    }
    return {'queues': queues};
  }

  /// Posts what [queue] does from now on. Starts only when DevTools first
  /// asks, so an app without the panel open does no extra work.
  static void _watch(int id, DurableQueue queue) {
    if (!_watched.add(id)) return;
    var entries = <Map<String, Object?>>[];
    var dropped = 0;
    Timer? timer;
    void add(Map<String, Object?>? entry) {
      if (entry != null) {
        if (entries.length < _maxActivity) {
          entries.add(entry);
        } else {
          dropped++;
        }
      }
      timer ??= Timer(_activityDelay, () {
        developer.postEvent(activityEvent, {
          'protocol': protocol,
          'queue': id,
          'entries': entries,
          'dropped': dropped,
        });
        entries = [];
        dropped = 0;
        timer = null;
      });
    }

    // The queue closes these streams when it is closed.
    queue.events.listen((event) => add(_describeEvent(event)));
    queue.holdChanges.listen(
      (change) => add({
        'kind': change.held ? 'held' : 'released',
        'taskId': change.taskId,
        'taskType': change.taskType,
        'at': _time(change.occurredAt),
      }),
    );
    // Progress changes what the panel shows, but is not listed.
    queue.progress.listen((_) => add(null));
  }

  static Map<String, Object?> _describeEvent(QueueEvent event) {
    final (kind, detail) = switch (event) {
      TaskEnqueued(replaced: true) => ('replaced', null),
      TaskEnqueued() => ('enqueued', null),
      TaskStarted(:final attempt) => ('started', 'attempt $attempt'),
      TaskRetryScheduled(:final attempt, :final maxAttempts, :final error) => (
        'retryScheduled',
        'attempt $attempt of $maxAttempts: $error',
      ),
      TaskCompleted(:final attempt) => ('completed', 'attempt $attempt'),
      TaskFailed(:final failure) => ('failed', failure.error),
      TaskCancelled() => ('cancelled', null),
      TaskDeferred(:final reason, :final name) => (
        'deferred',
        '${reason.name}: $name',
      ),
    };
    return {
      'kind': kind,
      'taskId': event.taskId,
      'taskType': event.taskType,
      'at': _time(event.occurredAt),
      'detail': detail,
    };
  }

  /// Counts and the newest tasks. The order does not depend on what tasks
  /// do, so that rows stay in place while someone reads them. `status` is a
  /// [TaskStatus] name, `active` for every unfinished task, or missing for
  /// every task; `search` matches ids, types, and groups.
  static Future<Map<String, Object?>> _tasks(
    DurableQueue queue,
    Map<String, String> parameters,
  ) async {
    final status = parameters['status'];
    final search = (parameters['search'] ?? '').trim().toLowerCase();
    final limit = (int.tryParse(parameters['limit'] ?? '') ?? 200).clamp(
      1,
      maxTasks,
    );
    final watch = Stopwatch()..start();
    // One read for the counts and the list.
    final all = await queue.getTasks();
    final counts = {for (final status in TaskStatus.values) status.name: 0};
    final matching = <StoredTask>[];
    for (final task in all) {
      counts[task.status.name] = counts[task.status.name]! + 1;
      if (status == 'active' && !task.status.isActive) continue;
      if (status != null && status != 'active' && task.status.name != status) {
        continue;
      }
      if (search.isNotEmpty &&
          !task.id.toLowerCase().contains(search) &&
          !task.type.toLowerCase().contains(search) &&
          !(task.group ?? '').toLowerCase().contains(search)) {
        continue;
      }
      matching.add(task);
    }
    matching.sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : b.sequence.compareTo(a.sequence);
    });
    return {
      'runState': queue.runState.name,
      'counts': counts,
      'matching': matching.length,
      'tasks': [for (final task in matching.take(limit)) _row(queue, task)],
      // The panel waits longer between reads that take long.
      'readMillis': watch.elapsedMilliseconds,
    };
  }

  static Map<String, Object?> _row(DurableQueue queue, StoredTask task) => {
    'id': task.id,
    'type': task.type,
    'status': task.status.name,
    'attempts': task.attempts,
    'maxAttempts': task.retryPolicy.maxAttempts,
    'group': task.group,
    'priority': task.priority,
    'held': task.held,
    'handedOff': task.handOffReference != null,
    'progress': queue.progressOf(task.id)?.fraction,
    'createdAt': _time(task.createdAt),
    'updatedAt': _time(task.updatedAt),
    'nextAttemptAt': task.held ? null : _time(task.nextAttemptAt),
    'dependsOn': task.dependsOn,
    'error': task.lastFailure?.error,
  };

  static Future<Map<String, Object?>> _task(
    DurableQueue queue,
    Map<String, String> parameters,
  ) async {
    final id = _id(parameters);
    final task = await queue.getTask(id);
    if (task == null) return {'task': null};
    return {
      'task': {
        ..._row(queue, task),
        'deduplicationKey': task.deduplicationKey,
        'idempotencyKey': task.idempotencyKey,
        'expiresAt': _time(task.expiresAt),
        'payloadVersion': task.payloadVersion,
        'cancelRequested': task.cancelRequested,
        'onDependencyFailure': task.onDependencyFailure.name,
        'failures': [
          for (final failure in _failures(task))
            {
              'attempt': failure.attempt,
              'error': failure.error,
              'stackTrace': failure.stackTrace,
              'failedAt': _time(failure.failedAt),
            },
        ],
        if (parameters['payload'] == 'true') 'payload': task.payload,
      },
    };
  }

  static List<TaskFailure> _failures(StoredTask task) =>
      task.failures.isEmpty ? [?task.lastFailure] : task.failures;

  /// Every task connected to [id] through dependencies, in both directions,
  /// at most [maxTasks]. `missing` lists dependencies that were deleted.
  static Future<Map<String, Object?>> _chain(
    DurableQueue queue,
    String id,
  ) async {
    final all = {for (final task in await queue.getTasks()) task.id: task};
    final dependents = <String, List<String>>{};
    for (final task in all.values) {
      for (final dependency in task.dependsOn) {
        (dependents[dependency] ??= []).add(task.id);
      }
    }
    final found = <String>{};
    final missing = <String>{};
    final next = [id];
    var cut = false;
    for (var i = 0; i < next.length; i++) {
      final task = all[next[i]];
      if (task == null) {
        missing.add(next[i]);
      } else if (found.contains(task.id)) {
        continue;
      } else if (found.length == maxTasks) {
        cut = true;
        break;
      } else {
        found.add(task.id);
        next.addAll(task.dependsOn);
      }
      next.addAll(
        (dependents[next[i]] ?? const []).where((id) => !found.contains(id)),
      );
    }
    final tasks = [for (final id in found) all[id]!]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    return {
      'tasks': [for (final task in tasks) _row(queue, task)],
      'missing': [...missing],
      'cut': cut,
    };
  }

  static Future<Map<String, Object?>> _act(
    DurableQueue queue,
    Map<String, String> parameters,
  ) async {
    final action = parameters['action'];
    switch (action) {
      case 'pause':
        await queue.pause();
      case 'resume':
        await queue.resume();
      case 'retryFailed':
        return {'count': (await queue.retryFailed()).length};
      case 'retry':
        await queue.retry(_id(parameters));
      case 'cancel':
        await queue.cancel(_id(parameters));
      case 'hold':
        await queue.hold(_id(parameters));
      case 'release':
        await queue.release(_id(parameters));
      case 'delete':
        await queue.delete(_id(parameters));
      default:
        throw ArgumentError.value(action, 'action', 'Unknown');
    }
    return const {};
  }

  static String? _time(DateTime? time) => time?.toUtc().toIso8601String();
}
