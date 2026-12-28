## 1.2.0

* New: the queue can be inspected with `durable_queue_devtools`, a DevTools
  extension that shows tasks, failures, and workflows of a running app. In
  debug and profile builds, the queue answers it over the VM service. Release
  builds do nothing.
* New: `DurableQueue(debugLabel: ...)` names a queue in that panel.

## 1.1.4

Documentation only.

* The README links to the new compatibility page, to the soak test, and to the
  Riverpod and Bloc recipes.

## 1.1.3

* Fix: `drain()` could wait forever, or until its time limit, when another
  isolate or process stored a task in the same storage just as the queue
  ran out of work. It now runs that task, and with `waitForScheduled` waits
  for a scheduled one.
* The pub.dev description, topics, and the start of the README name the
  jobs it does: offline API requests, retries of failed
  calls, background uploads, offline form submission, and offline-first
  sync. Topics are `task-queue`, `offline-first`, `background-tasks`,
  `retry`, and `persistence`.
* README banner, and badges for CI, the device tests, measured test
  coverage, the pub.dev version, points and downloads, the licence, docs,
  WebAssembly, platforms, and storages. CI compiles the core with
  `dart compile wasm`.
* Library docs name the same jobs, so pub.dev API search can match them.
* A solutions guide says which package solves which problem, with code and
  a runnable example.

## 1.1.2

Documentation only.

* New positioning: a durable task orchestration and execution framework
  for Dart and Flutter, designed for offline-first and production-grade
  applications. README title, pub.dev description, and topics (`workflow`
  replaces `persistence`) say so.

## 1.1.1

* Fix: `onDuplicate: DuplicatePolicy.replace` now gives the replaced task
  the idempotency key of the new `enqueue` call (or none). Before, it kept
  the old key: a task waiting to retry, whose first attempt had reached the
  server, sent the new payload under the old key, and a server that honours
  idempotency keys answered with the first result and never applied the
  newer version. Give each version its own key, for example the record id
  and a revision number; the README shows how.
* Fix: calling `stop()` while `drain()` ran left the drain waiting forever
  when it had no time limit, and until the limit otherwise. The drain now
  ends once running handlers finish, with `DrainStopReason.idle`.

## 1.1.0

* `enqueue(onDuplicate: DuplicatePolicy.replace)`: the latest version wins.
  When an active task holds the deduplication key, the new payload is run
  instead of being dropped:
  * a task that has not started gets the new payload and keeps its id,
    place in line, attempts, start time, and other settings;
  * a running task finishes with the old payload, and a task with the new
    payload is stored to run after it, whatever its outcome. Later calls
    replace the payload of that waiting task.

  `enqueue` returns the id of the task that will run the new payload. The
  default, `DuplicatePolicy.keep`, is the behaviour of 1.0.
* `TaskEnqueued.replaced`: true when the event reports a replaced payload
  rather than a new task. `QueueMetrics` does not count those as enqueued,
  and `QueueLogger` logs them as replaced. Code that counts `TaskEnqueued`
  events itself should check this field.
* Rate limits survive a restart. A storage that implements the new
  optional `QueueStateStorage` interface (memory, `durable_queue_sqlite`,
  `durable_queue_drift`, and `durable_queue_encryption` over them) keeps
  each limit's state and the slots reserved for deferred tasks, so the app
  after a restart, or a background job, does not start with empty limits.
  A limit whose `count` or `per` changed starts empty.
* `QueueLease` moved here from `durable_queue_workmanager`, which still
  exports it, so that storages such as `durable_queue_sqlite` can
  implement it.
* The engine is split into smaller files. No behaviour changes.

## 1.0.1

Documentation only.

* The README is arranged for learning in three parts: the basics every app
  needs, offline-first apps, and advanced features. A short list of
  features per part, a table of which packages to add for what, "Less code
  for common tasks" (HTTP requests without task classes, reusing existing
  JSON models), and three things to know before shipping.
