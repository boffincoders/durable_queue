/// A network gate for offline Flutter API requests and sync.
///
/// Tasks that need the network wait while the device is offline, without
/// using retry attempts, and start as soon as the connection returns.
library;

export 'src/connection_errors.dart'
    show deferOnConnectionError, isConnectionError;
export 'src/connectivity_gate.dart';
export 'src/http_probe.dart';
export 'src/network_gate.dart';
