// What the documentation site contains. build.dart turns it into pages.
//
// Most pages are rendered from the Markdown files in this repository, so the
// site always says what the READMEs and docs say. Only the home page is
// written here.

/// Site-wide settings.
abstract final class Site {
  static const name = 'durable_queue';
  static const tagline =
      'A durable task orchestration and execution framework for Dart and '
      'Flutter, designed for offline-first and production-grade applications';

  /// The home page's `<title>`.
  static const homeTitle =
      'durable_queue: offline-first task queue and workflow framework for '
      'Flutter and Dart';
  static const description =
      'durable_queue is a persistent task queue for Flutter and Dart. It '
      'queues offline API requests, retries failed calls, keeps background '
      'uploads and offline form submissions, and syncs after restarts and '
      'crashes. Tasks are stored before enqueue returns, can wait for the '
      'network, run in Workmanager jobs, and can be handed to the operating '
      'system so they finish after the app is closed.';
  static const url = 'https://boffincoders.github.io/durable_queue/';
  static const basePath = '/durable_queue/';
  static const repo = 'https://github.com/boffincoders/durable_queue';
  static const pub = 'https://pub.dev/packages/durable_queue';
  static const explainer = 'https://youtu.be/6L7gFN60PmY';
  static const demoGif =
      'https://raw.githubusercontent.com/boffincoders/durable_queue/main/docs/media/durable_queue_demo_android.gif';
  static const iphoneVideo =
      'https://github.com/boffincoders/durable_queue/blob/main/docs/media/durable_queue_demo.mp4';
  static const androidVideo =
      'https://github.com/boffincoders/durable_queue/blob/main/docs/media/durable_queue_demo_android.mp4';
}

/// The maintainer, as boffincoders.com describes itself (structured data,
/// the home page and the footer).
abstract final class Org {
  static const name = 'Boffin Coders';
  static const url = 'https://boffincoders.com';
  static const description =
      'We design and build websites, web applications and mobile apps, and '
      'run their SEO, for businesses and agencies.';
  static const sameAs = [
    'https://www.linkedin.com/company/boffincoders/',
    'https://x.com/boffincoders',
    'https://www.instagram.com/boffincoders/',
    'https://www.facebook.com/boffincoders',
    'https://github.com/boffincoders',
  ];

  /// A link to boffincoders.com, tagged so visits from these docs show up in
  /// analytics.
  static String link(String path, String medium) =>
      '$url$path${path.contains('?') ? '&' : '?'}utm_source=docs&utm_medium=$medium&utm_campaign=durable_queue';
}

/// The Boffin Coders open-source hub, which lists every project.
const hubUrl = 'https://boffincoders.github.io/';

/// Other Boffin Coders open-source docs, linked from the footer and llms.txt.
const sisterSites = [
  (
    name: 'fundamental-analysis',
    url: 'https://boffincoders.github.io/fundamental-analysis/',
    summary:
        'Financial ratios and fundamental analysis for JavaScript and '
        'TypeScript',
  ),
  (
    name: 'ts-netstorageapi-akamai',
    url: 'https://boffincoders.github.io/akamai-netstorageapi-typescript/',
    summary: 'TypeScript client and CLI for the Akamai NetStorage HTTP API',
  ),
];

/// A published package, shown on the home page and in the sidebar.
final class Package {
  const Package(
    this.name,
    this.summary, {
    this.flutter = false,
    this.metaTitle,
    this.metaDescription,
  });

  final String name;
  final String summary;

  /// Overrides the page's `<title>`; the README's heading stays the same.
  final String? metaTitle;

  /// Overrides the page's meta description (by default the README's first
  /// paragraph).
  final String? metaDescription;

  /// Needs the Flutter SDK.
  final bool flutter;

  String get dir => 'packages/$name';
  String get url => 'packages/$name/';
}

