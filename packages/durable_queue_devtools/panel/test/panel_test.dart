import 'dart:async';

import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue_devtools_panel/src/model.dart';
import 'package:durable_queue_devtools_panel/src/panel.dart';
import 'package:durable_queue_devtools_panel/src/panel_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late LocalLink link;
  late PanelController controller;

  void closeLater(DurableQueue queue) =>
      addTearDown(() => unawaited(queue.close()));

  Future<void> show(WidgetTester tester, {Size size = const Size(1200, 800)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    link = LocalLink();
    controller = PanelController(link);
    addTearDown(controller.dispose);
    unawaited(controller.start());
    return tester
        .pumpWidget(
          MaterialApp(
            home: Scaffold(body: QueuePanel(controller: controller)),
          ),
        )
        .then((_) => tester.pump())
        .then((_) => tester.pump());
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('says what is needed when there is no queue', (tester) async {
    await show(tester);
    expect(find.text('No open queue in this app'), findsOneWidget);
    // A queue created later appears without reloading.
    final queue = openQueue();
    closeLater(queue);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('uploads'), findsOneWidget);
    // Closed at once; the returned future needs real time to complete.
    unawaited(queue.close());
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('No open queue in this app'), findsOneWidget);
  });

  testWidgets('explains a paused app, an old panel, and an error', (
    tester,
  ) async {
    await show(tester);
    link.paused = true;
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('The app is paused'), findsOneWidget);
    link
      ..paused = false
      ..newer = true;
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('This panel is too old'), findsOneWidget);
    link.failure = 'connection lost';
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('connection lost'), findsOneWidget);
  });

  testWidgets('shows a task, and its payload only on request', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    await queue.enqueue(const Job('bad'), group: 'album');
    await queue.drain();
    await show(tester);
    expect(find.text('failed 1'), findsOneWidget);
    expect(find.textContaining('in album'), findsOneWidget);

    await tester.tap(find.textContaining('in album'));
    await settle(tester);
    expect(find.text('Bad state: no luck'), findsOneWidget);
    expect(find.textContaining('"name"'), findsNothing);
    await tester.tap(find.text('Show'));
    await settle(tester);
    expect(find.textContaining('"name": "bad"'), findsOneWidget);
    await tester.tap(find.text('Hide'));
    await settle(tester);
    expect(find.textContaining('"name"'), findsNothing);
    expect(controller.details!.hasPayload, isFalse);
  });

  testWidgets('acts on a task, and asks before deleting', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    final id = await queue.enqueue(const Job('bad'));
    await queue.drain();
    await show(tester);
    unawaited(controller.selectTask(id));
    await settle(tester);

    await tester.tap(find.text('Delete…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(await queue.getTask(id), isNotNull);

    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect((await queue.getTask(id))!.status, TaskStatus.pending);
    expect(find.textContaining('queued again'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(find.textContaining('queued again'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect((await queue.getTask(id))!.status, TaskStatus.cancelled);

    await tester.tap(find.text('Delete…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await queue.getTask(id), isNull);
    expect(controller.selectedId, isNull);
  });

  testWidgets('draws a workflow and moves through it', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    final a = await queue.enqueue(const Job('a'));
    final b = await queue.enqueue(const Job('b'), dependsOn: [a]);
    final c = await queue.enqueue(const Job('c'), dependsOn: [a, b]);
    await show(tester);
    unawaited(controller.selectTask(c));
    await settle(tester);
    await tester.tap(find.text('Workflow (3)'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 3 tasks completed'), findsOneWidget);
    await tester.tap(find.byTooltip(a));
    await settle(tester);
    expect(controller.selectedId, a);
    expect(find.text('0 of 3 tasks completed'), findsOneWidget);
  });

  testWidgets('reads again after activity, of this queue only', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    await show(tester);
    final id = await queue.enqueue(const Job('a'));
    void report(int queueId) => link.activityController.add(
      ActivityBatch(
        isolateId: 'isolates/1',
        queueId: queueId,
        entries: [
          ActivityEntry({'kind': 'enqueued', 'taskId': id, 'taskType': 'job'}),
        ],
        dropped: 0,
      ),
    );
    report(-1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.tasks, isEmpty);
    report(controller.queue!.id);
    await settle(tester);
    expect(controller.tasks.single.id, id);
    await tester.tap(find.text('Activity'));
    await tester.pump();
    expect(find.textContaining('enqueued'), findsOneWidget);
  });

  testWidgets('a late reply does not replace a newer choice', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    await queue.enqueue(const Job('good'));
    await queue.drain();
    await show(tester);
    final slow = Completer<void>();
    link.before = (method, arguments) async {
      if (arguments['status'] == 'completed') await slow.future;
    };
    unawaited(controller.setFilter('completed'));
    await tester.pump();
    unawaited(controller.setFilter('failed'));
    slow.complete();
    await settle(tester);
    expect(controller.filter, 'failed');
    expect(controller.tasks, isEmpty);
  });

  testWidgets('switches between queues', (tester) async {
    final one = openQueue('one');
    final two = openQueue('two');
    closeLater(one);
    closeLater(two);
    await two.enqueue(const Job('a'));
    await show(tester);
    expect(controller.tasks, isEmpty);
    await tester.tap(find.text('one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('two'));
    await tester.pumpAndSettle();
    expect(controller.tasks, hasLength(1));
  });

  testWidgets('a narrow window shows the list or the task', (tester) async {
    final queue = openQueue();
    closeLater(queue);
    final id = await queue.enqueue(const Job('a'));
    await show(tester, size: const Size(360, 640));
    unawaited(controller.selectTask(id));
    await settle(tester);
    expect(find.text('Tasks'), findsNothing);
    await tester.tap(find.byTooltip('Back to the list'));
    await settle(tester);
    expect(find.text('Tasks'), findsOneWidget);
  });
}
