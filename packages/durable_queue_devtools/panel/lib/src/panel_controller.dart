import 'dart:async';

import 'package:flutter/foundation.dart';

import 'model.dart';
import 'queue_link.dart';

/// The state of the panel. Reads again after queue activity, and looks for
/// new queues every [scanEvery].
class PanelController extends ChangeNotifier {
  PanelController(
    this._link, {
    this.scanEvery = const Duration(seconds: 2),
    this.minReadDelay = const Duration(milliseconds: 300),
  });

  /// The most activity kept.
  static const maxActivity = 500;

  /// How many tasks the list asks for. Not more than the app sends.
  static const maxTasks = 500;

  final QueueLink _link;
  final Duration scanEvery;
  final Duration minReadDelay;

  StreamSubscription<ActivityBatch>? _activitySubscription;
  Timer? _scanTimer;
  Timer? _readTimer;
  Timer? _messageTimer;
  var _scanning = false;
  var _reading = false;
  var _readAgain = false;
  var _readMillis = 0;
  var _disposed = false;

  /// Whether the app was asked for its queues at least once.
  bool scanned = false;
  bool paused = false;
  bool newer = false;
  List<QueueRef> queues = const [];
  QueueRef? queue;

  Map<String, int> counts = const {};
  List<TaskRow> tasks = const [];
  int matching = 0;
  bool loaded = false;

  /// A status, `active`, or null for every task.
  String? filter;
  String search = '';

  String? selectedId;
  TaskDetails? details;
  Workflow? workflow;

  /// Whether the payload of the selected task is shown. Off again for the
  /// next task.
  bool payloadShown = false;

  final List<ActivityEntry> activity = [];
  int droppedActivity = 0;

  /// Why the last read failed.
  String? error;

  /// The outcome of the last action, for a few seconds.
  String? message;

  Future<void> start() async {
    _activitySubscription = _link.activity.listen(_onActivity);
    _scanTimer = Timer.periodic(scanEvery, (_) => unawaited(scan()));
    await scan();
  }

  /// Looks for queues, and shows the first one if none is shown.
  Future<void> scan() async {
    if (_scanning || _disposed) return;
    _scanning = true;
    try {
      final result = await _link.scan();
      if (_disposed) return;
      final recovered = paused && !result.paused;
      paused = result.paused;
      newer = result.newer;
      // A paused app cannot list its queues; keep what is on screen.
      if (!result.paused || result.queues.isNotEmpty) {
        final before = queue;
        queues = result.queues;
        queue =
            queues.where((q) => q.isSameQueue(before)).firstOrNull ??
            queues.firstOrNull;
        if (queue == null) {
          _clear();
        } else if (!queue!.isSameQueue(before)) {
          _clear();
          unawaited(read());
        } else if (recovered || error != null) {
          unawaited(read());
        }
      }
      scanned = true;
      if (queue == null) error = null;
      _notify();
    } on Object catch (e) {
      if (_disposed) return;
      scanned = true;
      error = '$e';
      _notify();
    } finally {
      _scanning = false;
    }
  }

  void _clear() {
    counts = const {};
    tasks = const [];
    matching = 0;
    loaded = false;
    activity.clear();
    droppedActivity = 0;
    message = null;
    _deselect();
  }

  void _deselect() {
    selectedId = null;
    details = null;
    workflow = null;
    payloadShown = false;
  }

  Future<void> selectQueue(QueueRef next) async {
    if (next.isSameQueue(queue)) return;
    queue = next;
    _clear();
    _notify();
    await read();
  }

  Future<void> setFilter(String? status) async {
    if (filter == status) return;
    filter = status;
    _notify();
    await read();
  }

  Future<void> setSearch(String text) async {
    if (search == text.trim()) return;
    search = text.trim();
    await read();
  }

  Future<void> selectTask(String? id) async {
    if (id == selectedId) return;
    // Keep the workflow on screen when moving within it.
    final kept = workflow;
    _deselect();
    selectedId = id;
    if (kept != null && kept.tasks.any((task) => task.id == id)) {
      workflow = kept;
    }
    _notify();
    if (id != null) await read();
  }

  Future<void> showPayload(bool shown) async {
    payloadShown = shown;
    if (!shown) {
      // Forget it, not only hide it.
      details = switch (details) {
        final details? => TaskDetails({...details.json}..remove('payload')),
        null => null,
      };
    }
    _notify();
    if (shown) await read();
  }

