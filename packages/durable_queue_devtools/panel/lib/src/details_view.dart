import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'panel_controller.dart';
import 'status_style.dart';
import 'workflow_view.dart';

/// The selected task: what can be done with it, its details, and the
/// workflow it belongs to.
class DetailsView extends StatelessWidget {
  const DetailsView({
    super.key,
    required this.controller,
    this.showBack = false,
  });

  final PanelController controller;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final details = controller.details;
    final workflow = controller.workflow;
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
            child: Row(
              children: [
                if (showBack)
                  IconButton(
                    tooltip: 'Back to the list',
                    onPressed: () => controller.selectTask(null),
                    icon: const Icon(Icons.arrow_back, size: 18),
                  ),
                Expanded(
                  child: Text(
                    details?.type ?? shortId(controller.selectedId ?? ''),
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (details != null) StatusBadge(details),
                if (!showBack)
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => controller.selectTask(null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ],
            ),
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              const Tab(height: 36, text: 'Details'),
              Tab(
                height: 36,
                text: workflow == null || workflow.tasks.length < 2
                    ? 'Workflow'
                    : 'Workflow (${workflow.tasks.length})',
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                details == null
                    ? const SizedBox()
                    : _Details(controller, details),
                workflow == null
                    ? const SizedBox()
                    : WorkflowView(
                        workflow: workflow,
                        selectedId: controller.selectedId,
                        onSelect: controller.selectTask,
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.controller, this.task);

  final PanelController controller;
  final TaskDetails task;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text(
          'Its record is removed from the app\'s storage. This cannot be '
          'undone.\n\n${task.type} ${task.id}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await controller.act('delete', id: task.id);
  }

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: FontWeight.w600);
    Widget button(String label, String action) => OutlinedButton(
      onPressed: () => controller.act(action, id: task.id),
      child: Text(label),
    );
    final facts = <(String, String?)>[
      ('Id', task.id),
      ('Attempts', '${task.attempts} of ${task.maxAttempts}'),
      ('Group', task.group),
      ('Priority', task.priority == 0 ? null : '${task.priority}'),
      ('Created', clockTime(task.createdAt)),
      ('Last change', clockTime(task.updatedAt)),
      (
        'Next attempt',
        task.isFinished || task.nextAttemptAt == null
            ? null
            : clockTime(task.nextAttemptAt),
      ),
      ('Expires', task.expiresAt == null ? null : clockTime(task.expiresAt)),
      ('Deduplication key', task.deduplicationKey),
      ('Idempotency key', task.idempotencyKey),
      (
        'If a dependency fails',
        task.dependsOn.isEmpty ? null : task.onDependencyFailure,
      ),
      ('Handed off', task.handedOff ? 'yes, work runs outside the app' : null),
      ('Cancellation', task.cancelRequested ? 'requested' : null),
      ('Payload version', '${task.payloadVersion}'),
    ];
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (task.canRetry) button('Retry', 'retry'),
              if (!task.isFinished && !task.held) button('Hold', 'hold'),
              if (task.held) button('Release', 'release'),
              if (!task.isFinished && !task.cancelRequested)
                button('Cancel', 'cancel'),
              if (task.isFinished)
                OutlinedButton(
                  onPressed: () => _delete(context),
                  child: const Text('Delete…'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final (name, value) in facts)
            if (value != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 140,
                      child: Text(
                        name,
                        style: TextStyle(color: mutedColor(context)),
                      ),
                    ),
                    Expanded(child: Text(value)),
                  ],
                ),
              ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Payload', style: heading),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () =>
                    controller.showPayload(!controller.payloadShown),
                child: Text(controller.payloadShown ? 'Hide' : 'Show'),
              ),
            ],
          ),
          if (task.hasPayload)
            _Code(const JsonEncoder.withIndent('  ').convert(task.payload))
          else
            Text(
              'Hidden, because it may contain personal data.',
              style: TextStyle(color: mutedColor(context), fontSize: 12),
            ),
          if (task.failures.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              task.failures.length == 1 ? 'Failure' : 'Failures, newest first',
              style: heading,
            ),
            for (final failure in task.failures.reversed) _Failure(failure),
          ],
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure(this.failure);

  final FailureRow failure;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Attempt ${failure.attempt}, ${clockTime(failure.failedAt)}',
          style: TextStyle(color: mutedColor(context), fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          failure.error,
          style: TextStyle(color: statusColor(context, 'failed')),
        ),
        if (failure.stackTrace case final trace? when trace.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _Code(trace.trimRight()),
          ),
      ],
    ),
  );
}

class _Code extends StatelessWidget {
  const _Code(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(maxHeight: 320),
    decoration: BoxDecoration(
      color: mutedColor(context).withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(10),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'RobotoMono',
          package: 'devtools_app_shared',
          fontFamilyFallback: ['monospace'],
          fontSize: 12,
          height: 1.4,
        ),
      ),
    ),
  );
}
