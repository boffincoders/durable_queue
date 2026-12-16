/// Queue Dio requests for Flutter and retry the API calls that fail.
///
/// A request can be stored and sent later, including after a restart.
///
/// * [DioRetryRules]: which Dio errors to retry, and `Retry-After` delays.
/// * [DurableQueueDioContext]: cancel tokens and idempotency headers for a
///   running task.
/// * [HttpRequestTask] and [DurableQueueDio.registerHttpRequests]: queue
///   plain HTTP requests without writing a task class, optionally behind a
///   network gate and with per-host rate limits
///   ([DurableQueueDio.addHttpHostRateLimit]).
library;

export 'src/http_request_task.dart';
export 'src/retry_after.dart';
export 'src/retry_rules.dart';
export 'src/task_context_dio.dart';
