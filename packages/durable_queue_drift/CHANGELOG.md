## 1.2.3

Documentation only.

* The README gives the drift version the package requires, 2.35.4 or later.

## 1.2.2

Documentation only.

* The pub.dev description and topics name this package as drift storage
  for a persistent Flutter task queue (`task-queue`, `offline-first`,
  `persistence`, `drift`, `retry`).
* README banner, and badges for CI, pub.dev, downloads, the licence, docs,
  and platforms.

## 1.2.1

Documentation only.

* A clearer README title and pub.dev description, saying what the package
  does for an offline-first Flutter app.

## 1.2.0

* A row whose record cannot be read no longer stops the queue: `get`
  returns null for it, the lists skip it, and `getNextReady` sets it
  aside. `unreadableTaskIds()` lists such rows and `tasksSetAside` reports
  each one set aside.

## 1.1.0

* Keeps queue state next to the tasks (`QueueStateStorage`), so rate
  limits still hold after a restart. The values live in the existing
  metadata table; the schema is unchanged.
* Requires `durable_queue` 1.1.0 or later.

## 1.0.0

* First stable release, for `durable_queue` 1.0. No API changes from
  0.1.0; breaking changes now wait for 2.0.

## 0.1.0

* Initial release.
* `DriftQueueStorage.open(database, tablePrefix:)`: a `QueueStorage` that
  keeps tasks in tables inside an app's drift database. Each write runs in
  its own drift transaction. Calls made inside a drift transaction of the
  app are refused with a `StateError` instead of risking a deadlock.
* Uses the same tables as `durable_queue_sqlite`.
* Requires drift 2.35.1 or later. Earlier versions could lose writes made
  in transactions on the web (IndexedDB), and every queue write is one.
