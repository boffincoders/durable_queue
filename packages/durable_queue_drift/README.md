# durable_queue_drift — Drift Database Storage for an Offline Flutter Task Queue

<p align="center">
  <img src="https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/banners/durable_queue_drift.webp" alt="durable_queue_drift: a Flutter task queue stored in your drift database, by Boffin Coders" width="100%">
</p>

<p align="center">
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml"><img src="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI build status"></a>
  <a href="https://pub.dev/packages/durable_queue_drift"><img src="https://img.shields.io/pub/v/durable_queue_drift?color=2563eb" alt="pub.dev version"></a>
  <a href="https://pub.dev/packages/durable_queue_drift/score"><img src="https://img.shields.io/pub/points/durable_queue_drift?color=d4a012" alt="pub points"></a>
  <a href="https://pub.dev/packages/durable_queue_drift/score"><img src="https://img.shields.io/pub/dm/durable_queue_drift?color=10b981" alt="monthly downloads"></a>
  <a href="https://github.com/boffincoders/durable_queue/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-059669" alt="license: MIT"></a>
  <a href="https://boffincoders.github.io/durable_queue/packages/durable_queue_drift/"><img src="https://img.shields.io/badge/documentation-website-0ea5e9" alt="documentation"></a>
  <a href="https://pub.dev/packages/durable_queue_drift/score"><img src="https://img.shields.io/badge/wasm-compatible-654ff0" alt="WASM compatible"></a>
  <a href="https://pub.dev/packages/durable_queue_drift"><img src="https://img.shields.io/badge/platforms-android%20%7C%20ios%20%7C%20macos%20%7C%20web%20%7C%20windows%20%7C%20linux-0284c7" alt="platforms: android, ios, macos, web, windows, linux"></a>
  <a href="https://pub.dev/packages/durable_queue_drift"><img src="https://img.shields.io/badge/storage-drift-7c3aed" alt="storage: drift"></a>
  <a href="https://boffincoders.com"><img src="https://img.shields.io/badge/made%20by-Boffin%20Coders-d4a012" alt="made by Boffin Coders"></a>
</p>

[drift](https://pub.dev/packages/drift) storage for [`durable_queue`](https://pub.dev/packages/durable_queue): queued tasks are kept in your app's own drift database, so they survive app restarts and crashes without a second database file. Use it when your app already uses drift.

## Install

```
dart pub add durable_queue_drift
```

## Use

```dart
import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_drift/durable_queue_drift.dart';

final db = AppDatabase(); // your drift database
final storage = await DriftQueueStorage.open(db);
final queue = DurableQueue(storage: storage);
```

`open` creates the queue's tables in `db` if they are missing. They are created with plain SQL, are not part of your drift schema, and need no migration in your `MigrationStrategy`. Pass `tablePrefix` to rename them, for example to keep two queues in one database. `storage.close()` stops using the database; closing the database stays with your app.

## How it stores tasks

The tables are the same as [`durable_queue_sqlite`](https://pub.dev/packages/durable_queue_sqlite)'s: one row per task with the task's JSON record, next to indexed columns for the fields the queue searches by, and a table of dependency links. Every query the worker runs uses an index, so claiming work and settling dependencies stay fast as the backlog grows. Because the tables are the same, a database written by one package can be opened by the other.

Each write runs in its own drift transaction.

Do not call the queue from inside one of your drift transactions. The queue may be busy with a write that waits for your transaction to finish, while your transaction waits for the queue, and neither would ever finish. So such calls throw a `StateError` at once. Enqueue after the transaction commits:

```dart
await db.transaction(() async {
  await db.into(db.orders).insert(order);
});
await queue.enqueue(UploadOrder(order.id));
```

A crash between the two leaves an order without its task. If that matters, enqueue a task for each unsent order at startup, with the order id as `deduplicationKey`, so an order whose task already exists does not get a second one.

## Durability and platforms

A stored task is as durable as the rest of your drift database: with drift's defaults on native platforms, a committed transaction survives the app being killed. It runs wherever your drift database runs, including the web. It needs drift 2.35.4 or later; versions before 2.35.1 could lose writes made in transactions on the web (IndexedDB), and every queue write runs in one.

## Limits

* Only one `DurableQueue` should use a database and table prefix at a time.
* drift's stream queries (`watch()`) on your own tables are not affected by queue writes, and queue tables do not appear in drift's generated code. Read tasks through the queue (`getTasks`, `watchGroup` from `durable_queue_flutter`).
* If you check your schema with `drift_dev`'s schema validation, the queue tables show up as extra tables.
* A row whose record cannot be read, for example after the file was damaged or edited by hand, does not stop the queue. The queue leaves it out, and when it is next in line the storage sets it aside, so the tasks behind it run; `tasksSetAside` reports its id. `storage.unreadableTaskIds()` lists such rows; delete them with `storage.delete(id)` (`queue.delete` reports them as not found).

## Encryption

Wrap the storage with [`durable_queue_encryption`](https://pub.dev/packages/durable_queue_encryption) to encrypt each task's payload and error messages, or encrypt the whole database with SQLCipher as drift documents.

## Tests

The shared storage contract runs against file and in-memory drift databases. Further tests cover reopening the app, opening the same file with `durable_queue_sqlite`, refusing calls made inside app transactions, table prefixes, newer schema versions, and the query plans of the worker queries.
