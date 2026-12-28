// Started by devtools_service_test.dart with the VM service on: an app with
// one queue and a two-step chain whose second step fails.
import 'dart:async';
import 'dart:io';

import 'package:durable_queue/durable_queue.dart';

Future<void> main() async {
  final queue = DurableQueue(
    storage: MemoryQueueStorage(),
    debugLabel: 'uploads',
  );
  queue.register<_Step>(
    type: 'step',
    decoder: (json) => _Step(json['name'] as String),
    handler: (task, context) async {
      if (task.name == 'bad') throw StateError('no luck');
    },
  );
  // Paused before there is work, so that nothing runs until the test, which
  // is listening by then, resumes the queue.
  await queue.start();
  await queue.pause();
  await queue.enqueueChain(const [_Step('good'), _Step('bad')]);
  stdout.writeln('ready');
  await Future<void>.delayed(const Duration(minutes: 1));
}

final class _Step extends DurableTask {
  const _Step(this.name);

  final String name;

  @override
  String get type => 'step';

  @override
  Map<String, dynamic> toJson() => {'name': name};
}
