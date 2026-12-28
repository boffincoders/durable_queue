import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:durable_queue_devtools_panel/src/queue_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service_io.dart';

/// Connects to a separate process the way DevTools does.
void main() {
  test('finds, reads, and follows a queue in another process', () async {
    final flutter = Platform.environment['FLUTTER_ROOT']!;
    final app = await Process.start('$flutter/bin/dart', [
      'run',
      '--enable-vm-service=0',
      '--no-serve-devtools',
      'test/support/devtools_app.dart',
    ], workingDirectory: '../../durable_queue');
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
    // DevTools itself listens too; that must not be an error.
    await service.streamListen('Extension');

    final link = VmServiceLink(service);
    final kinds = <String>[];
    final failed = Completer<void>();
    link.activity.listen((batch) {
      kinds.addAll([for (final entry in batch.entries) entry.kind]);
      if (kinds.contains('failed') && !failed.isCompleted) failed.complete();
    });
    final scan = await link.scan();
    expect(scan.paused, isFalse);
    final queue = scan.queues.single;
    expect(queue.title, 'uploads');
    expect(queue.runState, 'paused');
    final tasks = await link.call(queue, 'tasks');
    expect(tasks['matching'], 2);
    await link.call(queue, 'act', {'action': 'resume'});
    await failed.future;
    expect(kinds, ['started', 'completed', 'started', 'failed']);

    // An error in the app arrives as its own text.
    await expectLater(
      link.call(queue, 'act', {'action': 'resume'}),
      throwsA(
        isA<QueueLinkException>().having(
          (e) => e.message,
          'message',
          contains('Cannot resume'),
        ),
      ),
    );

    // A paused app is reported, not waited for.
    await service.pause(queue.isolateId);
    for (var i = 0; i < 50 && !(await link.scan()).paused; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect((await link.scan()).paused, isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
