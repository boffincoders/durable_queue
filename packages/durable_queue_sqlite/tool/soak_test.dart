// A soak test with fault injection: keeps a durable_queue busy on a SQLite
// file for minutes while everything that can go wrong does, then checks that
// every accepted task ended the way it should.
//
//   dart run tool/soak_test.dart                       # 1 minute, seed 1
//   dart run tool/soak_test.dart --minutes 10 --seed 42 --concurrency 8
//
// Run it from packages/durable_queue_sqlite. Native platforms only (it kills
// processes).
//
// While a worker process stores new tasks and runs them:
//  * storage calls fail at random (--fault-percent, default 2), half of them
//    before the call and half after it was written, so the queue is told
//    that a write failed although it is in the file; others are slow;
//  * handlers throw at random, and some hang until their timeout;
//  * some tasks fail on every attempt, on purpose;
//  * the process is killed with SIGKILL at random moments and restarted.
// When the time is up, a last worker, with the same faults but no kill,
// runs what is left.
//
// Checks:
//  * no task is lost once enqueue returned its id;
//  * every normal task is completed, and its side effect happened;
//  * every task made to fail is failed after exactly its 3 attempts, and
//    never recorded a side effect;
//  * no step of a chain had its side effect before the step it depends on;
//  * no more handlers ran at once than --concurrency;
//  * nothing is left waiting or running.
// Tasks that ran more than once are counted, not failed: delivery is at
// least once.
//
// The seed fixes the random choices, but not when the operating system runs
// each process, so two runs with one seed are alike, not identical.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_sqlite/durable_queue_sqlite.dart';

Future<void> main(List<String> args) async {
  String option(String name, String fallback) {
    final index = args.indexOf('--$name');
    return index >= 0 && index + 1 < args.length ? args[index + 1] : fallback;
  }

  final settings = _Settings(
    seed: int.parse(option('seed', '1')),
    concurrency: int.parse(option('concurrency', '8')),
    faultPercent: double.parse(option('fault-percent', '2')),
  );
  if (args.contains('--worker')) {
    await _worker(
      option('dir', ''),
      settings,
      finish: args.contains('--finish'),
    );
    exit(0);
  }
  final minutes = double.parse(option('minutes', '1'));
  final passed = await _run(
    Duration(milliseconds: (minutes * 60000).round()),
    settings,
  );
  exit(passed ? 0 : 1);
}

final class _Settings {
  const _Settings({
    required this.seed,
    required this.concurrency,
    required this.faultPercent,
  });

  final int seed;
  final int concurrency;
  final double faultPercent;

  List<String> toArgs(int round) => [
    '--seed',
    '${seed * 100003 + round}',
    '--concurrency',
    '$concurrency',
    '--fault-percent',
    '$faultPercent',
  ];
}

/// Attempts of a task that is made to fail.
const _doomedAttempts = 3;

/// New tasks wait while this many are unfinished.
const _maxBacklog = 500;

