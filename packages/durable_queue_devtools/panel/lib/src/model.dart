/// What the app reports about its queues, read from the JSON replies of
/// durable_queue's DevTools service. Unknown fields and statuses are
/// tolerated, so that a newer durable_queue still works with this panel.
library;

/// The version of the replies this panel understands.
const supportedProtocol = 1;

/// Every status the panel knows, in the order it shows them.
const statuses = [
  'running',
  'pending',
  'waiting',
  'retryScheduled',
  'failed',
  'completed',
  'cancelled',
];

const _finished = {'completed', 'failed', 'cancelled'};

String statusLabel(String status) => switch (status) {
  'retryScheduled' => 'retrying',
  _ => status,
};

/// One queue in the connected app.
final class QueueRef {
  const QueueRef({
    required this.isolateId,
    required this.id,
    required this.label,
    required this.isolateName,
    required this.runState,
    required this.maxConcurrentTasks,
  });

  factory QueueRef.fromJson(
    Map<String, dynamic> json, {
    required String isolateId,
    required String isolateName,
  }) => QueueRef(
    isolateId: isolateId,
    isolateName: isolateName,
    id: json['id'] as int,
    label: json['label'] as String?,
    runState: json['runState'] as String? ?? 'unknown',
    maxConcurrentTasks: json['maxConcurrentTasks'] as int? ?? 1,
  );

  final String isolateId;
  final String isolateName;
  final int id;
  final String? label;
  final String runState;
  final int maxConcurrentTasks;

  String get title => label ?? 'Queue $id';

  bool isSameQueue(QueueRef? other) =>
      other != null && other.id == id && other.isolateId == isolateId;
}

/// A task as shown in the list and in the workflow.
class TaskRow {
  TaskRow(this.json);

  final Map<String, dynamic> json;

  String get id => json['id'] as String;
  String get type => json['type'] as String;
  String get status => json['status'] as String;
  int get attempts => json['attempts'] as int? ?? 0;
  int get maxAttempts => json['maxAttempts'] as int? ?? 1;
  String? get group => json['group'] as String?;
  int get priority => json['priority'] as int? ?? 0;
  bool get held => json['held'] == true;
  bool get handedOff => json['handedOff'] == true;
  double? get progress => (json['progress'] as num?)?.toDouble();
  DateTime? get createdAt => _time(json['createdAt']);
  DateTime? get updatedAt => _time(json['updatedAt']);
  DateTime? get nextAttemptAt => _time(json['nextAttemptAt']);
  String? get error => json['error'] as String?;
  List<String> get dependsOn =>
      (json['dependsOn'] as List?)?.cast<String>() ?? const [];

  bool get isFinished => _finished.contains(status);
  bool get canRetry => status == 'failed' || status == 'cancelled';
}

/// A task with everything the details show.
final class TaskDetails extends TaskRow {
  TaskDetails(super.json);

  String? get deduplicationKey => json['deduplicationKey'] as String?;
  String? get idempotencyKey => json['idempotencyKey'] as String?;
  DateTime? get expiresAt => _time(json['expiresAt']);
  int get payloadVersion => json['payloadVersion'] as int? ?? 1;
  bool get cancelRequested => json['cancelRequested'] == true;
  String? get onDependencyFailure => json['onDependencyFailure'] as String?;

  List<FailureRow> get failures => [
    for (final failure in json['failures'] as List? ?? const [])
      FailureRow((failure as Map).cast()),
  ];

  bool get hasPayload => json.containsKey('payload');
  Object? get payload => json['payload'];
}

final class FailureRow {
  FailureRow(this.json);

  final Map<String, dynamic> json;

  int get attempt => json['attempt'] as int? ?? 0;
  String get error => json['error'] as String? ?? '';
  String? get stackTrace => json['stackTrace'] as String?;
  DateTime? get failedAt => _time(json['failedAt']);
}

/// Every task connected to one task through dependencies.
final class Workflow {
  const Workflow({
    required this.tasks,
    required this.missing,
    required this.cut,
  });

  factory Workflow.fromJson(Map<String, dynamic> json) => Workflow(
    tasks: [
      for (final task in json['tasks'] as List) TaskRow((task as Map).cast()),
    ],
    missing: (json['missing'] as List).cast<String>(),
    cut: json['cut'] == true,
  );

  final List<TaskRow> tasks;

  /// Dependencies that are no longer stored.
  final List<String> missing;

  /// Whether the app left tasks out because there are too many.
  final bool cut;
}

/// Something a queue did.
final class ActivityEntry {
  ActivityEntry(this.json);

  final Map<String, dynamic> json;

  String get kind => json['kind'] as String;
  String get taskId => json['taskId'] as String;
  String get taskType => json['taskType'] as String;
  DateTime? get at => _time(json['at']);
  String? get detail => json['detail'] as String?;
}

/// Activity of one queue, collected for a moment by the app.
final class ActivityBatch {
  const ActivityBatch({
    required this.isolateId,
    required this.queueId,
    required this.entries,
    required this.dropped,
  });

  final String isolateId;
  final int queueId;
  final List<ActivityEntry> entries;

  /// Entries the app left out because there were too many.
  final int dropped;
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// The first characters of a generated id; other ids stay readable.
String shortId(String id) => id.length > 24 ? id.substring(0, 8) : id;

String clockTime(DateTime? time) {
  if (time == null) return '—';
  String two(int n) => '$n'.padLeft(2, '0');
  final clock = '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  final now = DateTime.now();
  final today =
      time.year == now.year && time.month == now.month && time.day == now.day;
  return today
      ? clock
      : '${time.year}-${two(time.month)}-${two(time.day)} $clock';
}