* New section "One queue at a time: the app and background jobs": one
  queue runs a storage at a time, and `durable_queue_workmanager`'s lease
  lets the app and a background job take turns. Also a row in the
  comparison table.

## 1.0.0

The first stable release. From here on, breaking changes wait for 2.0:
the API, the `QueueStorage` methods, the stored record format, the set of
`QueueEvent` types, and the `RetryPolicy` types stay as they are in 1.x.

Breaking changes from 0.5.13:

* `FakeQueueClock` is no longer exported by `package:durable_queue/durable_queue.dart`.
  Tests import `package:durable_queue/testing.dart`.
* `DurableQueue(failureHistory:)` defaults to 5: each task keeps its last
  five failures in `StoredTask.failures`. Pass `failureHistory: 0` for the
  0.x behaviour. With `durable_queue_encryption`, use 1.0.0, which
  encrypts the history.
* `TaskTypeMetrics` fields are read-only.
* `DurableQueue.newerVersionRecheck` is removed.

Stored tasks from every 0.x release load unchanged.

## 0.5.13

Preparation for 1.0. No breaking changes; the items marked "1.0" change
in that release.

* New library `package:durable_queue/testing.dart` with `FakeQueueClock`.
  1.0: the main library stops exporting `FakeQueueClock`; tests then add
  this import. Until then the main import is enough.
* `TaskTypeMetrics` fields are read through getters. Their setters are
  deprecated and removed in 1.0; the numbers come from `QueueMetrics`.
* `DurableQueue.newerVersionRecheck` is deprecated and removed in 1.0.
* 1.0: `DurableQueue(failureHistory:)` will default to 5 instead of 0. With
  `durable_queue_encryption`, use 0.1.2 or later, which encrypts the
  history. Pass `failureHistory: 0` to keep today's behaviour.
* Stability promises for 1.x, in the docs: the `QueueStorage` methods
  (STORAGE.md), the set of `QueueEvent` types, and the `RetryPolicy` types
  change only in a major version.

## 0.5.12

New features, no breaking changes.

* Progress: `TaskContext.reportProgress(fraction)` in a handler, and
  `DurableQueue.reportProgress(id, fraction)` for outside work. Read it with
  `progressOf(id)` or the `progress` stream (`TaskProgress`). Kept in memory
  only, cleared when an attempt ends.
* `register(maxConcurrent:)`: at most that many handlers of a type run at
  once; other types run meanwhile. Handed-off tasks do not take a slot.
* `enqueueAll(tasks, ...)`: stores many independent tasks with shared
  options in one operation.
* pubspec and README: the description says what the package is, a durable
  task queue for Flutter and Dart.

## 0.5.11

New features, no breaking changes. Storage adapters must persist the new
`StoredTask.payloadVersion` and `StoredTask.failures` fields (see
STORAGE.md); adapters that store the `toJson` record, like
`durable_queue_sqlite`, `durable_queue_drift`, and `durable_queue_hive`,
need no change.

* Task versions: `register(version:, migrate:)`. Each task records the
  version it was enqueued with (`StoredTask.payloadVersion`); an older
  task's payload goes through `migrate` before the decoder. A migration
  that throws fails the task at once. A task stored by a newer app version
  waits, without using attempts, until an app that knows that version runs
  it (`TaskVersionException`).
* Failure history: `DurableQueue(failureHistory:)` keeps up to that many
  failures per task in `StoredTask.failures`. Off by default.
* README: the dead-letter queue, with examples.

## 0.5.10

New features, no breaking changes.

* `schedule(name, every:, task:)` and `unschedule(name)`: recurring tasks.
  One occurrence is stored at a time; the next is stored when it finishes.
  Missed slots run once, not repeatedly. Each occurrence has an idempotency
  key naming its slot. `schedules` lists the names.
