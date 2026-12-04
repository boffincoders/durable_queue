// A reproducible crash-recovery test: runs a durable_queue on a SQLite file
// in a separate process, kills that process with SIGKILL at random moments,
// starts it again, and repeats until all work is done. Then it checks what
// the queue promises.
//
//   dart run tool/crash_test.dart                  # 300 tasks, seed 1
//   dart run tool/crash_test.dart --tasks 2000 --seed 42 --concurrency 8
//
// --work-ms is the longest a handler works before its side effect (default
// 40), so kills land while attempts are running.
//
// Run it from packages/durable_queue_sqlite. Native platforms only (it
// kills processes). The same seed gives the same plan of kills.
//
// Each handler first appends its task to a ledger file (the "side effect",
// written and flushed before the handler returns), so a kill between the
// side effect and the queue recording the result shows up as a repeat.
//
// Checks:
//  * nothing is lost: every enqueued task is stored and completed;
//  * no task failed or was cancelled, although every kill interrupts the
//    attempts in flight;
//  * every task's side effect happened at least once;
//  * no step of a chain started before the step it depends on had finished
//    its side effect.
// Repeats are reported, not failed: delivery is at least once.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_sqlite/durable_queue_sqlite.dart';

Future<void> main(List<String> args) async {
  if (args.isNotEmpty && args.first == '--worker') {
    return _worker(args[1], args[2], int.parse(args[3]), int.parse(args[4]));
  }
  String option(String name, String fallback) {
    final index = args.indexOf('--$name');
    return index >= 0 && index + 1 < args.length ? args[index + 1] : fallback;
  }

  final tasks = int.parse(option('tasks', '300'));
  final seed = int.parse(option('seed', '1'));
  final concurrency = int.parse(option('concurrency', '4'));
  final maxRounds = int.parse(option('rounds', '200'));
  final workMs = int.parse(option('work-ms', '40'));
  exit(await _run(tasks, seed, concurrency, maxRounds, workMs) ? 0 : 1);
}

/// Chains have this many steps; the rest of the tasks are independent.
const _chainLength = 3;

