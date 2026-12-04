import 'package:durable_queue/durable_queue.dart';
import 'package:flutter/widgets.dart';

import '../widgets.dart';
import 'queue_inspector_controller.dart';

/// A screen for looking inside a queue while debugging or supporting users:
/// task counts per status, a list of tasks, their failures, and buttons to
/// retry, cancel, hold, release, or delete them.
///
/// ```dart
/// Navigator.of(context).push(
///   PageRouteBuilder(pageBuilder: (_, _, _) => QueueInspector(queue: queue)),
/// );
/// ```
///
/// Tap a status to list only those tasks, and a task to see its details and
/// actions. It updates as the queue changes.
///
/// * [queue] defaults to the one of the nearest [DurableQueueScope].
/// * [group] limits it to one group.
/// * Payloads are hidden unless [showPayloads] is true: they can hold
///   personal data. Error messages and keys are shown.
/// * It uses only `package:flutter/widgets.dart`, so it fits any app, and
///   needs a bounded height, such as a page or an [Expanded].
///
/// Each update reads the counts and the listed tasks from storage; see
/// [QueueInspectorController]. Keep it out of the screens of a release
/// build unless you mean to offer it, for example in a support menu.
class QueueInspector extends StatefulWidget {
  /// Creates an inspector.
  const QueueInspector({
    super.key,
    this.queue,
    this.group,
    this.showPayloads = false,
    this.maxTasks = 200,
  });

  /// The queue to inspect, or null for [DurableQueueScope.of].
  final DurableQueue? queue;

  /// Only this group, or every task when null.
  final String? group;

  /// Whether task payloads are shown in the details.
  final bool showPayloads;

  /// The most tasks listed.
  final int maxTasks;

  @override
  State<QueueInspector> createState() => _QueueInspectorState();
}

