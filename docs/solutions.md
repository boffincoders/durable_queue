# Flutter offline queue: solutions by problem

`durable_queue` is a persistent task queue for Flutter and Dart. Find your problem below: an API call made offline, an upload that was cut off, a form, a sync. Each section names the package that solves it, shows the code, and links a file you can run.

The core stores a task before `enqueue` returns, retries it with backoff, and picks it up again after a crash or a restart. It does not wake a terminated app by itself. Background file transfers use [`durable_queue_transfer`](../packages/durable_queue_transfer/README.md). Work that should run while the app is away uses [`durable_queue_workmanager`](../packages/durable_queue_workmanager/README.md), which runs the same queue inside Workmanager. Tasks run at least once: send the idempotency key so your server can drop a repeat. Details are in [Guarantees](guarantees.md).

| You want | Start here |
| --- | --- |
| [Flutter offline API requests](#flutter-offline-api-requests) | Dio + connectivity gate |
| [Flutter retry failed API calls](#flutter-retry-failed-api-calls) | `RetryPolicy` or Dio retry rules |
| [Flutter Dio retry](#flutter-dio-retry) | `durable_queue_dio` |
| [Flutter background file upload](#flutter-background-file-upload) | `durable_queue_transfer` |
| [Flutter upload retry](#flutter-upload-retry) | transfer, or a task that retries |
| [Flutter offline form submission](#flutter-offline-form-submission) | cookbook: offline form |
| [Flutter offline-first synchronization](#flutter-offline-first-synchronization) | outbox: queue the writes |
| [Flutter offline data sync](#flutter-offline-data-sync) | cookbook: rate-limited sync |
| [Flutter persistent task queue](#flutter-persistent-task-queue) | core + SQLite, drift, or Hive |
| [Flutter job queue](#flutter-job-queue) | core |
| [Flutter background tasks](#flutter-background-tasks) | lifecycle, Workmanager, or a transfer |
| [Flutter WorkManager alternative](#flutter-workmanager-alternative) | Workmanager plus this queue, not a replacement |

Runnable apps and recipes are listed in the [examples index](../examples/README.md).

## Flutter offline API requests

Store the HTTP call as data, wait while the device is offline without spending retry attempts, and send it when a connection returns.

Add [`durable_queue`](../packages/durable_queue/README.md), [`durable_queue_sqlite`](../packages/durable_queue_sqlite/README.md) (or drift, or Hive), [`durable_queue_dio`](../packages/durable_queue_dio/README.md), and [`durable_queue_connectivity`](../packages/durable_queue_connectivity/README.md).

```dart
queue.addGate('network', await ConnectivityGate.create());
queue.registerHttpRequests(
  api,
  requires: {'network'},
  deferOn: const DioRetryRules().deferOn('network'),
);

await queue.enqueue(
  HttpRequestTask(method: 'POST', url: '/messages', body: {'text': 'hi'}),
  idempotencyKey: messageId,
  retryPolicy: RetryPolicy.exponential(
    maxAttempts: 5,
    initialDelay: const Duration(seconds: 2),
  ),
);
```

Set the retry policy: without one, a task gets a single attempt, and one 503 fails it.

The full shape, including a second tap and a restart, is the [offline form recipe](cookbook.md#submit-a-form-now-or-when-back-online). A local server that accepts the request after a restart is [`packages/durable_queue_dio/example`](../packages/durable_queue_dio/example/main.dart).

Waiting is not a retry. Attempts stay unused until the gate opens. A request the operating system should send even after the app is closed is a [`BackgroundRequest`](../packages/durable_queue_transfer/README.md) instead.

## Flutter retry failed API calls

Enqueue the call with a retry policy. The task is already stored, so a restart continues the retries.

```dart
await queue.enqueue(
  HttpRequestTask(method: 'POST', url: '/messages', body: {'text': 'hi'}),
  retryPolicy: RetryPolicy.exponential(
    maxAttempts: 5,
    initialDelay: Duration(seconds: 1),
  ),
);
```

With Dio, [`DioRetryRules`](../packages/durable_queue_dio/README.md) chooses which HTTP failures are worth another try and honours `Retry-After`. A 4xx that will never succeed should fail at once, not after five attempts. A task that needs the network should wait on the connectivity gate instead of burning attempts while the device is offline.

## Flutter Dio retry

[`durable_queue_dio`](../packages/durable_queue_dio/README.md) is the Dio integration: retry rules, `Retry-After`, an idempotency header, cancellation, and [`HttpRequestTask`](../packages/durable_queue_dio/README.md) so a request needs no task class of its own.

```dart
queue.registerHttpRequests(
  Dio(BaseOptions(baseUrl: 'https://api.example.com')),
);
```

Put paths and ids in the task, not access tokens. Read credentials when the handler runs. The package does not replace Dio's interceptors: keep auth and logging on the `Dio` instance you pass in.

## Flutter background file upload

[`durable_queue_transfer`](../packages/durable_queue_transfer/README.md) hands the file to the operating system. On iOS that is a background `URLSession`. On Android it is a WorkManager job or, for a large file on Android 14 and later, a user-initiated data transfer. The queue keeps retries, dependencies, and the record of the task.

The [demo app](../examples/durable_queue_demo/README.md) queues photos, goes to the home screen, and the server still receives every upload. In CI the same app is killed mid-upload on an Android emulator and an iOS simulator.

A user who force-quits the app on iOS cancels in-flight background transfers. The queue sends them again on the next launch. Desktop transfers stop when the app stops. Mobile is the target.

## Flutter upload retry

Two different retries:

* The upload runs in your handler. Throw on a network failure and pass `RetryPolicy.exponential`. The task survives a restart if storage is SQLite, drift, or Hive. See [`example/image_upload.dart`](../packages/durable_queue/example/image_upload.dart). The handler stops when the process does.
* The upload must continue after the app is closed. Use [`durable_queue_transfer`](../packages/durable_queue_transfer/README.md). A failed transfer fails the queue task, and the retry policy starts a new transfer.

Send an idempotency key either way. If the app dies after the server has the file but before the task is marked complete, the upload runs again.

## Flutter offline form submission

The [offline form recipe](cookbook.md#submit-a-form-now-or-when-back-online) ([`offline_form.dart`](../examples/cookbook/lib/offline_form.dart)) stores the answers as an `HttpRequestTask` before `submitFeedback` returns.

* A connectivity gate holds the request while offline and does not use an attempt.
* `deduplicationKey: 'feedback:$formId'` makes a second tap return the same task.
* `idempotencyKey: formId` is sent as `Idempotency-Key`, so the server can drop a repeat after a crash.

The recipe is analysed by CI. Open it on SQLite in the app, and register the HTTP handler before `start`.

## Flutter offline-first synchronization

The queue is the outbox: the write path next to your database. It is not a sync engine, and it does not merge conflicting edits.

Queue each local change. For a record the user may save many times before the network returns, keep only the latest version:

```dart
await queue.enqueue(
  SaveNoteTask(note),
  deduplicationKey: 'note:${note.id}',
  idempotencyKey: 'note:${note.id}:${note.revision}',
  onDuplicate: DuplicatePolicy.replace,
);
```

A save that has not started is replaced in place. A save that is in flight finishes, and the new payload is sent after it. Give each version its own idempotency key, for example the record id and a revision, so a server that honours the key applies the newer body.

Add the connectivity gate so sync waits offline. There is no built-in conflict API. A handler that receives HTTP 409 or 412 decides what to do, and that decision stays in your code.

## Flutter offline data sync

Same outbox, aimed at an API that caps requests or at a hosted backend.

* [Sync with a rate-limited API](cookbook.md#sync-with-a-rate-limited-api) ([`rate_limited_sync.dart`](../examples/cookbook/lib/rate_limited_sync.dart)): a per-host limit the queue remembers across restarts when storage is SQLite or drift.
* [Sync records to Supabase](cookbook.md#sync-records-to-supabase) and [upload to Firebase Storage](cookbook.md#upload-to-firebase-storage), in [`examples/cookbook_stacks`](../examples/cookbook_stacks).

Group the tasks for one account so logout can cancel that group. Tokens stay out of the payload.

## Flutter persistent task queue

A task is durable when the storage is.

| Storage | When |
| --- | --- |
| [`durable_queue_sqlite`](../packages/durable_queue_sqlite/README.md) | Default for a Flutter app. Android, iOS, macOS, Windows, Linux, and the web (`sqlite3.wasm`). |
| [`durable_queue_drift`](../packages/durable_queue_drift/README.md) | The app already has a drift database. The queue uses tables in that database. |
| [`durable_queue_hive`](../packages/durable_queue_hive/README.md) | The app already uses Hive (`hive_ce`). |
| `MemoryQueueStorage` | Tests, or work that may vanish with the process. |

[`durable_queue_encryption`](../packages/durable_queue_encryption/README.md) wraps any of those and encrypts payloads and error messages with AES-256-GCM. Keep the key in the platform secure store.

The [quick start](quickstart.md) is a working offline outbox. Register every task type and call `start` on every launch. Handlers are code. They are not stored.

## Flutter job queue

The core is the job queue: priorities, dependencies, groups, concurrency, rate limits, a scheduled start, and recurring tasks. Any async function can be the handler. You do not need Flutter, Dio, or a database to try it. `MemoryQueueStorage` is enough for a process that can lose its jobs.

```dart
final queue = DurableQueue(
  storage: MemoryQueueStorage(),
  maxConcurrentTasks: 3,
);
```

For jobs that must still be there after a restart, use the persistent storage above. For jobs the OS should run while the app is away, use Workmanager as described below. An in-memory queue with nothing to keep is a smaller library. This one earns its place when a job has to survive.

## Flutter background tasks

"Background" means three different things. Pick the one you mean.

| You mean | Package |
| --- | --- |
| The queue should run while the app is open and pause when the user leaves it | [`durable_queue_flutter`](../packages/durable_queue_flutter/README.md): `DurableQueueScope` starts the queue with the app and pauses it in the background |
| The app is away, and a Workmanager job should drain the queue | [`durable_queue_workmanager`](../packages/durable_queue_workmanager/README.md). Android runs the job at most every 15 minutes, for up to about 10 minutes. iOS decides when, and gives each run about 30 seconds |
| A file or an HTTP request should finish after the app is closed | [`durable_queue_transfer`](../packages/durable_queue_transfer/README.md) |

The [background recipe](cookbook.md#keep-working-in-the-background) wires the Workmanager case. Do not upload a large file inside a Workmanager job: iOS will not give it long enough. Hand that file to the transfer package.

## Flutter WorkManager alternative

This is not a drop-in replacement for [Workmanager](https://pub.dev/packages/workmanager).

Use Workmanager alone when the job is a periodic callback and there is nothing to store.

Use [`durable_queue_workmanager`](../packages/durable_queue_workmanager/README.md) when the work is a queue that also runs while the app is open: offline sync, retries, ordering, a rate limit. The app and the job open the same storage. A lease makes them take turns, so a task is not started twice. Rate limits stored in SQLite still hold inside the job.

The operating system is still in charge. Android may wait longer than 15 minutes on a device that is idle. iOS may wait hours. Work the user is watching belongs in the foreground. The limits are in the [Workmanager package guide](../packages/durable_queue_workmanager/README.md) and the [background recipe](cookbook.md#keep-working-in-the-background).
