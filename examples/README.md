# Examples

Runnable apps and recipes for the jobs developers search for. The map from each search to a package is the [solutions guide](../docs/solutions.md).

CI analyses the cookbook recipes on every push, against the packages in this repository. The demo app is killed mid-upload on an Android emulator and an iOS simulator by the device-test workflow.

| You want to see | Where | What it shows |
| --- | --- | --- |
| Photos that finish after the app is closed | [`durable_queue_demo`](durable_queue_demo) | A Flutter app and a test server. The same app the kill tests drive. |
| Offline form submission | [`cookbook/lib/offline_form.dart`](cookbook/lib/offline_form.dart) | A Dio request that waits offline, ignores a second tap, and sends an idempotency key. |
| Ordered chat messages | [`cookbook/lib/ordered_chat.dart`](cookbook/lib/ordered_chat.dart) | Messages that stay in order. |
| Upload, then tell the server | [`cookbook/lib/upload_then_notify.dart`](cookbook/lib/upload_then_notify.dart) | A background upload and the request that follows it. |
| Offline data sync | [`cookbook/lib/rate_limited_sync.dart`](cookbook/lib/rate_limited_sync.dart) | Sync that stays under a per-host rate limit. |
| Background tasks | [`cookbook/lib/background_sync.dart`](cookbook/lib/background_sync.dart) | The queue drained from a Workmanager job. |
| Failed work | [`cookbook/lib/failed_tasks.dart`](cookbook/lib/failed_tasks.dart) | Tasks that used their attempts and stayed stored. |
| Progress in the UI | [`cookbook/lib/task_status_ui.dart`](cookbook/lib/task_status_ui.dart) | Widgets rebuilt from stored tasks. |
| Firebase, Supabase, Riverpod, Bloc | [`cookbook_stacks`](cookbook_stacks) | The same queue next to those libraries. |
| A Dio retry across a restart | [`durable_queue_dio/example`](../packages/durable_queue_dio/example/main.dart) | A request stored offline, then sent on the next launch. `dart run example/main.dart` from that package. |
| A retried image upload | [`durable_queue/example/image_upload.dart`](../packages/durable_queue/example/image_upload.dart) | Backoff, and an idempotency key, in the handler. |
| Workmanager | [`durable_queue_workmanager/example`](../packages/durable_queue_workmanager/example/main.dart) | The foreground runner and the background callback. |

Each published package also has an `example/` you can run with `dart run example/main.dart` or `flutter run` from that package.
