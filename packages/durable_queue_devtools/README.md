# durable_queue_devtools — See Your Task Queue in Dart and Flutter DevTools

<p align="center">
  <img src="https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/banners/durable_queue_devtools.webp" alt="durable_queue_devtools: a DevTools extension for a persistent Flutter task queue, by Boffin Coders" width="100%">
</p>

<p align="center">
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml"><img src="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI build status"></a>
  <a href="https://pub.dev/packages/durable_queue_devtools"><img src="https://img.shields.io/pub/v/durable_queue_devtools?color=2563eb" alt="pub.dev version"></a>
  <a href="https://pub.dev/packages/durable_queue_devtools/score"><img src="https://img.shields.io/pub/points/durable_queue_devtools?color=d4a012" alt="pub points"></a>
  <a href="https://pub.dev/packages/durable_queue_devtools/score"><img src="https://img.shields.io/pub/dm/durable_queue_devtools?color=10b981" alt="monthly downloads"></a>
  <a href="https://github.com/boffincoders/durable_queue/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-059669" alt="license: MIT"></a>
  <a href="https://boffincoders.github.io/durable_queue/packages/durable_queue_devtools/"><img src="https://img.shields.io/badge/documentation-website-0ea5e9" alt="documentation"></a>
  <a href="https://boffincoders.com"><img src="https://img.shields.io/badge/made%20by-Boffin%20Coders-d4a012" alt="made by Boffin Coders"></a>
</p>

A [DevTools](https://docs.flutter.dev/tools/devtools) extension for [`durable_queue`](https://pub.dev/packages/durable_queue). It shows the queue of a running app while you debug: what runs, what waits and for what, what failed and why. No code changes.

![The panel in DevTools: tasks with their status on the left, and on the right a workflow of three uploads, a thumbnails step, and a publish step that failed](https://raw.githubusercontent.com/boffincoders/durable_queue/main/packages/durable_queue_devtools/screenshots/workflow.webp)

## Install

```yaml
dependencies:
  durable_queue: ^1.2.0

dev_dependencies:
  durable_queue_devtools: ^1.0.0
```

It needs `durable_queue` 1.2.0 or later. The package holds only the prebuilt panel, so it adds no code to your app and no dependencies besides `durable_queue`.

## Open it

1. Run the app in debug or profile mode.
2. Open DevTools, from your editor or from the link that `flutter run` prints.
3. Choose the **durable_queue_devtools** tab and enable the extension. DevTools asks once per project. With many tabs, it is behind the » button.

## What it shows

* **Tasks**: counts per status, and each task with its status, progress, attempts, and last error. Filter by status, or search by id, type, or group.
* **Details**: times, keys, group, priority, the next attempt, and recorded failures with their stack traces.
* **Workflow**: every task connected to the selected one through [dependencies](https://pub.dev/packages/durable_queue#dependencies-and-chains), as a graph. See which step a workflow stopped at, and what waits for it.
* **Activity**: what the queue does from the moment you open the panel, such as attempts, retries with their errors, and deferrals.

You can also act on the app's queue: pause and resume it, retry one failed task or all of them, and hold, release, cancel, or delete a task. These are real changes to the stored queue.

## More than one queue

The panel lists every open queue of the app, including those in other isolates. Name them to tell them apart:

```dart
final queue = DurableQueue(storage: storage, debugLabel: 'uploads');
```

## Payloads and privacy

Payloads can hold personal data, so they are hidden. The app sends a payload to DevTools only when you press **Show** on that task. Error messages and stack traces are shown as they are recorded.

Release builds have no VM service, so DevTools cannot connect to them, and the code that answers the panel does nothing there.

## Limits

* The list shows the 500 newest matching tasks, and a workflow at most 500. Filter or search for others.
* Each update reads every stored task in the app, after activity and never more than a small part of the time. With a very long history, purge finished tasks you no longer need.
* Changes made by another isolate or process appear at the next update. Press the refresh button to read again now.
* While the app is stopped at a breakpoint it cannot answer; the panel continues when the app does.
* Flutter web apps have not been tested with the panel.

To show the queue inside the app itself, for testers or support, use the [`QueueInspector`](https://pub.dev/packages/durable_queue_flutter#inspect-the-queue) widget in `durable_queue_flutter`.

## Example

[`example/main.dart`](https://github.com/boffincoders/durable_queue/blob/main/packages/durable_queue_devtools/example/main.dart) queues workflows of uploads that report progress and sometimes fail:

```bash
dart run --enable-vm-service example/main.dart
```