const packages = [
  Package(
    'durable_queue',
    'The engine: tasks, retries, priorities, dependencies, rate limits, '
        'gates. Pure Dart, no runtime dependencies.',
    metaTitle:
        'durable_queue: offline-first task queue and workflow framework for '
        'Flutter and Dart',
    metaDescription:
        'Persistent Flutter task queue for offline API requests, failed-call '
        'retries, background uploads, and sync that survives crashes and '
        'restarts.',
  ),
  Package(
    'durable_queue_sqlite',
    'SQLite storage: tasks survive restarts and crashes, on mobile, desktop, '
        'and the web.',
    metaTitle:
        'durable_queue_sqlite: SQLite storage for a Flutter offline queue',
    metaDescription:
        'SQLite storage for a persistent Flutter task queue. Offline API '
        'requests, uploads, and sync survive restarts and crashes, on mobile, '
        'desktop, and web.',
  ),
  Package(
    'durable_queue_hive',
    'Hive storage on hive_ce, for apps that already use Hive.',
    metaTitle: 'durable_queue_hive: Hive storage for a Flutter offline queue',
    metaDescription:
        'Hive storage for a persistent Flutter task queue. Offline requests, '
        'uploads, and sync survive app restarts and crashes, on mobile, '
        'desktop, and web.',
  ),
  Package(
    'durable_queue_drift',
    'drift storage, inside the drift database your app already has.',
    metaTitle: 'durable_queue_drift: drift storage for a Flutter offline queue',
    metaDescription:
        'Drift storage for a persistent Flutter task queue. Keep offline API '
        'requests, uploads, and sync in the drift database your app already '
        'has.',
  ),
  Package(
    'durable_queue_encryption',
    'Encrypts stored payloads and error messages with AES-256-GCM. Wraps any '
        'storage.',
    metaTitle:
        'durable_queue_encryption: encrypted storage for Flutter task queues',
    metaDescription:
        'AES-256-GCM encryption at rest for a Flutter task queue. Encrypts '
        'offline form payloads, API request bodies, and errors in any storage.',
  ),
  Package(
    'durable_queue_dio',
    'Dio integration: HTTP retry rules, Retry-After, idempotency keys, '
        'queued requests.',
    metaTitle:
        'durable_queue_dio: offline Dio requests with retries for Flutter',
    metaDescription:
        'Queue Flutter Dio requests while offline and retry failed API calls, '
        'with Retry-After, idempotency keys, and requests that survive '
        'restarts.',
  ),
  Package(
    'durable_queue_flutter',
    'Starts the queue with the app, pauses it in the background, rebuilds '
        'widgets from stored tasks, and adds a queue inspector screen.',
    flutter: true,
    metaTitle: 'durable_queue_flutter: Flutter widgets, lifecycle, and queue inspector',
    metaDescription:
        'Flutter widgets and app lifecycle for a persistent task queue: start '
        'with the app, pause in the background, and rebuild the UI from queued '
        'work.',
  ),
  Package(
    'durable_queue_connectivity',
    'A network gate: tasks wait while offline and start when the '
        'connection returns.',
    flutter: true,
    metaTitle:
        'durable_queue_connectivity: Flutter offline sync with a network gate',
    metaDescription:
        'Offline network gate for Flutter. Queued API requests and sync wait '
        'while the device is offline, without using retries, until the '
        'connection returns.',
  ),
  Package(
    'durable_queue_transfer',
    'Uploads, downloads, and HTTP requests the operating system finishes '
        'after the app is minimised or closed.',
    flutter: true,
    metaTitle:
        'durable_queue_transfer: Flutter background upload and download that '
        'survive closing the app',
    metaDescription:
        'Flutter background file upload, download, and HTTP requests that the '
        'OS finishes after the app is closed, with queue retries and task '
        'dependencies.',
  ),
  Package(
    'durable_queue_workmanager',
    'Runs the queue from Workmanager background jobs on Android and iOS.',
    flutter: true,
    metaTitle:
        'durable_queue_workmanager: Flutter Workmanager background tasks with '
        'a persistent queue',
    metaDescription:
        'Run a persistent Flutter task queue inside Workmanager jobs on '
        'Android and iOS, so background sync continues while the app is away.',
  ),
  Package(
    'durable_queue_devtools',
    'A DevTools extension: tasks, failures, live activity, and workflows of a '
        'running app.',
    metaTitle: 'durable_queue_devtools: debug a Flutter task queue in DevTools',
    metaDescription:
        'DevTools extension for a persistent Flutter task queue. See queued '
        'tasks, retries, failures, and task workflows of a running app, and '
        'act on them.',
  ),
];

/// A page rendered from a Markdown file in the repository.
final class DocPage {
  const DocPage(
    this.source,
    this.url, {
    required this.section,
    this.title,
    this.metaTitle,
    this.metaDescription,
  });

  /// Path of the Markdown file, relative to the repository root.
  final String source;

  /// Path of the page on the site, ending in `/`.
  final String url;

  /// The sidebar group, also shown above the title.
  final String section;

  /// Overrides the file's first heading in the sidebar.
  final String? title;

  /// Overrides the page's `<title>`.
  final String? metaTitle;

  /// Overrides the page's meta description.
  final String? metaDescription;
}

