/// Background file upload and download for Flutter.
///
/// Transfers keep going after the app is minimised or closed. The operating
/// system runs the transfer, through background_downloader. The queue keeps
/// retries, dependencies, and the record of each task.
library;

export 'src/background_request.dart';
export 'src/queue_transfers.dart';
export 'src/transfer_errors.dart';
