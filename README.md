# durable_queue — Offline-First Task Queue and Workflow Framework for Flutter and Dart

<p align="center">
  <img src="https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/banners/durable_queue.webp" alt="durable_queue: persistent task queue for Flutter and Dart, with offline requests, retries, workflows, uploads and crash recovery, by Boffin Coders" width="100%">
</p>

<p align="center">
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml"><img src="https://github.com/boffincoders/durable_queue/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI build status"></a>
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/device-tests.yml"><img src="https://github.com/boffincoders/durable_queue/actions/workflows/device-tests.yml/badge.svg?branch=main" alt="device tests: app killed mid-upload on Android and iOS"></a>
  <a href="https://github.com/boffincoders/durable_queue/actions/workflows/pages.yml"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fboffincoders.github.io%2Fdurable_queue%2Fcoverage.json" alt="code coverage"></a>
  <a href="https://pub.dev/packages/durable_queue"><img src="https://img.shields.io/pub/v/durable_queue?color=2563eb" alt="pub.dev version"></a>
  <a href="https://pub.dev/packages/durable_queue/score"><img src="https://img.shields.io/pub/points/durable_queue?color=d4a012" alt="pub points"></a>
  <a href="https://pub.dev/packages/durable_queue/score"><img src="https://img.shields.io/pub/dm/durable_queue?color=10b981" alt="monthly downloads"></a>
  <a href="https://github.com/boffincoders/durable_queue/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-059669" alt="license: MIT"></a>
  <a href="https://boffincoders.github.io/durable_queue/"><img src="https://img.shields.io/badge/documentation-website-0ea5e9" alt="documentation"></a>
  <a href="https://pub.dev/packages/durable_queue/score"><img src="https://img.shields.io/badge/wasm-compatible-654ff0" alt="WASM compatible"></a>
  <a href="https://pub.dev/packages/durable_queue"><img src="https://img.shields.io/badge/platforms-android%20%7C%20ios%20%7C%20macos%20%7C%20web%20%7C%20windows%20%7C%20linux-0284c7" alt="platforms: android, ios, macos, web, windows, linux"></a>
  <a href="https://pub.dev/packages/durable_queue"><img src="https://img.shields.io/badge/storage-sqlite%20%7C%20drift%20%7C%20hive%20%7C%20memory-7c3aed" alt="storage: sqlite, drift, hive, memory"></a>
  <a href="https://boffincoders.com"><img src="https://img.shields.io/badge/made%20by-Boffin%20Coders-d4a012" alt="made by Boffin Coders"></a>
</p>

A durable task orchestration and execution framework for Dart and Flutter, designed for offline-first and production-grade applications.

**A persistent task queue for Flutter and Dart.** Offline API requests, retries of failed calls, background uploads, offline form submission, and offline-first sync survive crashes, restarts, and going offline.

## What can it do for you?

The [solutions guide](docs/solutions.md) has a section for each of these, with the code and a file you can run.