final docPages = [
  DocPage(
    'docs/quickstart.md',
    'quickstart/',
    section: 'Start here',
    title: 'Quick start',
  ),
  DocPage(
    'packages/durable_queue/README.md',
    'guide/',
    section: 'Start here',
    title: 'Guide',
  ),
  DocPage(
    'examples/durable_queue_demo/README.md',
    'demo/',
    section: 'Start here',
    title: 'Demo app',
  ),
  DocPage(
    'docs/cookbook.md',
    'cookbook/',
    section: 'Start here',
    title: 'Cookbook',
  ),
  DocPage(
    'docs/solutions.md',
    'solutions/',
    section: 'Start here',
    title: 'Solutions',
    metaTitle:
        'Flutter offline API requests, retries, background uploads, and sync',
    metaDescription:
        'How to queue Flutter API requests offline, retry failed calls, '
        'upload files in the background, submit forms offline, and sync '
        'with a persistent task queue.',
  ),
  DocPage(
    'docs/guarantees.md',
    'guarantees/',
    section: 'Trust',
    title: 'Guarantees',
  ),
  DocPage(
    'docs/benchmarks.md',
    'benchmarks/',
    section: 'Trust',
    title: 'Benchmarks',
  ),
  DocPage(
    'docs/compatibility.md',
    'compatibility/',
    section: 'Trust',
    title: 'Compatibility',
  ),
  DocPage(
    'SECURITY.md',
    'security/',
    section: 'Trust',
    title: 'Security policy',
  ),
  DocPage(
    'packages/durable_queue/STORAGE.md',
    'storage-contract/',
    section: 'Reference',
    title: 'Storage contract',
  ),
  DocPage('ROADMAP.md', 'roadmap/', section: 'Reference', title: 'Roadmap'),
  DocPage(
    'CONTRIBUTING.md',
    'contributing/',
    section: 'Reference',
    title: 'Contributing',
  ),
  for (final package in packages)
    DocPage(
      '${package.dir}/README.md',
      package.url,
      section: 'Packages',
      title: package.name,
      metaTitle: package.metaTitle,
      metaDescription: package.metaDescription,
    ),
];

/// Top bar links.
const topNav = [
  ('quickstart/', 'Quick start'),
  ('guide/', 'Guide'),
  ('packages/', 'Packages'),
  ('cookbook/', 'Cookbook'),
  ('solutions/', 'Solutions'),
  ('guarantees/', 'Guarantees'),
  ('benchmarks/', 'Benchmarks'),
];

