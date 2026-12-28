# durable_queue_flutter — Flutter Widgets, App Lifecycle, and Queue Inspector

<p align="center">
  <img src="https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/banners/durable_queue_flutter.webp" alt="durable_queue_flutter: Flutter widgets, app lifecycle and queue inspector for a persistent task queue, by Boffin Coders" width="100%">
</p>

<p align="center">
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml"><img src="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI build status"></a>
  <a href="https://pub.dev/packages/durable_queue_flutter"><img src="https://img.shields.io/pub/v/durable_queue_flutter?color=2563eb" alt="pub.dev version"></a>
  <a href="https://pub.dev/packages/durable_queue_flutter/score"><img src="https://img.shields.io/pub/points/durable_queue_flutter?color=d4a012" alt="pub points"></a>
  <a href="https://pub.dev/packages/durable_queue_flutter/score"><img src="https://img.shields.io/pub/dm/durable_queue_flutter?color=10b981" alt="monthly downloads"></a>
  <a href="https://github.com/boffincoders/durable_queue/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-059669" alt="license: MIT"></a>
  <a href="https://boffincoders.github.io/durable_queue/packages/durable_queue_flutter/"><img src="https://img.shields.io/badge/documentation-website-0ea5e9" alt="documentation"></a>
  <a href="https://pub.dev/packages/durable_queue_flutter/score"><img src="https://img.shields.io/badge/wasm-compatible-654ff0" alt="WASM compatible"></a>
  <a href="https://pub.dev/packages/durable_queue_flutter"><img src="https://img.shields.io/badge/platforms-android%20%7C%20ios%20%7C%20macos%20%7C%20web%20%7C%20windows%20%7C%20linux-0284c7" alt="platforms: android, ios, macos, web, windows, linux"></a>
  <a href="https://boffincoders.com"><img src="https://img.shields.io/badge/made%20by-Boffin%20Coders-d4a012" alt="made by Boffin Coders"></a>
</p>

