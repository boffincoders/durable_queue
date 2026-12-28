import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'status_style.dart';

/// Where each task of a workflow is drawn: a column per step, so that every
/// task is to the right of all it depends on.
final class WorkflowLayout {
  WorkflowLayout._(this.columns, this.positions);

  factory WorkflowLayout.of(Workflow workflow) {
    final byId = {for (final task in workflow.tasks) task.id: task};
    final steps = <String, int>{};
    // Dependencies first, without recursion: a chain can have hundreds of
    // tasks. Stored dependencies cannot form a cycle; if one appears anyway,
    // `open` stops it.
    for (final task in workflow.tasks) {
      final stack = [task.id];
      final open = <String>{};
      while (stack.isNotEmpty) {
        final id = stack.last;
        if (steps.containsKey(id)) {
          stack.removeLast();
          continue;
        }
        final dependencies = byId[id]?.dependsOn ?? const <String>[];
        final unknown = open.add(id)
            ? dependencies.where((d) => !steps.containsKey(d)).toList()
            : const <String>[];
        if (unknown.isNotEmpty) {
          stack.addAll(unknown);
          continue;
        }
        steps[id] = dependencies.fold(
          0,
          (step, d) => max(step, (steps[d] ?? -1) + 1),
        );
        stack.removeLast();
      }
    }
    final columns = <List<String>>[];
    for (final id in [
      ...workflow.missing,
      for (final task in workflow.tasks) task.id,
    ]) {
      final step = steps[id] ?? 0;
      while (columns.length <= step) {
        columns.add([]);
      }
      if (!columns[step].contains(id)) columns[step].add(id);
    }
    return WorkflowLayout._(columns, {
      for (final (x, column) in columns.indexed)
        for (final (y, id) in column.indexed) id: (x, y),
    });
  }

  final List<List<String>> columns;

  /// The column and row of each id.
  final Map<String, (int, int)> positions;

  static const node = Size(160, 58);
  static const gap = Size(48, 16);
  static const margin = 16.0;

  Size get size => Size(
    margin * 2 +
        columns.length * node.width +
        max(0, columns.length - 1) * gap.width,
    margin * 2 +
        columns.fold(
          0.0,
          (height, column) => max(
            height,
            column.length * node.height + (column.length - 1) * gap.height,
          ),
        ),
  );

  Rect rectOf(String id) {
    final (x, y) = positions[id]!;
    final column = columns[x].length * (node.height + gap.height) - gap.height;
    final top = (size.height - column) / 2;
    return Offset(
          margin + x * (node.width + gap.width),
          top + y * (node.height + gap.height),
        ) &
        node;
  }
}

/// The tasks connected to the selected one, and what waits for what.
class WorkflowView extends StatefulWidget {
  const WorkflowView({
    super.key,
    required this.workflow,
    required this.selectedId,
    required this.onSelect,
  });

  final Workflow workflow;
  final String? selectedId;
  final void Function(String id) onSelect;

  @override
  State<WorkflowView> createState() => _WorkflowViewState();
}

class _WorkflowViewState extends State<WorkflowView> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workflow = widget.workflow;
    if (workflow.tasks.length == 1 && workflow.missing.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'This task has no dependencies, and no task waits for it.',
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedColor(context)),
          ),
        ),
      );
    }
    final layout = WorkflowLayout.of(workflow);
    final done = workflow.tasks.where((t) => t.status == 'completed').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            '$done of ${workflow.tasks.length} tasks completed'
            '${workflow.cut ? '. Too many to show all of them' : ''}',
            style: TextStyle(color: mutedColor(context), fontSize: 12),
          ),
        ),
        Expanded(
          child: Scrollbar(
            controller: _horizontal,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                controller: _vertical,
                child: CustomPaint(
                  painter: _Arrows(
                    workflow,
                    layout,
                    line: mutedColor(context).withValues(alpha: 0.6),
                    blocked: statusColor(context, 'failed'),
                  ),
                  child: SizedBox.fromSize(
                    size: layout.size,
                    child: Stack(
                      children: [
                        for (final task in workflow.tasks)
                          Positioned.fromRect(
                            rect: layout.rectOf(task.id),
                            child: _Node(
                              task: task,
                              selected: task.id == widget.selectedId,
                              onTap: () => widget.onSelect(task.id),
                            ),
                          ),
                        for (final id in workflow.missing)
                          Positioned.fromRect(
                            rect: layout.rectOf(id),
                            child: _MissingNode(id),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({
    required this.task,
    required this.selected,
    required this.onTap,
  });

  final TaskRow task;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, task.status);
    return Tooltip(
      message: task.id,
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color, width: selected ? 2.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  task.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                StatusBadge(task),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MissingNode extends StatelessWidget {
  const _MissingNode(this.id);

  final String id;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: mutedColor(context).withValues(alpha: 0.4)),
    ),
    child: Text(
      '${shortId(id)}\nno longer stored',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: mutedColor(context), fontSize: 12),
    ),
  );
}

class _Arrows extends CustomPainter {
  _Arrows(
    this.workflow,
    this.layout, {
    required this.line,
    required this.blocked,
  });

  final Workflow workflow;
  final WorkflowLayout layout;
  final Color line;
  final Color blocked;

  @override
  void paint(Canvas canvas, Size size) {
    final statuses = {for (final t in workflow.tasks) t.id: t.status};
    for (final task in workflow.tasks) {
      for (final dependency in task.dependsOn) {
        if (!layout.positions.containsKey(dependency)) continue;
        final from = layout.rectOf(dependency).centerRight;
        final to = layout.rectOf(task.id).centerLeft;
        final status = statuses[dependency];
        final paint = Paint()
          ..color = status == 'failed' || status == 'cancelled' ? blocked : line
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke;
        final middle = (to.dx - from.dx) / 2;
        canvas.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..cubicTo(
              from.dx + middle,
              from.dy,
              to.dx - middle,
              to.dy,
              to.dx - 5,
              to.dy,
            ),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(to.dx, to.dy)
            ..lineTo(to.dx - 7, to.dy - 4)
            ..lineTo(to.dx - 7, to.dy + 4)
            ..close(),
          paint..style = PaintingStyle.fill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Arrows old) =>
      old.workflow != workflow || old.line != line;
}