* `QueueMetrics`: counts, success rate, and run and wait times, in total and
  per task type, collected from the event stream. `snapshot().toJson()` for
  analytics.
* `QueueLogger`: one log record per event, hold change, and storage error,
  with a level and `minLevel` filter.
* `QueueStorageCallGuard`: a storage can refuse a call before the queue
  waits for other work. `durable_queue_drift` uses it to refuse calls made
  inside a drift transaction, which could otherwise wait forever.
* `clock`: the queue's clock.

## 0.5.9

New features, no breaking changes. Storage adapters must persist the new
`StoredTask.held` and `StoredTask.releaseAt` fields (see STORAGE.md);
adapters that store the `toJson` record, like `durable_queue_sqlite` and
`durable_queue_hive`, need no change.

* `hold(id)` and `release(id)`: pause and resume one task.
  * A task that has not started does not start while held; its start or
    retry time is kept.
  * A running task is asked to stop; it goes back to the queue held, and the
    interrupted attempt does not count.
  * A handed-off task stays running, and the outside work is told to pause.
* `holdChanges`: a stream of `TaskHoldChanged`, reported when a task is held,
  released, or stops running because of a hold. It is separate from
  `events`, so switches over `QueueEvent` are unaffected.
* `StoredTask.held`, `StoredTask.releaseAt`, and
  `StoredTask.heldNextAttemptAt`.
* A running task that was held when the app stopped comes back held on the
  next `start`, without counting the attempt.

## 0.5.8

New features, no breaking changes. Storage adapters must persist the new
`StoredTask.expiresAt` field (see STORAGE.md); adapters that store the
`toJson` record, like `durable_queue_sqlite` and `durable_queue_hive`, need
no change.

* `register(timeout:)`: an attempt that runs longer fails with
  `TaskTimeoutException`, and the retry rules decide what happens next.
  `context.whenCancellationRequested` completes at the timeout, so handlers
  that listen for it stop their work. Hand-off time does not count.
* `enqueue(expiresAt:, expiresAfter:)` and the same on `enqueueChain`: a task
  that has not started by then is cancelled, with a `TaskExpiredException`
  as its `lastFailure`. `retry` clears an expiry that has passed.
* `counts({group})`: the number of tasks in each status.
* `waitFor(id, {timeout})`: waits until a task is completed, failed, or
  cancelled and returns its record.
* pubspec: screenshots for pub.dev.

## 0.5.7

Documentation only; no code changes.

* README: links to the 10-minute explainer and the documentation site.
* pubspec: `documentation` points to the documentation site, and the description matches the README.

## 0.5.6

Documentation only; no code changes.

* README: `durable_queue_hive`.
* README: links to the benchmarks.

## 0.5.5

Documentation only; no code changes.

* README: links to the guarantees page, the cookbook, and the demo app.
* README: a demo GIF and links to demo videos on real phones.
* README and STORAGE.md: `durable_queue_encryption` for encryption at rest, and the security policy.

## 0.5.4

New features, no breaking changes. Storage adapters and packages built for
0.5.0 keep working; adapters must persist the new `StoredTask` field (see
STORAGE.md).

* Hand-off for work that finishes outside the queue, such as an upload run
  by the operating system: `TaskContext.handOff(reference)` keeps the task
  running after its handler returns, without a concurrency slot and across
  restarts, until `completeHandOff(id, reference:)` or
  `failHandOff(id, error, reference:)` reports the outcome. Failures follow
  the type's retry rules. `cancel` cancels a handed-off task at once.
* `StoredTask.handOffReference` and `StoredTask.isHandedOff`.
* Startup recovery skips handed-off tasks and still reads running tasks in
  bounded batches.
* README: hand-off section; links to `durable_queue_workmanager` and
  `durable_queue_transfer` in the package table, the package diagram, the
  `drain` section, and the Flutter section.

## 0.5.3

New features, no breaking changes. Storage adapters and packages built for
0.5.0 keep working.

