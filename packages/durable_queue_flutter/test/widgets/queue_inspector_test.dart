import 'package:durable_queue/durable_queue.dart';
import 'package:durable_queue/testing.dart';
import 'package:durable_queue_flutter/durable_queue_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class Note extends DurableTask {
  Note(this.text, {this.fail = false});

  final String text;
  final bool fail;

  @override
  String get type => 'note';

  @override
  Map<String, dynamic> toJson() => {'text': text, 'fail': fail};

  static Note fromJson(Map<String, dynamic> json) =>
      Note(json['text'] as String, fail: json['fail'] as bool);
}

DurableQueue newQueue() {
  return DurableQueue(
    storage: MemoryQueueStorage(),
    clock: FakeQueueClock(DateTime.utc(2026, 12, 4)),
  )..register<Note>(
    type: 'note',
    decoder: Note.fromJson,
    handler: (task, context) async {
      if (task.fail) throw StateError('server said no');
    },
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Widget host(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 1600)),
  child: Directionality(textDirection: TextDirection.ltr, child: child),
);

void main() {
  group('QueueInspectorController', () {
    testWidgets('counts every status and lists the selected one', (
      tester,
    ) async {
      final queue = newQueue();
      await queue.enqueue(Note('a'));
      await queue.enqueue(Note('b', fail: true));
      await queue.enqueue(Note('later'), delay: const Duration(hours: 1));
      await queue.drain();

      final controller = QueueInspectorController(queue);
      await controller.start();
      expect(controller.counts[TaskStatus.completed], 1);
      expect(controller.counts[TaskStatus.failed], 1);
      expect(controller.counts[TaskStatus.pending], 1);
      expect(controller.counts[TaskStatus.running], 0);
      expect(controller.tasks, hasLength(3));

      await controller.select(TaskStatus.failed);
      expect(controller.tasks.single.payload['text'], 'b');

      await controller.retry(controller.tasks.single.id);
      expect(controller.message, contains('queued again'));
      expect(controller.counts[TaskStatus.failed], 0);
      expect(controller.counts[TaskStatus.pending], 2);

      controller.dispose();
      await queue.close();
    });

    testWidgets('follows queue events and cuts long lists', (tester) async {
      final queue = newQueue();
      final controller = QueueInspectorController(queue, maxTasks: 2);
      await controller.start();
      expect(controller.tasks, isEmpty);

      for (var i = 0; i < 3; i++) {
        await queue.enqueue(Note('n$i'));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(controller.counts[TaskStatus.pending], 3);
      expect(controller.tasks, hasLength(2));
      expect(controller.matching, 3);

      controller.dispose();
      await queue.close();
    });

    testWidgets('a failed action is reported, not thrown', (tester) async {
      final queue = newQueue();
      final controller = QueueInspectorController(queue);
      await controller.start();
      await controller.retry('missing');
      expect(controller.message, contains('missing'));
      controller.dispose();
      await queue.close();
    });
  });

  group('QueueInspector', () {
    testWidgets('shows counts, filters, details, and acts', (tester) async {
      final queue = newQueue();
      await queue.enqueue(Note('fine'));
      final failed = await queue.enqueue(
        Note('secret text', fail: true),
        idempotencyKey: 'note-7',
      );
      await queue.drain();

      await tester.pumpWidget(host(QueueInspector(queue: queue)));
      await settle(tester);
      expect(find.text('Queue inspector'), findsOneWidget);
      expect(find.bySemanticsLabel('Failed: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Completed: 1'), findsOneWidget);
      expect(find.text('Retry 1 failed'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Failed: 1'));
      await settle(tester);
      expect(find.text('note'), findsOneWidget);
      expect(find.textContaining('server said no'), findsOneWidget);

      // Details: the payload stays hidden by default.
      await tester.tap(find.text('note'));
      await settle(tester);
      expect(find.text(failed), findsOneWidget);
      expect(find.text('note-7'), findsOneWidget);
      expect(find.textContaining('secret text'), findsNothing);
      expect(find.textContaining('hidden'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect((await queue.getTask(failed))!.status, TaskStatus.pending);
      expect(find.bySemanticsLabel('Failed: 0'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await queue.close();
    });

    testWidgets('holds and releases, and shows payloads when asked', (
      tester,
    ) async {
      final queue = newQueue();
      final id = await queue.enqueue(
        Note('later'),
        delay: const Duration(hours: 1),
      );
      await tester.pumpWidget(
        host(QueueInspector(queue: queue, showPayloads: true)),
      );
      await settle(tester);
      await tester.tap(find.text('note'));
      await settle(tester);
      expect(find.textContaining('later'), findsWidgets);

      await tester.tap(find.text('Hold'));
      await settle(tester);
      expect((await queue.getTask(id))!.held, isTrue);
      expect(find.textContaining('held'), findsWidgets);

      await tester.tap(find.text('Release'));
      await settle(tester);
      expect((await queue.getTask(id))!.held, isFalse);

      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect((await queue.getTask(id))!.status, TaskStatus.cancelled);

      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(await queue.getTask(id), isNull);
      expect(find.text('No tasks'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await queue.close();
    });

    testWidgets('uses the queue of the nearest scope', (tester) async {
      final queue = newQueue();
      await queue.enqueue(Note('a'));
      await tester.pumpWidget(
        host(
          DurableQueueScope(
            queue: queue,
            runQueue: false,
            child: const QueueInspector(),
          ),
        ),
      );
      await settle(tester);
      expect(find.bySemanticsLabel('Pending: 1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await queue.close();
    });
  });
}
