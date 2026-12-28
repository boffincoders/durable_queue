// An app with something to look at in DevTools: uploads that report
// progress, a request that fails, and workflows of several steps.
//
//   dart run --enable-vm-service example/main.dart
//
// Open the DevTools link it prints, then the durable_queue_devtools tab.
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:durable_queue/durable_queue.dart';

Future<void> main() async {
  final random = Random();
  final queue = DurableQueue(
    storage: MemoryQueueStorage(),
    maxConcurrentTasks: 2,
    // The name in the panel, for apps with more than one queue.
    debugLabel: 'photos',
  );
  for (final step in ['upload', 'thumbnails', 'publish']) {
    queue.register<PhotoStep>(
      type: step,
      decoder: PhotoStep.fromJson,
      handler: (task, context) async {
        for (var i = 1; i <= 10; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          context.reportProgress(i / 10);
        }
        if (task.step == 'publish' && random.nextBool()) {
          throw const HttpException('503 Service Unavailable');
        }
      },
    );
  }
  await queue.start();

  for (var album = 1; ; album++) {
    final group = 'album-$album';
    final uploads = [
      for (final photo in ['beach', 'sunset', 'harbor'])
        await queue.enqueue(PhotoStep('upload', photo), group: group),
    ];
    final thumbnails = await queue.enqueue(
      const PhotoStep('thumbnails', 'all'),
      group: group,
      dependsOn: uploads,
    );
    await queue.enqueue(
      const PhotoStep('publish', 'all'),
      group: group,
      dependsOn: [thumbnails],
      retryPolicy: RetryPolicy.fixed(
        maxAttempts: 2,
        delay: const Duration(seconds: 5),
      ),
    );
    stdout.writeln('Queued $group');
    await Future<void>.delayed(const Duration(seconds: 20));
  }
}

final class PhotoStep extends DurableTask {
  const PhotoStep(this.step, this.photo);

  PhotoStep.fromJson(Map<String, dynamic> json)
    : this(json['step'] as String, json['photo'] as String);

  final String step;
  final String photo;

  @override
  String get type => step;

  @override
  Map<String, dynamic> toJson() => {'step': step, 'photo': photo};
}
