import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'details_view.dart';
import 'model.dart';
import 'panel_controller.dart';
import 'status_style.dart';

/// The whole panel: the queue at the top, its tasks on the left, and the
/// selected task on the right. In a narrow window, such as an editor's side
/// bar, the selected task covers the list.
class QueuePanel extends StatelessWidget {
  const QueuePanel({super.key, required this.controller});

  final PanelController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.scanned) {
        return const Center(child: CircularProgressIndicator());
      }
      if (controller.queue == null) return _NoQueue(controller);
      return _CompactControls(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(controller),
            if (controller.paused)
              const _Notice(
                'The app is paused, for example at a breakpoint. The panel '
                'updates when it continues.',
              ),
            if (controller.error case final error?) _Notice(error, error: true),
            if (controller.message case final message?) _Notice(message),
            const Divider(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final selected = controller.selectedId != null;
                  if (constraints.maxWidth < 720) {
                    return selected
                        ? DetailsView(controller: controller, showBack: true)
                        : _Main(controller);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: _Main(controller)),
                      const VerticalDivider(width: 1),
                      Expanded(
                        flex: 6,
                        child: selected
                            ? DetailsView(controller: controller)
                            : Center(
                                child: Text(
                                  'Select a task to see its details and workflow',
                                  style: TextStyle(color: mutedColor(context)),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Smaller text on buttons, tabs, and fields, like the rest of DevTools.
class _CompactControls extends StatelessWidget {
  const _CompactControls({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(fontSize: 12);
    const style = ButtonStyle(
      textStyle: WidgetStatePropertyAll(text),
      visualDensity: VisualDensity.compact,
    );
    return Theme(
      data: Theme.of(context).copyWith(
        outlinedButtonTheme: const OutlinedButtonThemeData(style: style),
        textButtonTheme: const TextButtonThemeData(style: style),
        segmentedButtonTheme: const SegmentedButtonThemeData(style: style),
        tabBarTheme: Theme.of(context).tabBarTheme
            .copyWith(labelStyle: text, unselectedLabelStyle: text),
      ),
      child: child,
    );
  }
}

class _NoQueue extends StatelessWidget {
  const _NoQueue(this.controller);

  final PanelController controller;

  @override
  Widget build(BuildContext context) {
    final (title, text) = switch (controller) {
      PanelController(:final error?) => ('Could not read the app', error),
      PanelController(paused: true) => (
        'The app is paused',
        'It may be stopped at a breakpoint. Its queues appear when it '
            'continues.',
      ),
      PanelController(newer: true) => (
        'This panel is too old',
        'The app uses a newer durable_queue. Update durable_queue_devtools.',
      ),
      _ => (
        'No open queue in this app',
        'A queue appears here once the app creates its DurableQueue. This '
            'needs durable_queue 1.2.0 or later, and a debug or profile '
            'build.',
      ),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Text(
      text,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12,
        color: error ? statusColor(context, 'failed') : mutedColor(context),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.controller);

  final PanelController controller;

  @override
  Widget build(BuildContext context) {
    final queue = controller.queue!;
    final running = queue.runState == 'running';
    final failed = controller.counts['failed'] ?? 0;
    final manyIsolates =
        controller.queues.map((q) => q.isolateId).toSet().length > 1;
    String name(QueueRef q) =>
        manyIsolates ? '${q.title} (${q.isolateName})' : q.title;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (controller.queues.length > 1)
            PopupMenuButton<QueueRef>(
              tooltip: 'Choose a queue',
              onSelected: controller.selectQueue,
              itemBuilder: (_) => [
                for (final other in controller.queues)
                  PopupMenuItem(value: other, child: Text(name(other))),
              ],
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name(queue),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 18),
                ],
              ),
            )
          else
            Text(
              name(queue),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          Text(
            '${queue.runState}, up to ${queue.maxConcurrentTasks} at once',
            style: TextStyle(color: mutedColor(context), fontSize: 12),
          ),
          if (running)
            OutlinedButton.icon(
              onPressed: () => controller.act('pause'),
              icon: const Icon(Icons.pause, size: 16),
              label: const Text('Pause'),
            ),
          if (queue.runState == 'paused')
            OutlinedButton.icon(
              onPressed: () => controller.act('resume'),
              icon: const Icon(Icons.play_arrow, size: 16),
              label: const Text('Resume'),
            ),
          if (failed > 0)
            OutlinedButton.icon(
              onPressed: () => controller.act('retryFailed'),
              icon: const Icon(Icons.replay, size: 16),
              label: Text('Retry failed ($failed)'),
            ),
          IconButton(
            tooltip: 'Read again',
            onPressed: controller.read,
            icon: const Icon(Icons.refresh, size: 18),
          ),
        ],
      ),
    );
  }
}

class _Main extends StatefulWidget {
  const _Main(this.controller);

  final PanelController controller;

  @override
  State<_Main> createState() => _MainState();
}

class _MainState extends State<_Main> {
  late final _search = TextEditingController(text: widget.controller.search);
  Timer? _typing;
  var _activity = false;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Tasks')),
                  ButtonSegment(value: true, label: Text('Activity')),
                ],
                selected: {_activity},
                onSelectionChanged: (value) =>
                    setState(() => _activity = value.single),
              ),
              const SizedBox(width: 12),
              if (_activity)
                TextButton(
                  onPressed: controller.activity.isEmpty
                      ? null
                      : controller.clearActivity,
                  child: const Text('Clear'),
                )
              else
                Expanded(
                  child: TextField(
                    controller: _search,
                    textAlignVertical: TextAlignVertical.center,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search, size: 16),
                      hintText: 'Search id, type, or group',
                    ),
                    onChanged: (text) {
                      _typing?.cancel();
                      _typing = Timer(
                        const Duration(milliseconds: 250),
                        () => controller.setSearch(text),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        if (!_activity) _Filters(controller),
        Expanded(
          child: _activity ? _ActivityList(controller) : _TaskList(controller),
        ),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters(this.controller);

  final PanelController controller;

  @override
  Widget build(BuildContext context) {
    final counts = controller.counts;
    int sum(Iterable<String> names) =>
        names.fold(0, (sum, name) => sum + (counts[name] ?? 0));
    final choices = [
      (null, 'all', sum(counts.keys)),
      (
        'active',
        'active',
        sum(const ['running', 'pending', 'waiting', 'retryScheduled']),
      ),
      for (final status in statuses)
        (status, statusLabel(status), counts[status] ?? 0),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (value, label, count) in choices)
            ChoiceChip(
              label: Text('$label $count'),
              labelStyle: const TextStyle(fontSize: 12),
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              selected: controller.filter == value,
              onSelected: (_) => controller.setFilter(value),
            ),
        ],
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList(this.controller);

  final PanelController controller;

  @override
  Widget build(BuildContext context) {
    final tasks = controller.tasks;
    if (tasks.isEmpty) {
      return Center(
        child: Text(
          controller.loaded ? 'No matching tasks' : 'Reading tasks…',
          style: TextStyle(color: mutedColor(context)),
        ),
      );
    }
    final cut = controller.matching > tasks.length;
    return ListView.builder(
      itemCount: tasks.length + (cut ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == tasks.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'The ${tasks.length} newest of '
              '${controller.matching} tasks. Filter or search for others.',
              style: TextStyle(color: mutedColor(context), fontSize: 12),
            ),
          );
        }
        final task = tasks[index];
        return _TaskTile(
          task: task,
          selected: task.id == controller.selectedId,
          onTap: () => controller.selectTask(task.id),
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.selected,
    required this.onTap,
  });

  final TaskRow task;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: mutedColor(context), fontSize: 12);
    return Material(
      color: selected
          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: task.type,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        children: [
                          TextSpan(
                            text: '  ${shortId(task.id)}',
                            style: muted.copyWith(fontWeight: FontWeight.w400),
                          ),
                          if (task.group case final group?)
                            TextSpan(
                              text: '  in $group',
                              style: muted.copyWith(
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(task),
                  const SizedBox(width: 8),
                  Text(clockTime(task.updatedAt), style: muted),
                ],
              ),
              if (task.progress case final progress?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LinearProgressIndicator(value: progress),
                ),
              if (task.error case final error? when task.status != 'completed')
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Attempt ${task.attempts} of ${task.maxAttempts}: $error',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  const _ActivityList(this.controller);

  final PanelController controller;

  @override
  Widget build(BuildContext context) {
    final entries = controller.activity;
    final muted = TextStyle(color: mutedColor(context), fontSize: 12);
    if (entries.isEmpty) {
      return Center(
        child: Text(
          'Nothing has happened since you opened the panel',
          style: muted,
        ),
      );
    }
    final dropped = controller.droppedActivity;
    return ListView.builder(
      itemCount: entries.length + (dropped > 0 ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '$dropped entries were left out while the queue was busy.',
              style: muted,
            ),
          );
        }
        final entry = entries[index];
        return InkWell(
          onTap: () => controller.selectTask(entry.taskId),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${clockTime(entry.at)}  ', style: muted),
                  TextSpan(
                    text: statusLabel(entry.kind),
                    style: TextStyle(color: statusColor(context, entry.kind)),
                  ),
                  TextSpan(text: '  ${entry.taskType}'),
                  TextSpan(
                    text:
                        '  ${shortId(entry.taskId)}'
                        '${entry.detail == null ? '' : '  ${entry.detail}'}',
                    style: muted,
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      },
    );
  }
}
