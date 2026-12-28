import 'dart:async';
import 'dart:convert';

import 'package:durable_queue/durable_queue.dart';
// The app side of the panel, so that these tests cover both ends.
// ignore: implementation_imports
import 'package:durable_queue/src/observe/devtools_service.dart';
import 'package:durable_queue_devtools_panel/src/model.dart';
import 'package:durable_queue_devtools_panel/src/queue_link.dart';

/// Talks to queues in this process, without a VM service.
final class LocalLink implements QueueLink {
  final activityController = StreamController<ActivityBatch>.broadcast();
  final calls = <String>[];
  bool paused = false;
  bool newer = false;
  Object? failure;

  /// Delays the replies, to test answers that arrive late.
  Future<void> Function(String method, Map<String, String> arguments)? before;

  @override
  Stream<ActivityBatch> get activity => activityController.stream;

  @override
  Future<QueueScan> scan() async {
    if (failure case final failure?) throw failure;
    if (paused || newer) return QueueScan([], paused: paused, newer: newer);
    final reply = _json(await DevToolsService.handle('queues', const {}));
    return QueueScan([
      for (final queue in reply['queues'] as List)
        QueueRef.fromJson(
          (queue as Map).cast(),
          isolateId: 'isolates/1',
          isolateName: 'main',
        ),
    ]);
  }

  @override
  Future<Map<String, dynamic>> call(
    QueueRef queue,
    String method, [
    Map<String, String> arguments = const {},
  ]) async {
    calls.add(method);
    await before?.call(method, arguments);
    if (failure case final failure?) throw failure;
    return _json(
      await DevToolsService.handle(method, {
        'queue': '${queue.id}',
        ...arguments,
      }),
    );
  }

  Map<String, dynamic> _json(Map<String, Object?> reply) =>
      jsonDecode(jsonEncode(reply)) as Map<String, dynamic>;
}

DurableQueue openQueue([String label = 'uploads']) =>
    DurableQueue(storage: MemoryQueueStorage(), debugLabel: label)
      ..register<Job>(
        type: 'job',
        decoder: (json) => Job(json['name'] as String),
        handler: (task, context) async {
          if (task.name == 'bad') throw StateError('no luck');
        },
      );

final class Job extends DurableTask {
  const Job(this.name);

  final String name;

  @override
  String get type => 'job';

  @override
  Map<String, dynamic> toJson() => {'name': name};
}
