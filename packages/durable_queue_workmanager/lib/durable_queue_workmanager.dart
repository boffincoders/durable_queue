/// Run a persistent Flutter task queue from Workmanager background jobs on
/// Android and iOS.
///
/// This is the package for queued background work that should continue
/// while the app is away. It does not replace Workmanager. The job and the
/// app share one queue, and a lease keeps them from running that queue at
/// the same time.
library;

export 'src/background_drain.dart';
export 'src/file_queue_lease.dart';
export 'src/leased_queue_lifecycle.dart';
export 'src/leased_queue_runner.dart';
export 'src/queue_background_work.dart';
export 'src/queue_lease.dart';
