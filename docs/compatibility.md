# Compatibility

Which versions of Dart, Flutter, and other packages each durable_queue package needs, where it runs, what CI tests, and which packages work together.

## Packages and versions

The current version of every package and what it requires. CI compares this table with each package's `pubspec.yaml`, so it cannot fall behind a release. "3.13.0+" means 3.13.0 or later, up to the next breaking version, such as 4.0 for Dart or 2.0 for the core.

| Package | Version | Core | Dart | Flutter | Built on |
| --- | --- | --- | --- | --- | --- |
| [`durable_queue`](https://pub.dev/packages/durable_queue) | 1.2.0 | — | 3.13.0+ | — | — |
| [`durable_queue_sqlite`](https://pub.dev/packages/durable_queue_sqlite) | 1.2.3 | 1.1.1+ | 3.13.0+ | — | `sqlite3` 3.9.2+ |
| [`durable_queue_drift`](https://pub.dev/packages/durable_queue_drift) | 1.2.3 | 1.1.1+ | 3.13.0+ | — | `drift` 2.35.4+ |
| [`durable_queue_hive`](https://pub.dev/packages/durable_queue_hive) | 1.0.4 | 1.1.1+ | 3.13.0+ | — | `hive_ce` 2.24.0+ |
| [`durable_queue_encryption`](https://pub.dev/packages/durable_queue_encryption) | 1.1.3 | 1.1.1+ | 3.13.0+ | — | `cryptography` 2.9.0+ |
| [`durable_queue_dio`](https://pub.dev/packages/durable_queue_dio) | 1.0.3 | 1.1.1+ | 3.13.0+ | — | `dio` 5.11.1+ |
| [`durable_queue_flutter`](https://pub.dev/packages/durable_queue_flutter) | 1.1.3 | 1.1.1+ | 3.13.0+ | 3.47.0+ | — |
| [`durable_queue_connectivity`](https://pub.dev/packages/durable_queue_connectivity) | 1.0.5 | 1.1.0+ | 3.13.0+ | 3.47.0+ | `connectivity_plus` 7.3.2+ |
| [`durable_queue_transfer`](https://pub.dev/packages/durable_queue_transfer) | 1.1.2 | 1.1.1+ | 3.13.0+ | 3.47.0+ | `background_downloader` 9.6.8+ |
| [`durable_queue_workmanager`](https://pub.dev/packages/durable_queue_workmanager) | 1.1.4 | 1.1.3+ | 3.13.0+ | 3.47.0+ | `workmanager` 0.10.10+ |
| [`durable_queue_devtools`](https://pub.dev/packages/durable_queue_devtools) | 1.0.0 | 1.2.0+ | 3.13.0+ | — | — |

## Flutter version

Every package needs Dart 3.13, and Flutter includes Dart: **Flutter 3.47.0 is the first stable release with Dart 3.13**, so it is the oldest Flutter that can install any of these packages. In a plain Dart program you need only Dart. With an older Flutter, `flutter pub get` reports that version solving failed.

## Which versions go together

* Install the current version of each package you use. Each one asks for the oldest `durable_queue` it works with (the "Core" column), so pub picks a set that fits.
* From 1.0, breaking changes wait for 2.0: a new 1.x core keeps the API, the storage interface, and the format of stored tasks. Upgrading needs no change to tasks that are already stored.
* Going back to an older release is not promised. For example, `durable_queue_sqlite` refuses to open tables made by a newer release rather than risk your data.

## Platforms

"Supported" is what the package's code and dependencies allow, as listed on pub.dev. "Tested in CI" is what runs on every pull request, unless it says otherwise.

| Package | Supported | Tested in CI |
| --- | --- | --- |
| `durable_queue` | Android, iOS, macOS, Windows, Linux, web | Linux; compiled to WebAssembly |
| `durable_queue_sqlite` | Android, iOS, macOS, Windows, Linux, web | Linux and macOS; compiled for the web |
| `durable_queue_drift` | Android, iOS, macOS, Windows, Linux, web | Linux and macOS |
| `durable_queue_hive` | Android, iOS, macOS, Windows, Linux, web | Linux, macOS, and Chrome |
| `durable_queue_encryption` | Android, iOS, macOS, Windows, Linux, web | Linux, macOS, and Chrome |
| `durable_queue_dio` | Android, iOS, macOS, Windows, Linux, web | Linux and macOS |
| `durable_queue_flutter` | Android, iOS, macOS, Windows, Linux, web | Widget tests |
| `durable_queue_connectivity` | Android, iOS, macOS, Windows, Linux, web | Unit tests with a fake network |
| `durable_queue_transfer` | Android and iOS. Also macOS, Windows, and Linux, where transfers stop with the app | Unit tests with a fake downloader; the demo app on an Android emulator and an iOS simulator (device tests) |
| `durable_queue_workmanager` | Android, iOS | Unit tests with a fake Workmanager |
| `durable_queue_devtools` | Apps in debug or profile mode, except the web, which has not been tested | Widget tests of the panel, and a Dart program over a real VM service, on Linux |

Nothing runs on Windows in CI. The device tests are the [demo app](../examples/durable_queue_demo) being killed in the middle of its uploads; see [how we test](guarantees.md#how-we-test-it).

## Storage

| | Memory | SQLite | drift | Hive |
| --- | --- | --- | --- | --- |
| Tasks survive a restart | No | Yes | Yes | Yes |
| Rate limits hold after a restart | No | Yes | Yes | No, they start empty |
| Shared with a Workmanager job (another isolate) | No | Yes, with a lease | Not tested | No, one isolate only |
| Encrypted with `durable_queue_encryption` | Yes | Yes | Yes | Yes |
| Memory use as finished tasks pile up | Grows | Stays the same ([measured](benchmarks.md#memory)) | Not measured | Grows: Hive keeps every task in memory |

## State management

The queue does not depend on any state management package. The cookbook has recipes that CI compiles for [Riverpod](cookbook.md#use-the-queue-with-riverpod) and [Bloc](cookbook.md#use-the-queue-with-bloc). Everything else can use the queue's streams, or the builders in [`durable_queue_flutter`](../packages/durable_queue_flutter/README.md).
