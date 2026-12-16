/// A persistent task queue for Dart and Flutter.
///
/// Use it when work must outlive the attempt that failed: offline API
/// requests, retries of failed calls, background uploads, offline form
/// submission, and offline-first sync. A task is stored before
/// [DurableQueue.enqueue] returns. The worker retries it with backoff.
/// [DurableQueue.start] on the next launch recovers tasks the last process
/// did not finish.
///
/// Tasks run at least once. Storing a task does not wake a terminated
/// process. Uploads the operating system should finish belong in
/// `durable_queue_transfer`. Workmanager jobs while the app is away belong
/// in `durable_queue_workmanager`. Queued Dio requests belong in
/// `durable_queue_dio`.
///
/// The core library has no runtime dependencies. It compiles to
/// WebAssembly with `dart compile wasm`, which CI checks.
library;

export 'src/clock/queue_clock.dart';
export 'src/errors.dart';
export 'src/events/queue_event.dart';
export 'src/events/task_hold_changed.dart';
export 'src/events/task_progress.dart';
export 'src/gates/queue_gate.dart';
export 'src/lease/queue_lease.dart';
export 'src/limits/rate_limit.dart';
export 'src/observe/queue_logger.dart';
export 'src/observe/queue_metrics.dart';
export 'src/queue/drain_result.dart';
export 'src/queue/durable_queue.dart';
export 'src/queue/queue_run_state.dart';
export 'src/registry/task_handler.dart';
export 'src/retry/retry_policy.dart';
export 'src/storage/memory_queue_storage.dart';
export 'src/storage/queue_storage.dart';
export 'src/task/dependency_failure_policy.dart';
export 'src/task/duplicate_policy.dart';
export 'src/task/durable_task.dart';
export 'src/task/stored_task.dart';
export 'src/task/task_context.dart';
export 'src/task/task_failure.dart';
export 'src/task/task_status.dart';
