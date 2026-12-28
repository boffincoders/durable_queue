@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue/src/observe/devtools_service.dart';
import 'package:test/test.dart';
import 'package:vm_service/vm_service_io.dart';

void main() {
  late DurableQueue queue;
  late String queueId;
  var label = 0;

  /// Calls the service as DevTools does; the reply must survive JSON.
  Future<Map<String, dynamic>> call(
    String method, [
    Map<String, String> parameters = const {},
  ]) async {
    final reply = await DevToolsService.handle(method, {
      'queue': queueId,
      ...parameters,
    });
    return jsonDecode(jsonEncode(reply)) as Map<String, dynamic>;
  }

  List<Map<String, dynamic>> rows(Map<String, dynamic> reply) =>
      (reply['tasks'] as List).cast();

  setUp(() async {
    queueId = '';
    final name = 'queue ${label++}';
    queue = DurableQueue(storage: MemoryQueueStorage(), debugLabel: name)
      ..register<_Job>(
        type: 'job',
        decoder: _Job.fromJson,
        handler: (task, context) async {
          if (task.name == 'bad') throw StateError('no luck');
        },
      );
    final queues = (await call('queues'))['queues'] as List;
    queueId =
        '${queues.cast<Map<String, dynamic>>().singleWhere((q) => q['label'] == name)['id']}';
  });

  tearDown(() => queue.close());

  test('lists open queues with their state', () async {
    Map<String, dynamic> self(Map<String, dynamic> reply) =>
        (reply['queues'] as List).cast<Map<String, dynamic>>().singleWhere(
          (q) => '${q['id']}' == queueId,
          orElse: () => const {},
        );
    var reply = await call('queues');
    expect(reply['protocol'], 1);
    expect(self(reply)['runState'], 'idle');
    expect(self(reply)['maxConcurrentTasks'], 1);
    await queue.start();
    reply = await call('queues');
    expect(self(reply)['runState'], 'running');
    await queue.close();
    expect(self(await call('queues')), isEmpty);
  });

  test('counts every task and lists the newest matches first', () async {
    await queue.enqueue(const _Job('good'), group: 'photos');
    final bad = await queue.enqueue(const _Job('bad'));
    await queue.drain();
    final later = await queue.enqueue(
      const _Job('good'),
      delay: const Duration(hours: 1),
    );

    final all = await call('tasks');
    expect(all['counts'], containsPair('completed', 1));
    expect(all['counts'], containsPair('failed', 1));
    expect(all['counts'], containsPair('pending', 1));
    expect(all['matching'], 3);
    expect(rows(all).first['id'], later);
    // Changing an old task does not move it.
    await queue.retry(bad);
    expect(rows(await call('tasks')).first['id'], later);
    await queue.drain();

    final failed = await call('tasks', {'status': 'failed'});
    expect(rows(failed).single['id'], bad);
    expect(rows(failed).single['error'], contains('no luck'));
    expect(failed['counts'], containsPair('completed', 1));

    expect(rows(await call('tasks', {'status': 'active'})).single['id'], later);
    expect(rows(await call('tasks', {'search': 'PHOTO'})), hasLength(1));
    final limited = await call('tasks', {'limit': '2'});
    expect(rows(limited), hasLength(2));
    expect(limited['matching'], 3);
  });

  test('sends a payload only when asked for it', () async {
    final id = await queue.enqueue(const _Job('secret-name'));
    for (final reply in [
      await call('tasks'),
      await call('task', {'id': id}),
      await call('chain', {'id': id}),
    ]) {
      expect(jsonEncode(reply), isNot(contains('secret-name')));
    }
    final task = (await call('task', {'id': id, 'payload': 'true'}))['task'];
    expect((task as Map)['payload'], {'name': 'secret-name'});
  });

  test('describes one task with its failures', () async {
    final id = await queue.enqueue(
      const _Job('bad'),
      retryPolicy: RetryPolicy.fixed(maxAttempts: 2, delay: Duration.zero),
      deduplicationKey: 'dedup',
    );
    await queue.drain(waitForScheduled: true);
    final task = (await call('task', {'id': id}))['task'] as Map;
    expect(task['status'], 'failed');
    expect(task['attempts'], 2);
    expect(task['maxAttempts'], 2);
    expect(task['deduplicationKey'], 'dedup');
    expect(
      [for (final f in task['failures'] as List) (f as Map)['attempt']],
      [1, 2],
    );
    expect((await call('task', {'id': 'gone'}))['task'], isNull);
  });

  test('finds a whole workflow from any of its tasks', () async {
    final a = await queue.enqueue(const _Job('a'));
    final b = await queue.enqueue(const _Job('b'), dependsOn: [a]);
    final c = await queue.enqueue(const _Job('c'), dependsOn: [a]);
    final d = await queue.enqueue(const _Job('d'), dependsOn: [b, c]);
    await queue.enqueue(const _Job('other'));
    for (final id in [a, b, d]) {
      final reply = await call('chain', {'id': id});
      expect([for (final row in rows(reply)) row['id']], [a, b, c, d]);
      expect(reply['missing'], isEmpty);
      expect(reply['cut'], isFalse);
    }
  });

  test('reports a deleted dependency as missing', () async {
    final a = await queue.enqueue(const _Job('a'));
    final b = await queue.enqueue(const _Job('b'), dependsOn: [a]);
    final c = await queue.enqueue(const _Job('c'), dependsOn: [a]);
    await queue.drain();
    await queue.delete(a);
    final reply = await call('chain', {'id': b});
    expect(reply['missing'], [a]);
    // They still belong together through the deleted task.
    expect([for (final row in rows(reply)) row['id']], [b, c]);
  });

  test('acts on tasks and on the queue', () async {
    final id = await queue.enqueue(const _Job('bad'));
    Future<void> act(String action) =>
        call('act', {'action': action, 'id': id});
    await act('hold');
    expect((await queue.getTask(id))!.held, isTrue);
    await act('release');
    expect((await queue.getTask(id))!.held, isFalse);
    await queue.drain();
    await act('retry');
    expect((await queue.getTask(id))!.status, TaskStatus.pending);
    await act('cancel');
    expect((await queue.getTask(id))!.status, TaskStatus.cancelled);
    await act('delete');
    expect(await queue.getTask(id), isNull);

    await queue.enqueue(const _Job('bad'));
    await queue.start();
    await pumpEventQueue();
    await act('pause');
    expect(queue.runState, QueueRunState.paused);
    expect(
      await call('act', {'action': 'retryFailed'}),
      containsPair('count', 1),
    );
    await act('resume');
    expect(queue.runState, QueueRunState.running);
    // A mistake is the caller's error, not an uncaught one in the app.
    await expectLater(act('resume'), throwsStateError);
    await expectLater(act('explode'), throwsArgumentError);
  });

  test('a closed over queue id is an error', () async {
    await expectLater(
      DevToolsService.handle('tasks', {'queue': '999999'}),
      throwsStateError,
    );
  });

  test('works over a real VM service, activity included', () async {
    final app = await Process.start(Platform.resolvedExecutable, [
      'run',
      '--enable-vm-service=0',
      '--no-serve-devtools',
      'test/support/devtools_app.dart',
    ]);
    addTearDown(() => app.kill(ProcessSignal.sigkill));
    final uri = Completer<Uri>();
    final ready = Completer<void>();
    app.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((
      line,
    ) {
      final match = RegExp(r'listening on (http\S+)').firstMatch(line);
      if (match != null) uri.complete(Uri.parse(match.group(1)!));
      if (line == 'ready') ready.complete();
    });
    unawaited(app.stderr.drain<void>());
    final http = await uri.future;
    await ready.future;
    final service = await vmServiceConnectUri(
      http.replace(scheme: 'ws', path: '${http.path}ws').toString(),
    );
    addTearDown(service.dispose);
    final isolate = (await service.getVM()).isolates!.single.id!;
    Future<Map<String, dynamic>> remote(
      String method, [
      Map<String, String> args = const {},
    ]) async => (await service.callServiceExtension(
      '${DevToolsService.prefix}$method',
      isolateId: isolate,
      args: args,
    )).json!;

    final info = ((await remote('queues'))['queues'] as List).single as Map;
    expect(info['label'], 'uploads');
    final id = {'queue': '${info['id']}'};
    expect((await remote('tasks', id))['counts'], containsPair('pending', 1));

    await service.streamListen('Extension');
    final kinds = <String>[];
    final failed = Completer<void>();
    service.onExtensionEvent.listen((event) {
      if (event.extensionKind != DevToolsService.activityEvent) return;
      for (final entry in event.extensionData!.data['entries'] as List) {
        kinds.add((entry as Map)['kind'] as String);
      }
      if (kinds.contains('failed') && !failed.isCompleted) failed.complete();
    });
    await remote('act', {...id, 'action': 'resume'});
    await failed.future;
    expect(kinds, ['started', 'completed', 'started', 'failed']);
  }, timeout: const Timeout(Duration(minutes: 1)));
}

final class _Job extends DurableTask {
  const _Job(this.name);

  final String name;

  @override
  String get type => 'job';

  @override
  Map<String, dynamic> toJson() => {'name': name};

  static _Job fromJson(Map<String, dynamic> json) =>
      _Job(json['name'] as String);
}