  /// Reads the list and the selected task now. While a read runs, another
  /// call makes it read once more, so the latest choice always wins.
  Future<void> read() async {
    if (_reading) {
      _readAgain = true;
      return;
    }
    _reading = true;
    _readTimer?.cancel();
    _readTimer = null;
    try {
      do {
        _readAgain = false;
        await _readOnce();
      } while (_readAgain && !_disposed);
    } finally {
      _reading = false;
    }
  }

  Future<void> _readOnce() async {
    final queue = this.queue;
    if (queue == null || _disposed) return;
    final id = selectedId;
    final filter = this.filter;
    final search = this.search;
    final withPayload = payloadShown;
    try {
      final list = await _link.call(queue, 'tasks', {
        'status': ?filter,
        if (search.isNotEmpty) 'search': search,
        'limit': '$maxTasks',
      });
      Map<String, dynamic>? task;
      Workflow? chain;
      if (id != null) {
        final reply = await _link.call(queue, 'task', {
          'id': id,
          if (withPayload) 'payload': 'true',
        });
        task = (reply['task'] as Map?)?.cast();
        if (task != null) {
          chain = Workflow.fromJson(
            await _link.call(queue, 'chain', {'id': id}),
          );
        }
      }
      _readMillis = list['readMillis'] as int? ?? 0;
      // Something else was chosen meanwhile: the next round shows it.
      if (_disposed ||
          !queue.isSameQueue(this.queue) ||
          (filter, search) != (this.filter, this.search)) {
        return;
      }
      counts = (list['counts'] as Map).cast();
      tasks = [
        for (final row in list['tasks'] as List) TaskRow((row as Map).cast()),
      ];
      matching = list['matching'] as int;
      loaded = true;
      if (id != null && id == selectedId && withPayload == payloadShown) {
        if (task == null) {
          _deselect();
          if (message == null) _say('Task ${shortId(id)} is no longer stored');
        } else {
          details = TaskDetails(task);
          workflow = chain;
        }
      }
      error = null;
    } on Object catch (e) {
      if (_disposed || !queue.isSameQueue(this.queue)) return;
      error = '$e';
    }
    _notify();
  }

  void _onActivity(ActivityBatch batch) {
    final queue = this.queue;
    if (queue == null ||
        batch.queueId != queue.id ||
        batch.isolateId != queue.isolateId) {
      return;
    }
    activity.insertAll(0, batch.entries.reversed);
    if (activity.length > maxActivity) {
      activity.removeRange(maxActivity, activity.length);
    }
    droppedActivity += batch.dropped;
    _notify();
    // A queue with a long history takes longer to read. Leave the app most
    // of its time.
    final delay = Duration(milliseconds: _readMillis * 5);
    _readTimer ??= Timer(delay > minReadDelay ? delay : minReadDelay, () {
      _readTimer = null;
      unawaited(read());
    });
  }

  void clearActivity() {
    activity.clear();
    droppedActivity = 0;
    _notify();
  }

  /// Runs [action], on task [id] when it is about one task.
  Future<void> act(String action, {String? id}) async {
    final queue = this.queue;
    if (queue == null) return;
    try {
      final reply = await _link.call(queue, 'act', {
        'action': action,
        'id': ?id,
      });
      final task = id == null ? '' : 'Task ${shortId(id)}';
      _say(switch (action) {
        'pause' => 'Queue paused',
        'resume' => 'Queue resumed',
        'retryFailed' => 'Retried ${reply['count']} failed tasks',
        'retry' => '$task queued again',
        'cancel' => 'Cancellation of ${task.toLowerCase()} requested',
        'hold' => '$task held',
        'release' => '$task released',
        'delete' => '$task deleted',
        _ => 'Done',
      });
    } on Object catch (e) {
      _say('$e');
    }
    _notify();
    await scan();
    await read();
  }

  void _say(String text) {
    message = text;
    _messageTimer?.cancel();
    _messageTimer = Timer(const Duration(seconds: 6), () {
      message = null;
      _notify();
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _scanTimer?.cancel();
    _readTimer?.cancel();
    _messageTimer?.cancel();
    unawaited(_activitySubscription?.cancel());
    super.dispose();
  }
}