/// Questions people ask about durable_queue, answered from the docs. Shown on
/// the home page (with FAQPage structured data) and in llms.txt. Answers are
/// HTML with `<code>` only.
const faq = [
  (
    q: 'How do I make uploads survive the app being closed in Flutter?',
    a:
        'Hand them to the operating system with <code>durable_queue_transfer</code>: '
        'in the task\'s handler, call <code>transfers.start(context, UploadTask(...))</code> '
        'on a <code>QueueTransfers</code>. The upload continues while the app is in the '
        'background or closed, and its queue task completes, with the tasks after it, the '
        'next time the app runs. If the user force-quits the app, the system may stop the '
        'upload until the app is opened again; it is restarted or retried then.',
  ),
  (
    q: 'How do I retry failed uploads with exponential backoff in Flutter?',
    a:
        'Enqueue the task with <code>retryPolicy: RetryPolicy.exponential(maxAttempts: 5, '
        'initialDelay: Duration(seconds: 1))</code>. With SQLite or Hive storage the task '
        'is stored before <code>enqueue</code> returns, so its retries continue across '
        'restarts and crashes; a <code>retryIf</code> filter on <code>register</code> '
        'decides which errors are worth retrying.',
  ),
  (
    q: 'How do I queue requests while offline in Flutter?',
    a:
        'Add a network gate from <code>durable_queue_connectivity</code> with '
        '<code>queue.addGate(\'network\', await ConnectivityGate.create())</code>, then '
        'register the task type with <code>requires: {\'network\'}</code> and '
        '<code>deferOn: deferOnConnectionError(\'network\')</code>. Tasks wait while the '
        'device is offline without using attempts, and start as soon as a connection comes '
        'back. To have a request sent even after the app is closed, enqueue a '
        '<code>BackgroundRequest</code> registered with <code>durable_queue_transfer</code>\'s '
        '<code>registerRequests</code>: the operating system sends it.',
  ),
  (
    q: 'How do I send only the latest edit of a record?',
    a:
        'Enqueue each save with the record\'s deduplication key and '
        '<code>onDuplicate: DuplicatePolicy.replace</code>. A save that has not been sent '
        'yet gets the new data instead of a second task. If one is being sent, the new data '
        'is sent right after it, so the server always ends with the latest version.',
  ),
  (
    q: 'How do I run background tasks with Workmanager and a queue?',
    a:
        'Use <code>durable_queue_workmanager</code>: create a <code>QueueBackgroundWork</code> '
        'with <code>openQueue</code> and <code>openLease</code>, call '
        '<code>background.schedule()</code> in <code>main</code> and '
        '<code>background.run(taskName)</code> in Workmanager\'s callback, and run the app\'s '
        'queue through a <code>LeasedQueueRunner</code>. The lease, kept in a file '
        '(<code>FileQueueLease</code>) or in the SQLite database '
        '(<code>SqliteQueueLease</code>), keeps the app and the job from running the queue '
        'at once, and rate limits kept in SQLite still hold in the job. Android runs the jobs at most every 15 minutes, for '
        'up to about 10 minutes; iOS decides when, and gives each about 30 seconds.',
  ),
  (
    q: 'Does durable_queue run each task exactly once?',
    a:
        'No. Every task runs at least once, until it succeeds or its attempts run out. If the '
        'app dies after a handler\'s side effect but before the result is written, the task '
        'runs again, so send the task\'s <code>context.idempotencyKey</code> to your server '
        'and let it drop the repeat.',
  ),
  (
    q: 'How do I encrypt queued data?',
    a:
        'Wrap the storage with <code>durable_queue_encryption</code>: '
        '<code>EncryptedQueueStorage(SqliteQueueStorage.open(path), cipher: '
        'AesGcmCipher(key))</code>, with a 32-byte key from '
        '<code>AesGcmCipher.generateKey()</code> kept in the platform\'s secure storage. '
        'Payloads, error messages, deduplication keys and groups are encrypted with '
        'AES-256-GCM. A task that can no longer be decrypted, for example after its key '
        'was lost, is set aside, so the rest of the queue keeps running.',
  ),
  (
    q: 'Does durable_queue need Flutter?',
    a:
        'No. The core package, <code>durable_queue</code>, is pure Dart with no runtime '
        'dependencies, and runs on Android, iOS, the web and desktop. It compiles to '
        'WebAssembly with <code>dart compile wasm</code>. The Flutter packages '
        'add app lifecycle and widgets, connectivity, background transfers and Workmanager.',
  ),
  (
    q: 'How do I retry a failed API call in Flutter?',
    a:
        'Enqueue it with <code>durable_queue_dio</code>\'s <code>HttpRequestTask</code> and '
        '<code>retryPolicy: RetryPolicy.exponential(...)</code>. With SQLite, drift, or Hive '
        'the request is stored before <code>enqueue</code> returns, so retries continue after '
        'a restart. <code>DioRetryRules</code> chooses which HTTP errors are worth another try '
        'and honours <code>Retry-After</code>. Waiting for the network uses a connectivity gate '
        'and does not spend attempts.',
  ),
  (
    q: 'How do I submit a Flutter form while the device is offline?',
    a:
        'Store the answers as an <code>HttpRequestTask</code> before the submit function returns, '
        'as the offline-form recipe does. A connectivity gate holds it without using an attempt. '
        'A deduplication key makes a second tap return the same task. The idempotency key is sent '
        'as <code>Idempotency-Key</code>, so the server can drop a repeat after a crash.',
  ),
  (
    q: 'How do I sync data offline-first in Flutter?',
    a:
        'Queue each local change. <code>onDuplicate: DuplicatePolicy.replace</code> keeps only the '
        'latest save of a record. The connectivity gate waits while offline, and a rate limit '
        'holds the queue under an API cap. durable_queue is the outbox, the write path next to '
        'your database. It does not merge conflicting edits: a handler that sees HTTP 409 or 412 '
        'decides what to do.',
  ),
  (
    q: 'Is durable_queue a WorkManager alternative?',
    a:
        'No. <code>durable_queue_workmanager</code> runs this persistent queue inside Workmanager '
        'jobs on Android and iOS, with a lease so the app and the job do not run the same tasks. '
        'Use Workmanager alone for a periodic callback with nothing to store. Large uploads belong '
        'in <code>durable_queue_transfer</code>, which hands them to the operating system. Android '
        'runs these jobs at most every 15 minutes; iOS decides when and gives each about 30 seconds.',
  ),
];