* Scheduled tasks: `enqueue(runAt:)` and `enqueue(delay:)` set the earliest
  start; `enqueueChain` applies it to the first step. With `dependsOn`, the
  later of both conditions decides. `TaskEnqueued.runAt` reports it. Uses the
  existing `nextAttemptAt` field, so no storage change.
* `drain({timeLimit, waitForScheduled})`: start, run what is ready, stop when
  idle or at the time limit, and return a `DrainResult` (counts, reason,
  `nextWakeAt`). For background jobs with a time budget.
* `retryFailed({group, retryPolicy})`: retry every failed task, oldest first,
  skipping those `retry` refuses.
* `holdRateLimit(name, key:, duration:)` and `hasRateLimit(name)`: make every
  task in a rate-limit bucket wait, for example after an HTTP 429. Slots
  reserved before the hold are dropped.
* README: "How the packages fit together", a diagram of where each package
  plugs into the engine (gates, storage, handlers, lifecycle and UI); sections
  for scheduled tasks, `drain`, `retryFailed`, and rate-limit holds.

## 0.5.2

Documentation only. No API or behavior changes.

* README: links to `durable_queue_flutter` (app lifecycle and widgets) and
  uses it in the Flutter section.

## 0.5.1

Documentation only. No API or behavior changes.

* README: links to `durable_queue_connectivity` (a ready-made network gate for
  Flutter) and to the network gate and per-host limit support in
  `durable_queue_dio` 0.2.0.

## 0.5.0

Rate limits and gates.

* Add rate limits. `register(rateLimit: RateLimit(10, per: ...))` limits one
  task type; `addRateLimit(name, limit, types:, keyOf:)` adds a limit shared
  by several types, optionally split into buckets by a key such as an API
  host. Every attempt counts, retries included. A task that must wait gets a
  reserved slot and is rescheduled once; other task types keep running.
  Limits are kept in memory.
* Add gates. `addGate(name, gate)` adds a `QueueGate` (for example network
  access) and `register(requires: {...})` makes a task type wait while that
  gate is closed. Deferred tasks keep their status and attempt count and start
  as soon as the gate opens. Running tasks are not cancelled when a gate
  closes. `ManualQueueGate` is a gate the app opens and closes itself.
* Add `register(deferOn:)`: maps a handler error, such as a connection error,
  to a required gate. The task is deferred instead of failing, the attempt
  does not count, and the gate's `recheck` is called.
* Add `DurableQueue(gateRecheckInterval:, gateErrorDelay:)`.
* Add example `example/rate_limits_and_gates.dart`.
* README: a table of the `durable_queue` packages;
  rate limit and gate sections.

### Breaking changes

* New `QueueEvent` subclass `TaskDeferred` (with `DeferralReason`). Exhaustive
  `switch` statements over `QueueEvent` need a case for it.
* No storage contract change. Deferral only moves `nextAttemptAt` of a
  `pending` or `retryScheduled` task, which adapters already honor. Storage
  adapters written for 0.3 and 0.4 keep working.

## 0.4.0

* Add `retryDelay` to `register`: a `RetryDelayResolver` that lets an error
  choose the wait before the next attempt, for example from an HTTP
  `Retry-After` header. Returning null keeps the `RetryPolicy` delay. The
  attempt still counts toward `maxAttempts`; negative waits become zero and
  long ones are capped at `RetryPolicy.maxSchedulableDelay`. A resolver that
  throws falls back to the policy.
* Add `TaskContext.whenCancellationRequested`, a future that completes when a
  running task is cancelled (by `cancel` or `cancelGroup`), so handlers can
  abort requests without polling. `TaskContext` takes it as a new optional
  constructor argument.
* README: `retryDelay`, cancellation signals, and links to
  `durable_queue_sqlite` and `durable_queue_dio`. The storage contract tests now
  live in the repository's `durable_queue_test_support` package.
