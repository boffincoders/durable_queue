/// SQLite storage for a persistent Flutter or Dart task queue.
///
/// Offline API requests, uploads, and sync survive app restarts and crashes
/// on Android, iOS, macOS, Windows, Linux, and the web. On the web, SQLite
/// runs as WebAssembly (`sqlite3.wasm`).
///
/// ```dart
/// final queue = DurableQueue(
///   storage: SqliteQueueStorage.open('${dir.path}/queue.db'),
/// );
/// ```
library;

export 'src/sqlite_queue_lease.dart';
export 'src/sqlite_queue_storage.dart';