class _QueueInspectorState extends State<QueueInspector> {
  QueueInspectorController? _controller;
  final _expanded = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _connect();
  }

  @override
  void didUpdateWidget(QueueInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.queue, widget.queue) ||
        oldWidget.group != widget.group ||
        oldWidget.maxTasks != widget.maxTasks) {
      _connect(force: true);
    }
  }

  void _connect({bool force = false}) {
    final queue = widget.queue ?? DurableQueueScope.of(context);
    final current = _controller;
    if (!force && current != null && identical(current.queue, queue)) return;
    current?.dispose();
    _expanded.clear();
    final controller = _controller = QueueInspectorController(
      queue,
      group: widget.group,
      maxTasks: widget.maxTasks,
    );
    controller.start();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final colors = _Colors.of(context);
    return DefaultTextStyle(
      style: TextStyle(fontSize: 14, height: 1.35, color: colors.text),
      child: ColoredBox(
        color: colors.background,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(controller: controller, colors: colors),
              if (controller.message case final message?)
                _Note(text: message, colors: colors),
              if (controller.error case final error?)
                _Note(text: 'Could not read the queue: $error', colors: colors),
              Expanded(child: _list(controller, colors)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(QueueInspectorController controller, _Colors colors) {
    final tasks = controller.tasks;
    if (tasks.isEmpty) {
      return Center(
        child: Text(
          controller.loading ? 'Loading…' : 'No tasks',
          style: TextStyle(color: colors.muted),
        ),
      );
    }
    final cut = controller.matching - tasks.length;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: tasks.length + (cut > 0 ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == tasks.length) {
          return _Note(
            text: '$cut more not shown. Select a status to narrow the list.',
            colors: colors,
          );
        }
        final task = tasks[index];
        final open = _expanded.contains(task.id);
        return _TaskTile(
          task: task,
          open: open,
          showPayload: widget.showPayloads,
          controller: controller,
          colors: colors,
          onTap: () => setState(() {
            if (!_expanded.remove(task.id)) _expanded.add(task.id);
          }),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller, required this.colors});

  final QueueInspectorController controller;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    final counts = controller.counts;
    final total = counts.values.fold(0, (a, b) => a + b);
    final failed = counts[TaskStatus.failed] ?? 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    controller.group == null
                        ? 'Queue inspector'
                        : 'Queue inspector · ${controller.group}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              _Button(
                label: 'Refresh',
                colors: colors,
                onTap: controller.loading ? null : controller.refresh,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusChip(
                label: 'All',
                count: total,
                color: colors.text,
                selected: controller.filter == null,
                colors: colors,
                onTap: () => controller.select(null),
              ),
              for (final status in _order)
                _StatusChip(
                  label: _label(status),
                  count: counts[status] ?? 0,
                  color: colors.status(status),
                  selected: controller.filter == status,
                  colors: colors,
                  onTap: () => controller.select(status),
                ),
            ],
          ),
          if (failed > 0) ...[
            const SizedBox(height: 12),
            _Button(
              label: 'Retry $failed failed',
              colors: colors,
              onTap: controller.retryFailed,
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.open,
    required this.showPayload,
    required this.controller,
    required this.colors,
    required this.onTap,
  });

  final StoredTask task;
  final bool open;
  final bool showPayload;
  final QueueInspectorController controller;
  final _Colors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final failure = task.lastFailure?.error.split('\n').first;
    final tags = [
      if (task.held) 'held',
      if (task.isHandedOff) 'handed off',
      if (task.cancelRequested) 'cancelling',
    ];
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Dot(color: colors.status(task.status)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.type,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${_label(task.status)} · ${task.attempts}/'
              '${task.retryPolicy.maxAttempts}',
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 18, top: 2),
          child: Text(
            [
              _short(task.id),
              ...tags,
              if (task.nextAttemptAt case final at?
                  when at.isBefore(StoredTask.heldNextAttemptAt))
                'next ${_time(at)}',
              'changed ${_time(task.updatedAt)}',
            ].join(' · '),
            style: TextStyle(color: colors.muted, fontSize: 12),
          ),
        ),
        if (failure != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18, top: 2),
            child: Text(
              failure,
              maxLines: open ? null : 1,
              overflow: open ? null : TextOverflow.ellipsis,
              style: TextStyle(color: colors.error, fontSize: 12),
            ),
          ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: open ? colors.surface : null,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: '${task.type}, ${_label(task.status)}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: summary,
            ),
          ),
          if (open) ...[
            const SizedBox(height: 10),
            _Details(task: task, showPayload: showPayload, colors: colors),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: _actions()),
          ],
        ],
      ),
    );
  }

  List<Widget> _actions() {
    final status = task.status;
    return [
      if (status == TaskStatus.failed || status == TaskStatus.cancelled)
        _Button(
          label: 'Retry',
          colors: colors,
          onTap: () => controller.retry(task.id),
        ),
      if (status.isActive && !task.cancelRequested)
        _Button(
          label: 'Cancel',
          colors: colors,
          onTap: () => controller.cancel(task.id),
        ),
      if (status.isActive && !task.held && !task.cancelRequested)
        _Button(
          label: 'Hold',
          colors: colors,
          onTap: () => controller.hold(task.id),
        ),
      if (task.held)
        _Button(
          label: 'Release',
          colors: colors,
          onTap: () => controller.release(task.id),
        ),
      if (status.isTerminal)
        _Button(
          label: 'Delete',
          colors: colors,
          onTap: () => controller.delete(task.id),
        ),
    ];
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.task,
    required this.showPayload,
    required this.colors,
  });

  final StoredTask task;
  final bool showPayload;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('Id', task.id),
      ('Type', '${task.type} (payload version ${task.payloadVersion})'),
      ('Status', _label(task.status)),
      ('Attempts', '${task.attempts} of ${task.retryPolicy.maxAttempts}'),
      ('Created', _time(task.createdAt)),
      ('Changed', _time(task.updatedAt)),
      if (task.nextAttemptAt case final at?)
        (
          'Next attempt',
          at.isBefore(StoredTask.heldNextAttemptAt) ? _time(at) : 'held',
        ),
      if (task.releaseAt case final at?) ('Starts after release', _time(at)),
      if (task.expiresAt case final at?) ('Expires', _time(at)),
      if (task.priority != 0) ('Priority', '${task.priority}'),
      if (task.group case final group?) ('Group', group),
      if (task.dependsOn.isNotEmpty) ('Waits for', task.dependsOn.join(', ')),
      if (task.deduplicationKey case final key?) ('Deduplication key', key),
      if (task.idempotencyKey case final key?) ('Idempotency key', key),
      if (task.handOffReference case final ref?) ('Handed off as', ref),
      (
        'Payload',
        showPayload
            ? '${task.payload}'
            : 'hidden (QueueInspector.showPayloads)',
      ),
    ];
    final failures = task.failures.isNotEmpty
        ? task.failures
        : [?task.lastFailure];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 140,
                  child: Text(
                    name,
                    style: TextStyle(color: colors.muted, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Text(value, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        for (final failure in failures.reversed)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Attempt ${failure.attempt} failed ${_time(failure.failedAt)}:\n'
              '${failure.error}',
              style: TextStyle(color: colors.error, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final _Colors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $count',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? colors.surface : null,
            border: Border.all(color: selected ? color : colors.line),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(color: color),
              const SizedBox(width: 6),
              Text('$label '),
              Text(
                '$count',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.colors, this.onTap});

  final String label;
  final _Colors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: colors.line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: enabled ? colors.accent : colors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.colors});

  final String text;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Text(text, style: TextStyle(color: colors.muted, fontSize: 13)),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Light or dark colors, following the platform brightness.
final class _Colors {
  const _Colors._({
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.line,
    required this.accent,
    required this.error,
    required this.dark,
  });

  factory _Colors.of(BuildContext context) {
    final dark =
        (MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light) ==
        Brightness.dark;
    return dark
        ? const _Colors._(
            background: Color(0xFF16171B),
            surface: Color(0xFF22242A),
            text: Color(0xFFECEDF0),
            muted: Color(0xFFA4A7B0),
            line: Color(0xFF34363D),
            accent: Color(0xFF8AB4FF),
            error: Color(0xFFFF9A8F),
            dark: true,
          )
        : const _Colors._(
            background: Color(0xFFFFFFFF),
            surface: Color(0xFFF3F4F7),
            text: Color(0xFF1B1C20),
            muted: Color(0xFF5E616B),
            line: Color(0xFFDCDEE3),
            accent: Color(0xFF1D5FD6),
            error: Color(0xFFB3261E),
            dark: false,
          );
  }

  final Color background;
  final Color surface;
  final Color text;
  final Color muted;
  final Color line;
  final Color accent;
  final Color error;
  final bool dark;

  Color status(TaskStatus status) => switch (status) {
    TaskStatus.pending =>
      dark ? const Color(0xFF8AB4FF) : const Color(0xFF1D5FD6),
    TaskStatus.running =>
      dark ? const Color(0xFFC6A0FF) : const Color(0xFF7B3FE4),
    TaskStatus.retryScheduled =>
      dark ? const Color(0xFFFFC870) : const Color(0xFFB26A00),
    TaskStatus.waiting => muted,
    TaskStatus.completed =>
      dark ? const Color(0xFF7DD99A) : const Color(0xFF1E7F3C),
    TaskStatus.failed => error,
    TaskStatus.cancelled =>
      dark ? const Color(0xFF8C8F98) : const Color(0xFF80838C),
  };
}

const _order = [
  TaskStatus.pending,
  TaskStatus.running,
  TaskStatus.retryScheduled,
  TaskStatus.waiting,
  TaskStatus.completed,
  TaskStatus.failed,
  TaskStatus.cancelled,
];

String _label(TaskStatus status) => switch (status) {
  TaskStatus.pending => 'Pending',
  TaskStatus.running => 'Running',
  TaskStatus.retryScheduled => 'Retry scheduled',
  TaskStatus.waiting => 'Waiting',
  TaskStatus.completed => 'Completed',
  TaskStatus.failed => 'Failed',
  TaskStatus.cancelled => 'Cancelled',
};

String _short(String id) => id.length > 8 ? id.substring(0, 8) : id;

String _time(DateTime time) {
  final local = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}