Future<bool> _run(
  int total,
  int seed,
  int concurrency,
  int maxRounds,
  int workMs,
) async {
  final random = Random(seed);
  final dir = Directory.systemTemp.createTempSync('dq_crash_');
  final db = '${dir.path}/queue.db';
  final ledger = '${dir.path}/ledger.txt';
  stdout.writeln(
    'crash test: $total tasks, seed $seed, concurrency $concurrency, '
    'in ${dir.path}',
  );

  // Enqueue everything up front, in this process.
  final ids = <String>[];
  final chains = <List<String>>[];
  {
    final storage = SqliteQueueStorage.open(db);
    final queue = _queue(storage, ledger, concurrency, workMs);
    final policy = RetryPolicy.fixed(maxAttempts: 1000, delay: Duration.zero);
    var made = 0;
    while (made < total) {
      if (total - made >= _chainLength && random.nextInt(4) == 0) {
        final chain = await queue.enqueueChain([
          for (var step = 0; step < _chainLength; step++)
            _Work('c${chains.length}s$step'),
        ], retryPolicy: policy);
        chains.add(chain);
        ids.addAll(chain);
        made += _chainLength;
      } else {
        ids.add(await queue.enqueue(_Work('t$made'), retryPolicy: policy));
        made++;
      }
    }
    await queue.close();
    await storage.close();
  }

  // Kill and restart until nothing is left.
  var rounds = 0;
  var kills = 0;
  while (rounds < maxRounds) {
    rounds++;
    final worker = await Process.start(Platform.resolvedExecutable, [
      'run',
      'tool/crash_test.dart',
      '--worker',
      db,
      ledger,
      '$concurrency',
      '$workMs',
    ]);
    final lines = worker.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .asBroadcastStream();
    worker.stderr.transform(utf8.decoder).listen(stderr.write);
    final first = await lines.first.timeout(const Duration(minutes: 2));
    if (first == 'done') {
      await worker.exitCode;
      break;
    }
    // Running: kill it at a random moment.
    final wait = Duration(milliseconds: 20 + random.nextInt(20 * workMs));
    final exited = await worker.exitCode
        .then((_) => true)
        .timeout(wait, onTimeout: () => false);
    if (exited) continue;
    worker.kill(ProcessSignal.sigkill);
    await worker.exitCode;
    kills++;
  }

  // Check.
  final storage = SqliteQueueStorage.open(db);
  final stored = await storage.getAll();
  await storage.close();
  final byId = {for (final task in stored) task.id: task};
  final sideEffects = File(ledger).existsSync()
      ? File(ledger).readAsLinesSync().where((l) => l.isNotEmpty).toList()
      : <String>[];
  final seen = <String, int>{};
  final firstAt = <String, int>{};
  for (var i = 0; i < sideEffects.length; i++) {
    seen.update(sideEffects[i], (n) => n + 1, ifAbsent: () => 1);
    firstAt.putIfAbsent(sideEffects[i], () => i);
  }

  final problems = <String>[];
  final lost = ids.where((id) => !byId.containsKey(id)).toList();
  if (lost.isNotEmpty) problems.add('${lost.length} tasks lost from storage');
  final notDone = stored.where((t) => t.status != TaskStatus.completed);
  if (notDone.isNotEmpty) {
    problems.add(
      '${notDone.length} tasks not completed: '
      '${notDone.take(5).map((t) => '${t.id} ${t.status.name}').toList()}',
    );
  }
  final missing = ids.where((id) => !seen.containsKey(id)).toList();
  if (missing.isNotEmpty) {
    problems.add('${missing.length} tasks never ran their side effect');
  }
  for (final chain in chains) {
    for (var step = 1; step < chain.length; step++) {
      final before = firstAt[chain[step - 1]];
      final after = firstAt[chain[step]];
      if (before != null && after != null && after < before) {
        problems.add('chain step ${chain[step]} ran before ${chain[step - 1]}');
      }
    }
  }
  if (kills == 0) problems.add('no kill landed; raise --tasks or --work-ms');
  if (rounds >= maxRounds && stored.any((t) => t.status.isActive)) {
    problems.add('work not finished after $maxRounds rounds');
  }

  final repeats = seen.values.where((n) => n > 1).length;
  // Every attempt beyond the first was interrupted by a kill.
  final interrupted = stored.fold(0, (sum, t) => sum + t.attempts - 1);
  final summary = {
    'attemptsInterruptedByKills': interrupted,
    'tasks': ids.length,
    'chains': chains.length,
    'rounds': rounds,
    'kills': kills,
    'sideEffects': sideEffects.length,
    'tasksRunMoreThanOnce': repeats,
    'seed': seed,
  };
  stdout.writeln('summary: ${jsonEncode(summary)}');
  if (problems.isEmpty) {
    stdout.writeln(
      'PASSED: ${ids.length} tasks survived $kills kills ($interrupted '
      'attempts interrupted); every task completed and ran at least once '
      '($repeats ran again after a kill, allowed: at least once); chains kept '
      'their order.',
    );
    dir.deleteSync(recursive: true);
    return true;
  }
  for (final problem in problems) {
    stdout.writeln('FAILED: $problem');
  }
  stdout.writeln('Files kept in ${dir.path}');
  return false;
}

Future<void> _worker(
  String db,
  String ledger,
  int concurrency,
  int workMs,
) async {
  final storage = SqliteQueueStorage.open(db);
  final queue = _queue(storage, ledger, concurrency, workMs);
  final pending = (await storage.getAll()).where((t) => t.status.isActive);
  if (pending.isEmpty) {
    stdout.writeln('done');
    await stdout.flush();
    exit(0);
  }
  stdout.writeln('running');
  await stdout.flush();
  await queue.drain();
  stdout.writeln('drained');
  await stdout.flush();
  exit(0);
}

DurableQueue _queue(
  SqliteQueueStorage storage,
  String ledger,
  int n,
  int workMs,
) {
  final random = Random();
  final file = File(ledger);
  return DurableQueue(storage: storage, maxConcurrentTasks: n)..register<_Work>(
    type: _Work.taskType,
    decoder: _Work.fromJson,
    handler: (task, context) async {
      // Some work, then the side effect, then return.
      await Future<void>.delayed(
        Duration(milliseconds: random.nextInt(workMs + 1)),
      );
      file.writeAsStringSync(
        '${context.taskId}\n',
        mode: FileMode.append,
        flush: true,
      );
    },
  );
}

final class _Work extends DurableTask {
  _Work(this.name);

  static const taskType = 'crash_test_work';

  final String name;

  @override
  String get type => taskType;

  @override
  Map<String, dynamic> toJson() => {'name': name};

  static _Work fromJson(Map<String, dynamic> json) =>
      _Work(json['name'] as String);
}
