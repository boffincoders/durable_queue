@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_sqlite/durable_queue_sqlite.dart';
import 'package:test/test.dart';

/// A task whose handler appends its id to a ledger file: the side effect
/// whose count shows whether a task ran once, twice, or not at all.
final class _Work extends DurableTask {
  _Work(this.n);

  final int n;

  @override
  String get type => 'work';

  @override
  Map<String, dynamic> toJson() => {'n': n};
}

DurableQueue _queue(QueueStorage storage, String ledger) {
  final file = File(ledger);
  return DurableQueue(storage: storage, maxConcurrentTasks: 4)..register<_Work>(
    type: 'work',
    decoder: (json) => _Work(json['n'] as int),
    handler: (task, context) async {
      await Future<void>.delayed(Duration(milliseconds: task.n % 3));
      file.writeAsStringSync(
        '${context.taskId}\n',
        mode: FileMode.append,
        flush: true,
      );
    },
  );
}

/// Enqueues [count] tasks through its own connection. Top level, so the
/// isolate captures only its arguments.
Future<void> _enqueueFromAnotherIsolate(String db, String ledger, int count) =>
    Isolate.run(() async {
      final storage = SqliteQueueStorage.open(db);
      final queue = _queue(storage, ledger);
      for (var i = 0; i < count; i++) {
        await queue.enqueue(_Work(i));
      }
      await queue.close();
      await storage.close();
    });

/// Runs the queue in turns with other runners until no work is left: takes
/// the lease, drains for a moment, gives the lease back. Returns how many
/// turns it took.
Future<int> _runnerIsolate(String db, String ledger) => Isolate.run(() async {
  final lease = SqliteQueueLease.open(db, ttl: const Duration(seconds: 30));
  var turns = 0;
  final deadline = DateTime.now().add(const Duration(minutes: 2));
  while (DateTime.now().isBefore(deadline)) {
    if (!await lease.tryAcquire()) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      continue;
    }
    turns++;
    final storage = SqliteQueueStorage.open(db);
    final queue = _queue(storage, ledger);
    await queue.drain(timeLimit: const Duration(milliseconds: 150));
    final left = (await storage.getAll()).where((t) => t.status.isActive);
    await queue.close();
    await storage.close();
    await lease.release();
    if (left.isEmpty) break;
    // Let the other runner have a turn.
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  lease.close();
  return turns;
});

void main() {
  late Directory dir;
  late String db;
  late String ledger;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('dq_isolates_');
    db = '${dir.path}/queue.db';
    ledger = '${dir.path}/ledger.txt';
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Map<String, int> sideEffects() {
    final counts = <String, int>{};
    if (!File(ledger).existsSync()) return counts;
    for (final id in File(ledger).readAsLinesSync()) {
      if (id.isEmpty) continue;
      counts.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  test(
    'another isolate enqueues while this one drains: none lost or doubled',
    () async {
      final storage = SqliteQueueStorage.open(db);
      final queue = _queue(storage, ledger);
      // Two connections write the same file at the same time.
      var enqueued = false;
      final writer = _enqueueFromAnotherIsolate(
        db,
        ledger,
        300,
      ).whenComplete(() => enqueued = true);
      final deadline = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(deadline)) {
        await queue.drain();
        if (enqueued && sideEffects().length == 300) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await writer;

      final tasks = await storage.getAll();
      expect(tasks, hasLength(300));
      expect(tasks.where((t) => t.status != TaskStatus.completed), isEmpty);
      final counts = sideEffects();
      expect(counts.length, 300);
      expect(counts.values.every((n) => n == 1), isTrue);
      await queue.close();
      await storage.close();
    },
  );

  test('two isolates taking turns with the lease run each task once', () async {
    await _enqueueFromAnotherIsolate(db, ledger, 400);

    final turns = await Future.wait([
      _runnerIsolate(db, ledger),
      _runnerIsolate(db, ledger),
    ]);
    expect(turns.every((n) => n > 0), isTrue, reason: 'both ran: $turns');

    final storage = SqliteQueueStorage.open(db);
    final tasks = await storage.getAll();
    await storage.close();
    expect(tasks, hasLength(400));
    expect(tasks.where((t) => t.status != TaskStatus.completed), isEmpty);
    final counts = sideEffects();
    expect(counts.length, 400);
    final twice = counts.entries.where((e) => e.value != 1).toList();
    expect(twice, isEmpty, reason: 'ran more than once: $twice');
  });
}
