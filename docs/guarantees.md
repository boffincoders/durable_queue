# What durable_queue guarantees

This page says what the durable_queue packages promise, what they do not, and how that is tested. If you find a case where the code does not do what this page says, that is a bug: please [open an issue](https://github.com/boffincoders/durable_queue/issues).

## What we promise

**A task is stored before `enqueue` returns.** With `durable_queue_sqlite` the write is a committed SQLite transaction (write-ahead log, `synchronous = FULL`), so it survives the app being killed or the device losing power right after. With `durable_queue_hive` the task is written to the Hive box and, by default, flushed to disk before `enqueue` returns; with `flushEachWrite: false` it survives the app being killed but not a power loss. `MemoryQueueStorage` keeps tasks in memory only, for tests and for work that may be lost.

**Every task runs at least once, until it succeeds or its attempts run out.** A task whose attempt was interrupted by a crash or a kill is found when the queue next starts: the attempt counts, and the retry policy decides whether it runs again or fails.

**Attempts are bounded.** A task runs at most `maxAttempts` times. Waiting for a closed gate (for example, no network) or for a rate-limit slot does not use attempts. A task that fails for good stays stored with its last error until you retry, delete, or purge it.

**Timeouts and expiry.** With `register(timeout:)`, an attempt that runs longer is recorded as failed at the timeout and the retry policy decides what follows; its handler's later result is ignored. A task with an expiry is never started after it: when the queue reaches it too late, it is cancelled instead.

**Holds.** A held task that has not started does not start until it is released, across restarts. A running task that is held goes back to the queue held when its handler stops, without counting the attempt. A handler that finishes anyway completes the task.

**Recurring tasks.** A schedule keeps one occurrence stored at a time, so a crash or a second `schedule` call never doubles it. Slots missed while the app was closed run once, not once per missed slot. Like any task, an occurrence runs only while the queue runs.

**App updates.** A task stored by an older release runs after an update: if its type's payload changed, the type's `migrate` function converts it first. A task stored by a newer release is never run by an older one; it waits until an app that knows its version runs.

**Order.** Among tasks that are ready, higher `priority` starts first, then the oldest. With `maxConcurrentTasks: 1` tasks run one at a time in that order. With more than one slot, tasks can finish in any order; use `dependsOn` or `enqueueChain` when one must wait for another.

**Dependencies.** A task never starts before every task it depends on has completed. If a dependency fails or is cancelled, `onDependencyFailure` decides: cancel (default), fail, or run anyway. A crash between a task finishing and its result being written never leaves its dependents waiting forever.

**Deduplication.** While a task with a given `deduplicationKey` is pending, waiting, running, or scheduled to retry, `enqueue` with the same key returns the existing task's id and adds nothing, or, with `onDuplicate: DuplicatePolicy.replace`, gives the existing task the new payload if it has not started, and otherwise stores one task with it to run after the running one. Finished tasks do not block the key.

**Cancellation.** Cancelling a queued, waiting, or scheduled task marks it cancelled at once; it will not start. A running handler is asked to stop (`context.isCancellationRequested`, `context.whenCancellationRequested`) and is not interrupted: if it returns normally, the task is completed. A task handed off to outside work is cancelled at once, and a `TaskCancelled` event tells whoever runs the outside work to stop it.

**Work that finishes outside the queue.** A handed-off task (`TaskContext.handOff`) keeps waiting across restarts until its outcome is reported. Its reference is stored as soon as `handOff` is called, so a crash before the handler returns does not start the outside work a second time. An outcome is applied only to the attempt it belongs to, and only once.

## What we do not promise

**Exactly once.** If the app dies after a handler's side effect but before the result is written, the task runs again. Make handlers safe to repeat, for example by sending the task's `idempotencyKey` to your server so it can drop a repeat. In the device test below, uploads cut off by a kill were sent again; the step after each upload ran exactly once.

**Running while the app is closed.** The core queue runs while your app's process runs. Two packages extend that, within what the operating system allows:

* `durable_queue_transfer` hands uploads and downloads to the system's background transfer service. They continue while the app is in the background or closed. If the user force-quits the app (swipes it away), the system may stop them until the app is opened again; nothing is lost, they are restarted or retried then.
* `durable_queue_workmanager` runs the queue in Workmanager jobs. Android runs them at most every 15 minutes, for up to about 10 minutes; iOS decides by itself when, and gives each about 30 seconds.

**Results of transfers while the app is closed.** A transfer that finishes while the app is closed is recorded by the system; its queue task completes, and the tasks after it run, the next time the app runs.

**Rate limits across restarts.** With a storage that keeps queue state (`durable_queue_sqlite`, `durable_queue_drift`, the memory storage, and `durable_queue_encryption` over them), each limit's state and the slots reserved for deferred tasks are saved on every change, so limits still hold after a restart or in a background job. With other storages, such as `durable_queue_hive`, limits start empty after a restart. A limit whose `count` or `per` changed starts empty.

**Exact timing.** A scheduled task or retry starts at or after its time, when the queue is running. Times use the device clock. An expired task is cancelled when the queue reaches it, not at the moment it expires.

**Stopping a timed-out handler.** Dart cannot stop a running function. A handler past its timeout keeps running unless it listens for cancellation, so its side effects can still happen.

**Encryption.** Task payloads and error messages are stored as plain data unless you wrap the storage with `durable_queue_encryption`. It encrypts payloads, error messages, deduplication keys, and groups with AES-256-GCM; ids, types, status, times, and idempotency keys stay readable. Either way, do not put secrets such as passwords or tokens in tasks.

**Several runners on one storage.** Only one queue should run a storage at a time: a starting queue treats running tasks as interrupted. Other connections may read and enqueue. `durable_queue_workmanager`'s lease lets the app and a background job take turns. `durable_queue_hive` must be opened in one isolate only, so it cannot be shared with a background job. On the web, open a queue in one tab at a time.

## How we test it

* Every package has its own test suite, run in CI on every push: the Dart packages with the oldest supported Dart (3.13) and the latest stable (SQLite and Dio also on macOS), the Flutter packages with the oldest supported Flutter (3.47.0) and the latest stable. See [compatibility](compatibility.md). Time-dependent behaviour is tested with `FakeQueueClock`, without waiting.
* `durable_queue_encryption` runs the storage contract suite over memory and SQLite storage, decrypts data produced by an independent AES-GCM implementation, checks that a changed record or one copied onto another task is rejected, and runs in Chrome.
* New features are mutation-tested: we change the code on purpose (drop a check, flip a condition) and make sure a test fails.
* Storage adapters run a shared storage contract suite. `durable_queue_sqlite` runs it natively and in a browser (WebAssembly and IndexedDB), and is tested with several isolates writing to one file at once. `durable_queue_hive` runs it on real Hive files and in a browser, and kills a writing process with `SIGKILL` to check that every completed save is kept.
* **Crash recovery, reproducible:** `dart run tool/crash_test.dart` (in `packages/durable_queue_sqlite`) runs the queue on a SQLite file in a separate process, kills that process with `SIGKILL` at random moments until all work is done, and checks that no task was lost, failed, or cancelled, that every task's side effect happened at least once, and that no step of a chain ran before the step it depends on. It reports how many attempts the kills interrupted and how many tasks ran again. CI runs it with 1,000 tasks on Linux and macOS, with the run number as the seed; rerun any result with the same `--seed`. A local run with `--tasks 2000 --concurrency 8 --seed 42`: 15 kills, 117 attempts interrupted, every task completed, 3 tasks ran again.
* **Soak test with fault injection:** `dart run tool/soak_test.dart` (in `packages/durable_queue_sqlite`) keeps a queue busy on a SQLite file while 2% of storage calls fail (half of them after the write, so the queue is told that a stored write failed), handlers throw or hang until their timeout, and the process is killed with `SIGKILL` every few seconds. Then it checks that no accepted task was lost, every normal task completed with its side effect, every task made to fail stopped after exactly its allowed attempts, chains kept their order, and the concurrency limit held. CI runs it for a minute on Linux and macOS. A local run on macOS with `--minutes 10 --concurrency 8 --seed 42`: 144,313 tasks, 134 kills, at least 22,869 storage faults, no check failed; 205 tasks ran again.
* **Several isolates on one database:** one isolate enqueues while another runs the queue, and two isolates take turns running it through `SqliteQueueLease`; every task runs once. The same test without the lease fails, because two queues running one storage each treat the other's running tasks as crashed.
* The [demo app](../examples/durable_queue_demo) is killed in the middle of its uploads on an Android emulator and an iOS simulator ([device tests](../.github/workflows/device-tests.yml)). The test passes only if every photo is uploaded and the step after each upload ran exactly once.

| Device | What the test does | Result |
| --- | --- | --- |
| Android 14 emulator (API 34) | Kills the app process (`kill -9`) with 6 uploads in flight; relaunches it with the network off for 15 seconds, then on | Nothing was sent while offline. All 6 uploads completed and each follow-up ran exactly once. The cut-off uploads were sent a second time after the network returned. |
| iOS 26.5 simulator (iPhone 17 Pro) | Terminates the app with 6 uploads in flight; relaunches it | The uploads kept going while the app was terminated, each sent once. All 6 completed and each follow-up ran exactly once. |

These are emulators and simulators; real phones can differ, for example in how aggressively they stop apps in the background. Results of every run are on the [Actions page](https://github.com/boffincoders/durable_queue/actions/workflows/device-tests.yml).
