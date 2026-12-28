import 'package:durable_queue_devtools_panel/src/model.dart';
import 'package:durable_queue_devtools_panel/src/workflow_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Workflow workflow(
    Map<String, List<String>> tasks, [
    List<String> missing = const [],
  ]) => Workflow(
    tasks: [
      for (final MapEntry(:key, :value) in tasks.entries)
        TaskRow({
          'id': key,
          'type': 'job',
          'status': 'pending',
          'dependsOn': value,
        }),
    ],
    missing: missing,
    cut: false,
  );

  test('puts each task after everything it depends on', () {
    final layout = WorkflowLayout.of(
      workflow({
        'd': ['b', 'c'],
        'c': ['b'],
        'b': ['a'],
        'a': [],
        'e': ['a'],
      }),
    );
    expect(layout.columns, [
      ['a'],
      ['b', 'e'],
      ['c'],
      ['d'],
    ]);
  });

  test('gives a deleted dependency its place', () {
    final layout = WorkflowLayout.of(
      workflow(
        {
          'b': ['gone'],
        },
        ['gone'],
      ),
    );
    expect(layout.columns, [
      ['gone'],
      ['b'],
    ]);
  });

  test('lays out a long chain, and does not hang on a cycle', () {
    final long = WorkflowLayout.of(
      workflow({
        for (var i = 499; i >= 0; i--) 't$i': [if (i > 0) 't${i - 1}'],
      }),
    );
    expect(long.columns, hasLength(500));
    final cycle = WorkflowLayout.of(
      workflow({
        'a': ['b'],
        'b': ['a'],
      }),
    );
    expect(cycle.positions, hasLength(2));
  });

  test('nodes do not overlap', () {
    final layout = WorkflowLayout.of(
      workflow({
        'a': [],
        for (var i = 0; i < 5; i++) 'b$i': ['a'],
        'c': ['b0', 'b4'],
      }),
    );
    final rects = [for (final id in layout.positions.keys) layout.rectOf(id)];
    for (final (i, rect) in rects.indexed) {
      for (final other in rects.skip(i + 1)) {
        expect(rect.overlaps(other), isFalse);
      }
      expect((Offset.zero & layout.size).contains(rect.topLeft), isTrue);
      expect((Offset.zero & layout.size).contains(rect.bottomRight), isTrue);
    }
  });
}