Flutter integration for [`durable_queue`](https://pub.dev/packages/durable_queue): start the queue with the app, pause it while the app is in the background, and rebuild widgets from stored tasks.

## Install

```yaml
dependencies:
  durable_queue: ^1.2.0
  durable_queue_flutter: ^1.1.3
```

Requires Flutter 3.47 or later, the first with Dart 3.13. Using Riverpod or Bloc? See the recipes for [Riverpod](https://github.com/boffincoders/durable_queue/blob/main/docs/cookbook.md#use-the-queue-with-riverpod) and [Bloc](https://github.com/boffincoders/durable_queue/blob/main/docs/cookbook.md#use-the-queue-with-bloc).

## Start the queue with the app

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final queue = DurableQueue(storage: await openStorage()); // e.g. durable_queue_sqlite
  queue.register<UploadTask>(
    type: 'upload',
    decoder: UploadTask.fromJson,
    handler: upload,
  );

  runApp(DurableQueueScope(queue: queue, child: const MyApp()));
}

// Anywhere below the scope:
final queue = DurableQueueScope.of(context);
await queue.enqueue(UploadTask(path));
```

`DurableQueueScope`:

* starts the queue when it is inserted (startup recovery runs then);
* pauses the queue while the app is hidden or paused, and resumes it when the app is back in the foreground (`pauseInBackground`, default true);
* never resumes a queue that your app paused itself;
* when removed, stops following the lifecycle, and closes the queue if `closeOnDispose` is true.

With `runQueue: false` the scope only provides the queue to the widgets below it and leaves starting and pausing to something else, such as `LeasedQueueRunner` from [`durable_queue_workmanager`](https://pub.dev/packages/durable_queue_workmanager).

Startup errors, such as a failed recovery, go to `onStartError`, or to `FlutterError.reportError` when it is not set.

Without a widget, use `DurableQueueLifecycle.attach(queue)` and `dispose()` it when done.

### Why pause in the background?

Mobile operating systems suspend or kill apps in the background, often within seconds. A task started then can be cut off mid-attempt and, after the next launch, is counted as an interrupted attempt. Pausing stops new tasks from starting while the app is hidden; tasks that already started keep running. Set `pauseInBackground: false` if your tasks are short or your app keeps running in the background.

The queue runs while your app runs. This package does not wake a closed app; [`durable_queue_workmanager`](https://pub.dev/packages/durable_queue_workmanager) runs the queue from background jobs.

## Show task status

```dart
QueueTaskBuilder(
  taskId: uploadId,
  builder: (context, task) => switch (task?.status) {
    null => const Text('…'),
    TaskStatus.completed => const Text('Uploaded'),
    TaskStatus.failed => Text('Failed: ${task!.lastFailure?.error}'),
    final TaskStatus status => Text(status.name),
  },
)

QueueGroupBuilder(
  group: 'album:holiday',
  builder: (context, tasks) {
    final done = tasks.where((t) => t.status == TaskStatus.completed).length;
    return Text('$done of ${tasks.length} uploaded');
  },
)
```

Both rebuild when a task they show changes, including when it is held or released with `queue.hold` and `queue.release`; show `task.held` as paused.

For a progress bar, `QueueProgressBuilder` rebuilds with the progress a task reports (`TaskContext.reportProgress`, or a transfer's progress with `durable_queue_transfer`):

```dart
QueueProgressBuilder(
  taskId: uploadId,
  builder: (context, progress) =>
      LinearProgressIndicator(value: progress?.fraction),
)
```

The progress is null before the task reports any and between attempts. `queue.watchProgress(id)` is the stream behind it. They use the streams `queue.watchTask(id)` and `queue.watchGroup(group, status:)`, which you can also use directly, for example with your own state management. `watchGroup` reloads the group on changes, so keep groups to the size of a screen.

## Inspect the queue

`QueueInspector` is a screen for debugging and support: task counts per status, a list of tasks with their failures, and buttons to retry, cancel, hold, release, or delete them. It updates as the queue changes.

```dart
// For example behind a debug menu or a support screen.
QueueInspector(queue: queue) // or inside a DurableQueueScope: QueueInspector()
```

* Tap a status to list only those tasks, and a task to see its details: keys, times, dependencies, the hand-off reference, and every recorded failure.
* Payloads are hidden, because they can hold personal data. Pass `showPayloads: true` to show them, for example in debug builds only.
* `group: 'photos'` limits it to one group. It follows the system's light or dark mode.
* It uses only `package:flutter/widgets.dart`, so it fits a Material, Cupertino, or custom app. Give it a bounded height, such as a whole page.
* Each update reads the counts and the listed tasks from storage. On a queue with a long history, select a status, and purge finished tasks you no longer need.

While you develop, [`durable_queue_devtools`](https://pub.dev/packages/durable_queue_devtools) shows the same in DevTools, with workflows as a graph, and without adding a screen to the app.

To build your own screen, use `QueueInspectorController`: it holds the counts, the filtered tasks, and the same actions, and notifies its listeners.

## With other durable_queue packages

* [`durable_queue_sqlite`](https://pub.dev/packages/durable_queue_sqlite): storage that survives restarts, on mobile, desktop, and the web.
* [`durable_queue_connectivity`](https://pub.dev/packages/durable_queue_connectivity): network tasks wait while offline and start when connectivity returns.
* [`durable_queue_dio`](https://pub.dev/packages/durable_queue_dio): HTTP retry rules, `Retry-After`, and queued requests.
* [`durable_queue_workmanager`](https://pub.dev/packages/durable_queue_workmanager): run the queue from Workmanager background jobs on Android and iOS.
* [`durable_queue_transfer`](https://pub.dev/packages/durable_queue_transfer): uploads and downloads that keep going after the app is closed.

## Contributing

Issues and pull requests: [github.com/boffincoders/durable_queue](https://github.com/boffincoders/durable_queue). See [CONTRIBUTING.md](https://github.com/boffincoders/durable_queue/blob/main/CONTRIBUTING.md).
