## 1.1.3

* The pubspec and README ask for Flutter 3.47 or later. This is what installing
  the package already needed: it requires Dart 3.13, which Flutter first
  included in 3.47.0. The old minimum, 3.13, could not be installed. CI now also
  tests with Flutter 3.47.0.
* The README links to the Riverpod and Bloc recipes.

## 1.1.2

Documentation only.

* The pub.dev description and topics name the Flutter lifecycle and
  background-task integration (`task-queue`, `offline-first`,
  `background-tasks`, `lifecycle`, `retry`).
* README banner, and badges for CI, pub.dev, downloads, the licence, docs,
  and platforms.

## 1.1.1

Documentation only.

* A clearer README title and pub.dev description, saying what the package
  does for an offline-first Flutter app.

## 1.1.0

* `QueueInspector`: a screen for debugging and support. Task counts per
  status, a filterable list of tasks with their failures, and buttons to
  retry, cancel, hold, release, delete, and retry every failed task. It
  updates as the queue changes, hides payloads unless `showPayloads` is
  true, follows light and dark mode, and uses only `package:flutter/widgets.dart`.
* `QueueInspectorController`: the counts, tasks, and actions behind it, for
  building another screen.

## 1.0.2

* Fix: with `closeOnDispose: true`, changing `pauseInBackground` or
  `runQueue` on a `DurableQueueScope` closed the queue it still used.
* Fix: `QueueTaskBuilder`, `QueueProgressBuilder`, and `QueueGroupBuilder`
  showed the previous task's or group's data for a moment after their
  `taskId` or `group` changed.

## 1.0.1

* Requires `durable_queue` 1.1.0 or later. No other changes.

## 1.0.0

* First stable release, for `durable_queue` 1.0. No API changes from
  0.1.3; breaking changes now wait for 2.0.

## 0.1.3

* `QueueProgressBuilder` and `watchProgress(id)`: rebuild with the progress
  a task reports.
* Requires `durable_queue` 0.5.12 or later.

## 0.1.2

* `watchTask`, `watchGroup`, `QueueTaskBuilder`, and `QueueGroupBuilder` also
  update when a task is held or released (`DurableQueue.holdChanges`).
* Requires `durable_queue` 0.5.9 or later.

## 0.1.1

* `DurableQueueScope(runQueue: false)`: the scope only provides the queue
  and does not start, pause, or resume it. Use it when something else runs
  the queue, such as `LeasedQueueRunner` from `durable_queue_workmanager`.

## 0.1.0

* Initial release.
* `DurableQueueScope`: provides a `DurableQueue` to a widget subtree
  (`DurableQueueScope.of(context)`), starts it, pauses it while the app is
  hidden or paused, and resumes it in the foreground. A pause made by the app
  is never undone. Optional `closeOnDispose` and `onStartError`.
* `DurableQueueLifecycle.attach(queue)`: the same lifecycle handling without a
  widget.
* `QueueLifecycleController`: the platform-independent rules, driven by
  `AppVisibility`.
* `queue.watchTask(id)` and `queue.watchGroup(group, status:)`: streams of
  stored tasks that update on queue events.
* `QueueTaskBuilder` and `QueueGroupBuilder`: widgets built on those streams.
* Requires `durable_queue` 0.5.0 or later and Flutter 3.13 or later.
