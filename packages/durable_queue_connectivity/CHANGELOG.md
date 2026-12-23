## 1.0.5

* The pubspec and README ask for Flutter 3.47 or later. This is what installing
  the package already needed: it requires Dart 3.13, which Flutter first
  included in 3.47.0. The old minimum, 3.7, could not be installed. CI now also
  tests with Flutter 3.47.0.

## 1.0.4

Documentation only.

* The pub.dev description and topics name the offline wait for queued API
  requests and sync (`offline-first`, `connectivity`, `retry`,
  `task-queue`, `background-tasks`).
* README banner, and badges for CI, pub.dev, downloads, the licence, docs,
  and platforms.

## 1.0.3

Documentation only.

* A clearer README title and pub.dev description, saying what the package
  does for an offline-first Flutter app.

## 1.0.2

* Fix: a network change reported while `NetworkGate.start` was still
  reading the current state was overwritten by that older reading. With
  `ConnectivityGate`, which does not repeat a state, the gate could stay
  closed while the device was online.

## 1.0.1

* Requires `durable_queue` 1.1.0 or later. No other changes.

## 1.0.0

* First stable release, for `durable_queue` 1.0. No API changes from
  0.1.0; breaking changes now wait for 2.0.

## 0.1.0

* Initial release.
* `ConnectivityGate.create()`: a `durable_queue` gate driven by
  `connectivity_plus`, open while a connection is up. `accept` limits the
  connection types (for example Wi-Fi only).
* Optional reachability `probe`: the gate opens only when the probe succeeds,
  probes again every `probeRetryInterval` while connected but unreachable, and
  probes when the queue reports a connection error (`recheck`), at most once
  per `minRecheckInterval`.
* `HttpProbe`: one HTTP request to your own server; 2xx and 4xx count as
  reachable, redirects (captive portals), 5xx, timeouts, and connection errors
  do not.
* `deferOnConnectionError(gate)` and `isConnectionError`: a
  `register(deferOn:)` rule for `SocketException`, `HttpException`,
  `ClientException`, and `TimeoutException`.
* `NetworkGate`: the same gate for any network source, without
  `connectivity_plus`.
* Requires `durable_queue` 0.5.0 or later.