Future<bool> _run(Duration duration, _Settings settings) async {
  final random = Random(settings.seed);
  final dir = Directory.systemTemp.createTempSync('dq_soak_');
  stdout.writeln(
    'soak test: ${duration.inSeconds} s, seed ${settings.seed}, '
    'concurrency ${settings.concurrency}, ${settings.faultPercent}% storage '
    'faults, in ${dir.path}',
  );

  Future<Process> start(int round, {bool finish = false}) async {
    final worker = await Process.start(Platform.resolvedExecutable, [
      'run',
      'tool/soak_test.dart',
      '--worker',
      '--dir',
      dir.path,
      ...settings.toArgs(round),
      if (finish) '--finish',
    ]);
    worker.stderr.transform(utf8.decoder).listen(stderr.write);
    return worker;
  }

  final problems = <String>[];
  final watch = Stopwatch()..start();
  var kills = 0;
  while (watch.elapsed < duration) {
    final worker = await start(kills);
    final running = Completer<void>();
    worker.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          if (line == 'running' && !running.isCompleted) running.complete();
        });
    final exited = worker.exitCode;
    await Future.any([running.future, exited])
        .timeout(const Duration(minutes: 2));
    // Kill it at a random moment.
    final code = await exited
        .then<int?>((code) => code)
        .timeout(
          Duration(milliseconds: 200 + random.nextInt(5000)),
          onTimeout: () => null,
        );
    if (code != null) {
      problems.add('worker $kills stopped by itself with exit code $code');
      break;
    }
    worker.kill(ProcessSignal.sigkill);
    await exited;
    kills++;
  }

  if (problems.isEmpty) {
    final worker = await start(kills, finish: true);
    unawaited(worker.stdout.drain<void>());
    final code = await worker.exitCode.timeout(
      const Duration(minutes: 5),
      onTimeout: () {
        worker.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    if (code == -1) problems.add('the last worker did not finish in 5 minutes');
    if (code > 0) problems.add('the last worker exited with code $code');
  }
  watch.stop();

  // Check.
  final storage = SqliteQueueStorage.open('${dir.path}/queue.db');
  final stored = {for (final task in await storage.getAll()) task.id: task};
  await storage.close();
  final accepted = _lines('${dir.path}/accepted.txt');
  final effects = _lines('${dir.path}/effects.txt');
  final runs = <String, int>{};
  final firstAt = <String, int>{};
  for (var i = 0; i < effects.length; i++) {
    runs.update(effects[i], (n) => n + 1, ifAbsent: () => 1);
    firstAt.putIfAbsent(effects[i], () => i);
  }
  final counts = <String, int>{};
  for (final line in _lines('${dir.path}/counts.txt')) {
    final parts = line.split(' ');
    if (parts.length != 2) continue;
    counts.update(
      parts[0],
      (n) => parts[0] == 'mostAtOnce'
          ? max(n, int.parse(parts[1]))
          : n + int.parse(parts[1]),
      ifAbsent: () => int.parse(parts[1]),
    );
  }

  void check(String problem, Iterable<Object> found) {
    if (found.isEmpty) return;
    problems.add('${found.length} $problem, such as ${found.first}');
  }

  bool doomed(StoredTask task) => task.payload['doomed'] == true;
  final tasks = stored.values;
  final normal = tasks.where((t) => !doomed(t));
  check(
    'accepted tasks lost from storage',
    accepted.where((id) => !stored.containsKey(id)),
  );
  check(
    'tasks left unfinished',
    tasks.where((t) => t.status.isActive).map((t) => '${t.id} ${t.status}'),
  );
  check(
    'normal tasks not completed',
    normal
        .where((t) => t.status != TaskStatus.completed)
        .map((t) => '${t.id} ${t.status}'),
  );
  check(
    'completed tasks without their side effect',
    normal
        .where(
          (t) => t.status == TaskStatus.completed && !runs.containsKey(t.id),
        )
        .map((t) => t.id),
  );
  check(
    'tasks made to fail that ended another way',
    tasks
        .where(doomed)
        .where(
          (t) =>
              t.status != TaskStatus.failed ||
              t.attempts != _doomedAttempts ||
              runs.containsKey(t.id),
        )
        .map((t) => '${t.id} ${t.status} after ${t.attempts} attempts'),
  );
  check(
    'chain steps that ran before the step they depend on',
    tasks
        .where(
          (t) => t.dependsOn.any((id) {
            final before = firstAt[id];
            final after = firstAt[t.id];
            return after != null && (before == null || after < before);
          }),
        )
        .map((t) => t.id),
  );
  final mostAtOnce = counts['mostAtOnce'] ?? 0;
  if (mostAtOnce > settings.concurrency) {
    problems.add('$mostAtOnce handlers ran at once');
  }
  // A run in which nothing went wrong proves nothing.
  if (kills == 0) problems.add('no kill landed; raise --minutes');
  if (settings.faultPercent > 0 && (counts['faults'] ?? 0) == 0) {
    problems.add('no storage fault was injected; raise --minutes');
  }

  final repeats = runs.values.where((n) => n > 1).length;
  final summary = {
    'seconds': watch.elapsed.inSeconds,
    'tasks': stored.length,
    'completed': normal.where((t) => t.status == TaskStatus.completed).length,
    'failedOnPurpose': tasks.where(doomed).length,
    'chainSteps': tasks.where((t) => t.dependsOn.isNotEmpty).length,
    'attempts': tasks.fold(0, (sum, t) => sum + t.attempts),
    'kills': kills,
    'storageFaults': counts['faults'] ?? 0,
    'mostHandlersAtOnce': mostAtOnce,
    'tasksRunMoreThanOnce': repeats,
    'seed': settings.seed,
  };
  stdout.writeln('summary: ${jsonEncode(summary)}');
  if (problems.isEmpty) {
    stdout.writeln(
      'PASSED: ${stored.length} tasks, $kills kills and at least '
      '${counts['faults']} storage faults; nothing lost, stuck, or out of '
      'order ($repeats tasks ran again, allowed: at least once).',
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

/// The complete lines of [path]. A kill can cut the last line of a process
/// short; it has no line break, so the next process would continue it.
/// Every line therefore starts with a line break too.
List<String> _lines(String path) {
  final file = File(path);
  if (!file.existsSync()) return const [];
  return [
    for (final line in file.readAsLinesSync())
      if (line.endsWith(';')) line.substring(0, line.length - 1),
  ];
}

void _append(String path, String line) =>
    File(path)
        .writeAsStringSync('\n$line;\n', mode: FileMode.append, flush: true);

Future<void> _worker(
  String dir,
  _Settings settings, {
  required bool finish,
}) async {
  final random = Random(settings.seed);
  final sqlite = SqliteQueueStorage.open('$dir/queue.db');
  final storage = _FaultyStorage(sqlite, random, settings.faultPercent / 100);
  var atOnce = 0;
  var mostAtOnce = 0;
  final queue =
      DurableQueue(
        storage: storage,
        maxConcurrentTasks: settings.concurrency,
        storageRetryDelay: const Duration(milliseconds: 5),
      )..register<_Work>(
        type: _Work.taskType,
        decoder: _Work.fromJson,
        timeout: const Duration(milliseconds: 250),
        handler: (task, context) async {
          atOnce++;
          mostAtOnce = max(mostAtOnce, atOnce);
          try {
            await Future<void>.delayed(
              Duration(milliseconds: random.nextInt(10)),
            );
            if (task.doomed) throw StateError('made to fail');
            final luck = random.nextInt(100);
            if (luck < 5) throw StateError('random failure');
            if (luck == 5) {
              // Hang until the timeout asks the handler to stop.
              await context.whenCancellationRequested;
              return;
            }
            _append('$dir/effects.txt', context.taskId);
          } finally {
            atOnce--;
          }
        },
      );

  void report() {
    _append('$dir/counts.txt', 'faults ${storage.takeFaults()}');
    _append('$dir/counts.txt', 'mostAtOnce $mostAtOnce');
  }

  // A kill loses what happened since the last report, so the totals are
  // lower bounds.
  final reports = Timer.periodic(
    const Duration(milliseconds: 100),
    (_) => report(),
  );

  // Calls from the app report storage errors to the app, which tries again.
  await _untilStored(queue.start);
  stdout.writeln('running');
  await stdout.flush();

  if (finish) {
    // start() above already runs the queue; wait until nothing is left.
    while (true) {
      final waiting = await sqlite.getPending();
      final running = await sqlite.getByStatus(TaskStatus.running, limit: 1);
      if (waiting.isEmpty && running.isEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    reports.cancel();
    report();
    return;
  }

  final normal = RetryPolicy.fixed(
    maxAttempts: 1000,
    delay: const Duration(milliseconds: 5),
  );
  final doomed = RetryPolicy.fixed(
    maxAttempts: _doomedAttempts,
    delay: const Duration(milliseconds: 5),
  );
  while (true) {
    if ((await sqlite.getPending()).length > _maxBacklog) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      continue;
    }
    for (var i = 0; i < 20; i++) {
      final kind = random.nextInt(20);
      final List<String> ids;
      if (kind == 0) {
        ids = [
          await _untilStored(
            () => queue.enqueue(const _Work(doomed: true), retryPolicy: doomed),
          ),
        ];
      } else if (kind < 5) {
        ids = await _untilStored(
          () => queue.enqueueChain(const [
            _Work(),
            _Work(),
            _Work(),
          ], retryPolicy: normal),
        );
      } else {
        ids = [
          await _untilStored(
            () => queue.enqueue(
              const _Work(),
              retryPolicy: normal,
              priority: random.nextInt(3),
            ),
          ),
        ];
      }
      // Only now has the queue promised to keep them.
      for (final id in ids) {
        _append('$dir/accepted.txt', id);
      }
    }
  }
}

/// Calls [action] until it does not report an injected storage fault.
Future<T> _untilStored<T>(Future<T> Function() action) async {
  while (true) {
    try {
      return await action();
    } on _InjectedFault {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

final class _InjectedFault implements Exception {
  const _InjectedFault(this.call, {required this.afterwards});

  final String call;
  final bool afterwards;

  @override
  String toString() =>
      'Injected fault ${afterwards ? 'after' : 'before'} $call';
}

/// Makes a share of the calls to [_inner] fail or take longer.
final class _FaultyStorage implements QueueStorage, QueueStateStorage {
  _FaultyStorage(this._inner, this._random, this._rate);

  final SqliteQueueStorage _inner;
  final Random _random;
  final double _rate;
  var _faults = 0;

  int takeFaults() {
    final faults = _faults;
    _faults = 0;
    return faults;
  }

  Future<T> _call<T>(String name, Future<T> Function() action) async {
    final luck = _random.nextDouble();
    if (luck < _rate / 2) {
      _faults++;
      throw _InjectedFault(name, afterwards: false);
    }
    if (luck > 0.99) {
      await Future<void>.delayed(Duration(milliseconds: _random.nextInt(10)));
    }
    final result = await action();
    if (luck < _rate) {
      _faults++;
      throw _InjectedFault(name, afterwards: true);
    }
    return result;
  }

  @override
  Future<void> save(StoredTask task) => _call('save', () => _inner.save(task));

  @override
  Future<void> update(StoredTask task) =>
      _call('update', () => _inner.update(task));

  @override
  Future<void> delete(String id) => _call('delete', () => _inner.delete(id));

  @override
  Future<StoredTask?> get(String id) => _call('get', () => _inner.get(id));

  @override
  Future<List<StoredTask>> getAll() => _call('getAll', _inner.getAll);

  @override
  Future<List<StoredTask>> getPending() =>
      _call('getPending', _inner.getPending);

  @override
  Future<List<StoredTask>> getByStatus(TaskStatus status, {int? limit}) =>
      _call('getByStatus', () => _inner.getByStatus(status, limit: limit));

  @override
  Future<StoredTask?> getNextReady(DateTime now) =>
      _call('getNextReady', () => _inner.getNextReady(now));

  @override
  Future<DateTime?> getNextWakeAt() =>
      _call('getNextWakeAt', _inner.getNextWakeAt);

  @override
  Future<int> getMaxSequence() =>
      _call('getMaxSequence', _inner.getMaxSequence);

  @override
  Future<StoredTask?> findActiveByDeduplicationKey(String key) => _call(
    'findActiveByDeduplicationKey',
    () => _inner.findActiveByDeduplicationKey(key),
  );

  @override
  Future<List<StoredTask>> getWaitingDependents(String id) =>
      _call('getWaitingDependents', () => _inner.getWaitingDependents(id));

  @override
  Future<List<StoredTask>> getByGroup(String group, {TaskStatus? status}) =>
      _call('getByGroup', () => _inner.getByGroup(group, status: status));

  @override
  Future<String?> readState(String key) =>
      _call('readState', () => _inner.readState(key));

  @override
  Future<void> writeState(String key, String? value) =>
      _call('writeState', () => _inner.writeState(key, value));
}

final class _Work extends DurableTask {
  const _Work({this.doomed = false});

  static const taskType = 'soak_test_work';

  final bool doomed;

  @override
  String get type => taskType;

  @override
  Map<String, dynamic> toJson() => {'doomed': doomed};

  static _Work fromJson(Map<String, dynamic> json) =>
      _Work(doomed: json['doomed'] as bool);
}
