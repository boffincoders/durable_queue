// durable_queue demo: photo uploads that finish even if the app is closed.
//
// Each "photo" is queued as two tasks: an upload that the operating system
// runs (durable_queue_transfer), then a normal request that tells the
// server it is done (durable_queue_dio), which waits for the network
// (durable_queue_connectivity). Everything is stored in SQLite
// (durable_queue_sqlite) and shown with durable_queue_flutter.
//
// Start the server first: dart run tool/demo_server.dart
import 'dart:async';
import 'dart:io';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_flutter/durable_queue_flutter.dart';
import 'package:flutter/widgets.dart';

import 'src/autopilot.dart';
import 'src/demo.dart';
import 'src/demo_config.dart';
import 'src/photo_upload.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final demo = await Demo.open();
  runApp(
    DurableQueueScope(
      queue: demo.queue,
      child: DemoApp(demo: demo),
    ),
  );
  if (demoAutopilot) await Autopilot(demo).start();
}

const _ink = Color(0xFF1B1B1F);
const _muted = Color(0xFF5E5E66);
const _accent = Color(0xFF3A5BD9);
const _paper = Color(0xFFF7F7FA);

class DemoApp extends StatelessWidget {
  const DemoApp({super.key, required this.demo});

  final Demo demo;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'durable_queue demo',
      color: _accent,
      textStyle: const TextStyle(color: _ink, fontSize: 15),
      builder: (context, _) => _Shell(demo: demo),
    );
  }
}

/// Switches between the photo list and the queue inspector.
class _Shell extends StatefulWidget {
  const _Shell({required this.demo});

  final Demo demo;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  var _inspecting = false;

  @override
  Widget build(BuildContext context) {
    if (!_inspecting) {
      return _Home(
        demo: widget.demo,
        onInspect: () async => setState(() => _inspecting = true),
      );
    }
    final padding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: _paper,
      child: Padding(
        padding: EdgeInsets.only(top: padding.top, bottom: padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: _Button(
                  'Back to photos',
                  () async => setState(() => _inspecting = false),
                ),
              ),
            ),
            // The whole queue: photos, their announcements, and notes.
            Expanded(child: QueueInspector(queue: widget.demo.queue)),
          ],
        ),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({required this.demo, required this.onInspect});

  final Demo demo;
  final Future<void> Function() onInspect;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: _paper,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, padding.top + 16, 16, padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Photo outbox',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Add photos, then close the app. Uploads keep going; the '
              'server is told about each one once it is uploaded. Tap '
              'Pause on a row to hold that task, Resume to let it go on.',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 4),
            const _ServerStatus(),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Button('Add 3 photos', () => demo.addPhotos()),
                _Button(
                  'Add a 20 MB photo',
                  () => demo.addPhotos(count: 1, sizeKb: 20 * 1024),
                ),
                _Button('Add 2 notes', () => demo.addNotes(count: 2)),
                _Button('Retry failed', () => demo.queue.retryFailed()),
                _Button('Clear finished', demo.clearFinished),
                _Button('Inspector', onInspect),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: QueueGroupBuilder(
                group: photosGroup,
                builder: (context, tasks) => _TaskList(tasks: tasks),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button(this.label, this.onTap);

  final String label;
  final Future<Object?> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _accent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: const TextStyle(color: Color(0xFFFFFFFF))),
        ),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks});

  final List<StoredTask> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Center(
        child: Text('No photos queued.', style: TextStyle(color: _muted)),
      );
    }
    final done = tasks.where((t) => t.status == TaskStatus.completed).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$done of ${tasks.length} steps done'),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            itemCount: tasks.length,
            itemBuilder: (context, index) => _TaskRow(task: tasks[index]),
          ),
        ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final StoredTask task;

  @override
  Widget build(BuildContext context) {
    final upload = task.type == PhotoUpload.taskType;
    final what = upload
        ? 'Upload ${task.payload['fileName']}'
        : 'Tell server: ${task.payload['url']}';
    final failure = task.lastFailure?.error;
    final queue = DurableQueueScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(_label(task))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(what, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (upload && task.status == TaskStatus.running)
                  QueueProgressBuilder(
                    taskId: task.id,
                    builder: (context, progress) => progress == null
                        ? const SizedBox.shrink()
                        : _ProgressBar(fraction: progress.fraction),
                  ),
                if (failure != null && task.status != TaskStatus.completed)
                  Text(
                    'attempt ${task.attempts}: $failure',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (task.held)
            _Button('Resume', () => queue.release(task.id))
          else if (task.status.isActive)
            _Button('Pause', () => queue.hold(task.id)),
        ],
      ),
    );
  }

  static String _label(StoredTask task) {
    if (task.held) return 'paused';
    if (task.isHandedOff) return 'uploading';
    return switch (task.status) {
      TaskStatus.pending => 'queued',
      TaskStatus.waiting => 'waiting',
      TaskStatus.running => 'running',
      TaskStatus.retryScheduled => 'will retry',
      TaskStatus.completed => 'done',
      TaskStatus.failed => 'failed',
      TaskStatus.cancelled => 'cancelled',
    };
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 8),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Color(0xFFE2E2EA)),
                    ),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction,
                      heightFactor: 1,
                      child: const ColoredBox(color: _accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${(fraction * 100).round()}%',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Checks every few seconds that the demo server answers, so a wrong
/// address, a firewall, or a missing permission shows up on screen. On iOS
/// the first check also brings up the local network permission prompt.
class _ServerStatus extends StatefulWidget {
  const _ServerStatus();

  @override
  State<_ServerStatus> createState() => _ServerStatusState();
}

class _ServerStatusState extends State<_ServerStatus> {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  Timer? _timer;
  String _status = 'checking...';

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  Future<void> _check() async {
    String status;
    try {
      final request = await _client.getUrl(Uri.parse('$demoServer/health'));
      final response = await request.close().timeout(
        const Duration(seconds: 4),
      );
      await response.drain<void>();
      status = response.statusCode == 200
          ? 'reachable'
          : 'answered ${response.statusCode}';
    } on SocketException catch (error) {
      // "Failed host lookup", "Connection refused", "Connection timed out"...
      final reason = error.osError?.message ?? error.message;
      status = 'NOT reachable: ${reason.isEmpty ? 'socket error' : reason}';
    } on TimeoutException {
      status = 'NOT reachable: no answer within 4 s';
    } on Object catch (error) {
      status = 'NOT reachable (${error.runtimeType})';
    }
    if (mounted) setState(() => _status = status);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _client.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      'Server: $demoServer, $_status',
      style: const TextStyle(color: _muted, fontSize: 12),
    );
  }
}
