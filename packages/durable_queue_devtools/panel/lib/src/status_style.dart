import 'package:material_ui/material_ui.dart';

import 'model.dart';

Color statusColor(BuildContext context, String status) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (status) {
    'pending' => dark ? const Color(0xFF8AB4FF) : const Color(0xFF1D5FD6),
    'running' => dark ? const Color(0xFFC6A0FF) : const Color(0xFF7B3FE4),
    'retryScheduled' =>
      dark ? const Color(0xFFFFC870) : const Color(0xFF9A5B00),
    'completed' => dark ? const Color(0xFF7DD99A) : const Color(0xFF1E7F3C),
    'failed' => dark ? const Color(0xFFFF9A8F) : const Color(0xFFB3261E),
    _ => mutedColor(context),
  };
}

Color mutedColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFA4A7B0)
    : const Color(0xFF5E616B);

IconData statusIcon(String status) => switch (status) {
  'pending' => Icons.schedule,
  'running' => Icons.play_circle_outline,
  'retryScheduled' => Icons.replay,
  'waiting' => Icons.hourglass_empty,
  'completed' => Icons.check_circle_outline,
  'failed' => Icons.error_outline,
  'cancelled' => Icons.block,
  _ => Icons.help_outline,
};

/// A status as icon, word, and color, so that color is never the only sign.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.task, {super.key});

  final TaskRow task;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, task.status);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(statusIcon(task.status), size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            task.held
                ? '${statusLabel(task.status)}, held'
                : statusLabel(task.status),
            style: TextStyle(color: color, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
