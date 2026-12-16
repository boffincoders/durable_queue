## 1.0.4

Documentation only.

* The pub.dev description and topics name this package as persistent Hive
  storage for a Flutter task queue (`task-queue`, `offline-first`,
  `persistence`, `hive`, `retry`).
* README banner, and badges for CI, pub.dev, downloads, the licence, docs,
  and platforms.

## 1.0.3

Documentation only.

* A clearer README title and pub.dev description, saying what the package
  does for an offline-first Flutter app.

## 1.0.2

Documentation only.

* The README says that rate limits start empty after a restart with Hive
  storage, and which storages keep them.

## 1.0.1

* Requires `durable_queue` 1.1.0 or later. Hive storage does not keep queue
  state (`QueueStateStorage`), so rate limits start empty after a restart,
  as before.

## 1.0.0

* First stable release, for `durable_queue` 1.0. No API changes from
  0.1.0; breaking changes now wait for 2.0.

## 0.1.0

* Initial release.
* `HiveQueueStorage`: `QueueStorage` on a `hive_ce` `Box<String>`, one JSON
  entry per task, with an indexed in-memory view for queries.
* `HiveQueueStorage.open` opens the box; `flushEachWrite` (on by default)
  flushes every write to disk.
* Ids longer than Hive's 255-byte key limit are stored under a SHA-256
  hash.
* A failed box write is undone in the view.
* Tested with the shared storage contract on real Hive files, a writer
  process killed with SIGKILL, a write cut off at the end of the file, and
  in a browser (IndexedDB).