| You want | What to use |
| --- | --- |
| [Flutter offline API requests](docs/solutions.md#flutter-offline-api-requests) | `durable_queue_dio` stores the request. `durable_queue_connectivity` waits while offline without using attempts. |
| [Flutter retry failed API calls](docs/solutions.md#flutter-retry-failed-api-calls) | `RetryPolicy.exponential`, or Dio retry rules and `Retry-After`. |
| [Flutter Dio retry](docs/solutions.md#flutter-dio-retry) | `durable_queue_dio`. |
| [Flutter background file upload](docs/solutions.md#flutter-background-file-upload) and [Flutter upload retry](docs/solutions.md#flutter-upload-retry) | `durable_queue_transfer` hands the file to the OS. The queue retries a failure. |
| [Flutter offline form submission](docs/solutions.md#flutter-offline-form-submission) | One stored request, a deduplication key, and an idempotency key. |
| [Flutter offline-first synchronization](docs/solutions.md#flutter-offline-first-synchronization) and [Flutter offline data sync](docs/solutions.md#flutter-offline-data-sync) | Queue each change. `DuplicatePolicy.replace` keeps the latest edit. The queue is the outbox, not a conflict resolver. |
| [Flutter persistent task queue](docs/solutions.md#flutter-persistent-task-queue) and [Flutter job queue](docs/solutions.md#flutter-job-queue) | The core plus SQLite, drift, or Hive. |
| [Flutter background tasks](docs/solutions.md#flutter-background-tasks) | `durable_queue_flutter` pauses with the app. `durable_queue_workmanager` drains the queue while the app is away. |
| [Flutter WorkManager alternative](docs/solutions.md#flutter-workmanager-alternative) | Not a replacement. The Workmanager package runs this queue inside Workmanager, with a lease so the app and the job do not run the same tasks. |

Work such as uploads, messages, and sync is described as data, stored through a pluggable storage interface, and run by a worker that owns retries with backoff, concurrency and rate limits, priorities, dependencies, deduplication, waiting for the network, and crash recovery.

![Demo on an Android phone: photos are queued, the app goes to the home screen, the uploads still reach the server, and the server is told about each one when the app is opened again](https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/durable_queue_demo_android.gif)

Full videos on real phones: [iPhone](https://github.com/boffincoders/durable_queue/blob/main/docs/media/durable_queue_demo.mp4) (78 s) · [Android](https://github.com/boffincoders/durable_queue/blob/main/docs/media/durable_queue_demo_android.mp4) (103 s). Photos are queued, the app goes to the home screen, and every upload still reaches the server, including ones whose first try the server failed on purpose.

**[Quick start](docs/quickstart.md)**: a working offline outbox in five minutes · **[▶ Watch the 10-minute explainer](https://youtu.be/6L7gFN60PmY)** on YouTube · **[Documentation site](https://boffincoders.github.io/durable_queue/)**: the guide, every package, the cookbook, guarantees, and benchmarks in one place.

## Packages

| Package | Description | Version |
|---|---|---|
| [`durable_queue`](packages/durable_queue) | Core engine. Pure Dart, no runtime dependencies. | [![pub package](https://img.shields.io/pub/v/durable_queue.svg)](https://pub.dev/packages/durable_queue) |
| [`durable_queue_sqlite`](packages/durable_queue_sqlite) | SQLite storage: tasks survive restarts and crashes. | [![pub package](https://img.shields.io/pub/v/durable_queue_sqlite.svg)](https://pub.dev/packages/durable_queue_sqlite) |
| [`durable_queue_hive`](packages/durable_queue_hive) | Hive storage (`hive_ce`) for apps that already use Hive: tasks survive restarts and crashes, on mobile, desktop, and web. | [![pub package](https://img.shields.io/pub/v/durable_queue_hive.svg)](https://pub.dev/packages/durable_queue_hive) |
| [`durable_queue_drift`](packages/durable_queue_drift) | drift storage for apps that already use drift: tasks live in your app's drift database, on mobile, desktop, and web. | [![pub package](https://img.shields.io/pub/v/durable_queue_drift.svg)](https://pub.dev/packages/durable_queue_drift) |
| [`durable_queue_encryption`](packages/durable_queue_encryption) | Encryption at rest: wraps any storage and encrypts task payloads and error messages with AES-256-GCM. | [![pub package](https://img.shields.io/pub/v/durable_queue_encryption.svg)](https://pub.dev/packages/durable_queue_encryption) |
| [`durable_queue_dio`](packages/durable_queue_dio) | Dio integration: HTTP retry rules, `Retry-After`, idempotency keys, cancellation, queued requests. | [![pub package](https://img.shields.io/pub/v/durable_queue_dio.svg)](https://pub.dev/packages/durable_queue_dio) |
| [`durable_queue_flutter`](packages/durable_queue_flutter) | Flutter integration: start the queue with the app, pause it in the background, and rebuild widgets from stored tasks. | [![pub package](https://img.shields.io/pub/v/durable_queue_flutter.svg)](https://pub.dev/packages/durable_queue_flutter) |
| [`durable_queue_connectivity`](packages/durable_queue_connectivity) | Network gate for Flutter: tasks wait while offline and start when connectivity returns, with an optional reachability check. | [![pub package](https://img.shields.io/pub/v/durable_queue_connectivity.svg)](https://pub.dev/packages/durable_queue_connectivity) |
| [`durable_queue_transfer`](packages/durable_queue_transfer) | Uploads and downloads that keep going after the app is minimised or closed: the operating system runs them through `background_downloader`, the queue keeps retries and dependencies. | [![pub package](https://img.shields.io/pub/v/durable_queue_transfer.svg)](https://pub.dev/packages/durable_queue_transfer) |
| [`durable_queue_workmanager`](packages/durable_queue_workmanager) | Background jobs: run the queue from Workmanager on Android and iOS while the app is away, with a lease that keeps the app and the job from running it at once. | [![pub package](https://img.shields.io/pub/v/durable_queue_workmanager.svg)](https://pub.dev/packages/durable_queue_workmanager) |
| [`durable_queue_devtools`](packages/durable_queue_devtools) | DevTools extension: see tasks, failures, and workflows of a running app, and retry, hold, or cancel them. | [![pub package](https://img.shields.io/pub/v/durable_queue_devtools.svg)](https://pub.dev/packages/durable_queue_devtools) |

Each integration is a separate package, so the core never forces a database, an HTTP client, or Flutter on you.

## How the packages fit together

The core engine decides *when* each task runs. Everything else plugs into one of three slots: a **gate** decides whether a task may start now, **storage** decides where tasks live, and a **handler** does the actual work. `durable_queue_flutter` connects the queue to your app's lifecycle and UI, and `durable_queue_workmanager` runs it in background jobs while the app is away.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/media/architecture-dark.png">
  <img src="docs/media/architecture-light.png" alt="Architecture: your app enqueues tasks into the durable_queue core engine, which durable_queue_flutter and durable_queue_workmanager can start and run. The core has three slots: gates (durable_queue_connectivity), storage (durable_queue_sqlite or _hive, optionally with durable_queue_encryption) and handlers (durable_queue_dio, durable_queue_transfer), each with a built-in default." width="960">
</picture>

<details>
<summary>Text version of the diagram</summary>

```text
                    Your Flutter or Dart app
         enqueue tasks · show status · react to results
                               │
  durable_queue_flutter ──────▶│  starts the queue with the app,
  (optional)                   │  pauses it in the background,
                               │  rebuilds widgets from tasks
                               │
  durable_queue_workmanager ──▶│  runs it in background jobs
  (optional)                   │  while the app is away
                               ▼
 ┌─────────────────────────────────────────────────────────────┐
 │                 durable_queue · core engine                 │
 │  retries · priorities · dependencies · rate limits · events │
 ├───────────────────┬───────────────────┬─────────────────────┤
 │ Gates             │ Storage           │ Handlers            │
 │ may a task start? │ where tasks live  │ what a task does    │
 └─────────▲─────────┴─────────▲─────────┴──────────▲──────────┘
           │                   │                    │
           │                   │                    │
 durable_queue_        durable_queue_      durable_queue_dio
 connectivity          sqlite, _hive,      HTTP requests, retry
 waits while offline   _drift              rules, Retry-After
                       survive restarts

                       durable_queue_      durable_queue_transfer
                       encryption          uploads, downloads the
                       encrypts what is    OS finishes in the
                       stored              background

 built in:             built in:           built in:
 ManualQueueGate       MemoryQueueStorage  any async function
```

</details>

Every package is optional. Start with the core and its built-in pieces, then swap in a package for the slot you need: SQLite or Hive when tasks must survive restarts, encryption when tasks hold personal data, the connectivity gate when work needs the network, Dio for HTTP, transfers for uploads and downloads that must finish after the app is closed. Your own gates, storage adapters, and handlers fit the same slots.

## See it work

[`examples/durable_queue_demo`](examples/durable_queue_demo) is a photo outbox app: add photos, close the app, and every photo is still uploaded and announced to the server exactly once. In CI the same app is killed in the middle of its uploads on an Android emulator and an iOS simulator, and the test checks that result ([device tests](.github/workflows/device-tests.yml)).

## Guarantees and recipes

* [Solutions](docs/solutions.md): offline API requests, failed-call retries, background uploads, offline forms, sync, and Workmanager, each with the package and a runnable example.
* [What durable_queue guarantees](docs/guarantees.md): what is promised, what is not, and how it is tested, including the device kill tests.
* [Cookbook](docs/cookbook.md): offline forms, ordered chat messages, upload then notify, rate-limited sync, background jobs, progress in the UI, failed work, and testing. Every recipe is a file that CI compiles.
* [Compatibility](docs/compatibility.md): the Dart, Flutter, and package versions each package needs, its platforms, what CI tests, and what each storage can do.
* State management: recipes for [Riverpod](docs/cookbook.md#use-the-queue-with-riverpod) and [Bloc](docs/cookbook.md#use-the-queue-with-bloc).
* [Benchmarks](docs/benchmarks.md): what storing, running, and recovering tasks costs with each storage, and how much memory a long history uses, measured on GitHub's runners, with the method.
* [Security policy](SECURITY.md): how to report a vulnerability privately, and what is stored in plain text.
* [Roadmap](ROADMAP.md): what is available, what comes next, and what is only considered.

## Get started

```yaml
dependencies:
  durable_queue: ^1.2.0
```

New to it? Start with the [quick start](docs/quickstart.md): a working offline outbox in five minutes. Then the [guide](packages/durable_queue/README.md) goes in three parts: [the basics](packages/durable_queue/README.md#part-1-the-basics) every app needs, [offline-first apps](packages/durable_queue/README.md#part-2-offline-first-apps), and [advanced](packages/durable_queue/README.md#part-3-advanced) features for complex production apps. Everything is also on the [documentation site](https://boffincoders.github.io/durable_queue/). Adapter authors should read the [storage contract](packages/durable_queue/STORAGE.md).

## Repository layout

```text
packages/
  durable_queue/                core engine (published to pub.dev)
  durable_queue_connectivity/   network gate, Flutter (published to pub.dev; outside the workspace)
  durable_queue_flutter/        Flutter integration (published to pub.dev; outside the workspace)
  durable_queue_transfer/       background uploads and downloads (published to pub.dev; outside the workspace)
  durable_queue_workmanager/    Workmanager background jobs (published to pub.dev; outside the workspace)
  durable_queue_devtools/       DevTools extension (published to pub.dev); its source is in panel/
  durable_queue_dio/            Dio integration (published to pub.dev)
  durable_queue_drift/          drift storage (published to pub.dev)
  durable_queue_encryption/     encryption at rest (published to pub.dev)
  durable_queue_hive/           Hive storage (published to pub.dev)
  durable_queue_sqlite/         SQLite storage (published to pub.dev)
  durable_queue_test_support/   shared test helpers (not published)
benchmark/                      benchmarks behind docs/benchmarks.md
docs/                           solutions, guarantees, compatibility, cookbook, benchmarks, and media
examples/                     demo app, cookbook recipes, and an index (examples/README.md)
  cookbook/                     the cookbook's recipes, checked by CI (not published)
  cookbook_stacks/              recipes with Firebase, Supabase, Riverpod, and Bloc (not published)
  durable_queue_demo/           demo app and kill tests (not published)
website/                        the documentation site (built by website/build.dart)
pubspec.yaml                    Dart pub workspace root (not published)
CONTRIBUTING.md                 how to contribute
ROADMAP.md                      what comes next
```

## Contributing and feedback

* Questions and ideas: [GitHub Discussions](https://github.com/boffincoders/durable_queue/discussions)
* Bugs: [issues](https://github.com/boffincoders/durable_queue/issues)
* Code and adapters: [CONTRIBUTING.md](CONTRIBUTING.md)
* New contributors: [good first issues](https://github.com/boffincoders/durable_queue/labels/good%20first%20issue)

If durable_queue saves you work, a like on [pub.dev](https://pub.dev/packages/durable_queue) or a star on GitHub helps other developers find it.

Licensed under the [MIT license](LICENSE).

---

<p>
  <a href="https://boffincoders.com/?utm_source=github&utm_medium=readme&utm_campaign=durable_queue"><img src="website/static/brand/bc-gold.png" alt="Boffin Coders" width="36" height="36" align="left"></a>
  Built and maintained by <a href="https://boffincoders.com/?utm_source=github&utm_medium=readme&utm_campaign=durable_queue">Boffin Coders</a>.<br>
  More open source: <a href="https://boffincoders.github.io/fundamental-analysis/">fundamental-analysis</a> · <a href="https://boffincoders.github.io/akamai-netstorageapi-typescript/">ts-netstorageapi-akamai</a> · <a href="https://boffincoders.github.io/">All Boffin Coders open source</a>
</p>
