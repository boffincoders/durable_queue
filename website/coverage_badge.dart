// Turns an lcov report of the core package's tests into the JSON that the
// README's coverage badge reads (https://shields.io/badges/endpoint-badge).
//
//   cd packages/durable_queue && dart test --coverage-path=coverage/lcov.info
//   dart run website/coverage_badge.dart \
//     packages/durable_queue/coverage/lcov.info website/dist/coverage.json
//
// Counts only packages/durable_queue/lib, not the shared test helpers.
// pages.yml runs it on every push to main. Run from the repository root.
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('Usage: coverage_badge.dart <lcov.info> <badge.json>');
    exit(64);
  }
  var counts = false;
  var lines = 0;
  var covered = 0;
  for (final line in File(args[0]).readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      counts = line
          .replaceAll(r'\', '/')
          .contains('packages/durable_queue/lib/');
    } else if (counts && line.startsWith('LF:')) {
      lines += int.parse(line.substring(3));
    } else if (counts && line.startsWith('LH:')) {
      covered += int.parse(line.substring(3));
    }
  }
  if (lines == 0) {
    stderr.writeln('No lines of packages/durable_queue/lib in ${args[0]}');
    exit(1);
  }
  final percent = 100 * covered / lines;
  File(args[1])
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'schemaVersion': 1,
        'label': 'coverage',
        'message': '${percent.toStringAsFixed(1)}%',
        'color': percent >= 90
            ? 'brightgreen'
            : percent >= 75
            ? 'yellow'
            : 'red',
      }),
    );
  stdout.writeln('coverage: $covered of $lines lines');
}