* No breaking changes and no storage contract changes. Storage adapters for
  0.3.x work unchanged (`durable_queue_sqlite` needs 0.2.0 for its version
  constraint).

## 0.3.1

Documentation and examples only. No API or behavior changes.

* Add `example/image_upload.dart`, a photo-upload flow with selective retries,
  idempotency and deduplication keys, and tasks that survive a restart.
* Add `example/json_file_storage.dart`, a file-backed reference adapter that
  passes the full storage contract suite.
* README: problem statement, quick start, architecture diagram, use cases,
  Flutter integration, storage options, and a capability comparison.
* CONTRIBUTING: discussion, issue, pull request, and adapter guidelines.

## 0.3.0

Orchestration: priorities, dependencies, chains, and groups.

* Add `priority` to `enqueue`. Among ready tasks, higher priority starts first;
  equal priorities keep enqueue order.
* Add `dependsOn` and `onDependencyFailure` to `enqueue`. A task waits in the
  new `TaskStatus.waiting` state until its dependencies complete. If one fails,
  is cancelled, or is missing, `DependencyFailurePolicy` cancels the task (the
  default), fails it, or runs it anyway. Outcomes cascade to further
  dependents, and the blocking dependency is recorded as a
  `DependencyFailedException` in `lastFailure`.
* Add `enqueueChain` to store tasks that run one after another.
* Add `group` to `enqueue`, `getTasks(group:)`, and `cancelGroup`.
* `retry` restores a task to `waiting` while its dependencies are still active,
  and refuses while a dependency has not completed. `delete` and `purge` never
  remove a task that a waiting task depends on.
* Dependents are written before the task that settles them, so a crash cannot
  leave a task waiting behind a finished dependency. Startup still uses only
  bounded queries.
* Add `example/orchestration.dart`.

### Breaking changes

* `TaskStatus` has a new value, `waiting`. Exhaustive `switch` statements over
  `TaskStatus` need a case for it. It is declared last, so the index of every
  existing value is unchanged. `waiting` is active: it blocks deduplication
  keys and counts for `isActive`.
* Custom `QueueStorage` adapters must implement `getWaitingDependents` and
  `getByGroup`, persist the new `StoredTask` fields (`priority`, `dependsOn`,
  `onDependencyFailure`, `group`), and order `getNextReady` by priority first
  (`compareReadyTasks`). See `STORAGE.md`. Records stored by earlier versions
  load with default values, so no data migration is needed.

## 0.2.0

* Add `DurableQueue.retry` to re-queue a failed or cancelled task with a fresh
  attempt budget and an optional replacement retry policy.
* Add `DurableQueue.delete` and `DurableQueue.purge` so finished tasks no longer
  accumulate in storage forever. `purge` filters by terminal status and age.
* Add `DurableQueue.close` and `isClosed` to stop the worker and close the
  `events` and `storageErrors` streams.
* Add `TaskStatus.isTerminal` and `TaskStatus.isActive`.
* Fix four unresolved dartdoc references and the `TaskStatus` state diagram
  (due retries move straight to `running`).
* Add `issue_tracker` and `topics` to the pubspec.
* No storage contract changes: existing `QueueStorage` adapters keep working.
* The storage contract for adapter authors now lives in `STORAGE.md` at the
  package root.

## 0.1.0

* Initial release of the durable task queue.
* Serializable tasks with immutable payload snapshots and isolated execution attempts.
* Indexed in-memory storage, bounded worker queries, and a documented storage contract.
* Constant-delay and exponential retries, jitter, retry predicates, and attempt limits.
* Concurrency limits, deduplication, idempotency metadata, and cancellation.
* Pause, resume, and stop controls.
* Lifecycle events, task queries, and failure metadata.
* Batched startup recovery for interrupted tasks.
* Automatic retries of worker storage operations without rerunning handlers,
  with a storage error stream and configurable retry delay.
* An injectable clock so retry tests do not wait on real time.
