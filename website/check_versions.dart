// Checks that install snippets in the READMEs and docs ask for the current
// version of each package, for example `durable_queue: ^1.1.1` while
// packages/durable_queue/pubspec.yaml says `version: 1.1.1`. Also checks the
// table of versions in docs/compatibility.md against the pubspecs.
//
//   dart run website/check_versions.dart        report, exit 1 if stale
//   dart run website/check_versions.dart --fix  rewrite stale snippets
//
// Run from the repository root. CI runs it in the website job.
import 'dart:io';

/// The packages in the compatibility table, in its order.
const _published = [
  'durable_queue',
  'durable_queue_sqlite',
  'durable_queue_drift',
  'durable_queue_hive',
  'durable_queue_encryption',
  'durable_queue_dio',
  'durable_queue_flutter',
  'durable_queue_connectivity',
  'durable_queue_transfer',
  'durable_queue_workmanager',
  'durable_queue_devtools',
];

/// The other package each integration is built on.
const _builtOn = {
  'durable_queue_sqlite': 'sqlite3',
  'durable_queue_drift': 'drift',
  'durable_queue_hive': 'hive_ce',
  'durable_queue_encryption': 'cryptography',
  'durable_queue_dio': 'dio',
  'durable_queue_connectivity': 'connectivity_plus',
  'durable_queue_transfer': 'background_downloader',
  'durable_queue_workmanager': 'workmanager',
};

void main(List<String> args) {
  final fix = args.contains('--fix');
  final root = Directory.current;
  final versions = <String, String>{};
  for (final dir in Directory('${root.path}/packages').listSync()) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (!pubspec.existsSync()) continue;
    final text = pubspec.readAsStringSync();
    final name = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(text);
    final version = RegExp(
      r'^version:\s*(\S+)',
      multiLine: true,
    ).firstMatch(text);
    if (name != null && version != null) {
      versions[name.group(1)!] = version.group(1)!;
    }
  }

  final files = [
    File('${root.path}/README.md'),
    for (final dir in Directory('${root.path}/packages').listSync())
      File('${dir.path}/README.md'),
    for (final entry in Directory('${root.path}/docs').listSync())
      if (entry is File && entry.path.endsWith('.md')) entry,
  ].where((file) => file.existsSync());

  // `  durable_queue_x: ^1.2.3`, with an optional trailing comment.
  final snippet = RegExp(
    r'^(\s+)(durable_queue[a-z_]*):(\s*)\^(\d+\.\d+\.\d+)',
    multiLine: true,
  );
  var stale = 0;
  for (final file in files) {
    final text = file.readAsStringSync();
    final relative = file.path.substring(root.path.length + 1);
    final updated = text.replaceAllMapped(snippet, (match) {
      final name = match.group(2)!;
      final current = versions[name];
      if (current == null || match.group(4) == current) return match.group(0)!;
      stale++;
      final line = '\n'.allMatches(text.substring(0, match.start)).length + 1;
      stdout.writeln(
        '$relative:$line: $name ^${match.group(4)} should be ^$current',
      );
      return '${match.group(1)}$name:${match.group(3)}^$current';
    });
    if (fix && updated != text) file.writeAsStringSync(updated);
  }

  const compatibility = 'docs/compatibility.md';
  final page = File('${root.path}/$compatibility');
  final text = page.readAsStringSync();
  final updated = _withTable(text, _compatibilityTable(root));
  if (updated != text) {
    stale++;
    stdout.writeln('$compatibility: the version table is out of date');
    if (fix) page.writeAsStringSync(updated);
  }

  if (stale == 0) {
    stdout.writeln(
      'Install snippets and the compatibility table match the package '
      'versions.',
    );
  } else if (fix) {
    stdout.writeln('Updated $stale place(s).');
  } else {
    stdout.writeln(
      '$stale stale place(s). Run: dart run website/check_versions.dart --fix',
    );
    exitCode = 1;
  }
}

/// The table of versions and requirements, from the pubspecs.
String _compatibilityTable(Directory root) {
  final out = StringBuffer()
    ..writeln('| Package | Version | Core | Dart | Flutter | Built on |')
    ..writeln('| --- | --- | --- | --- | --- | --- |');
  for (final name in _published) {
    final pubspec = File('${root.path}/packages/$name/pubspec.yaml')
        .readAsStringSync();
    // The first `key: constraint` line: environment comes before
    // dependencies, and `flutter:` under dependencies has no value.
    String? read(String key) => RegExp(
      '^ *$key: *"?([^"\\s]+)',
      multiLine: true,
    ).firstMatch(pubspec)?.group(1);
    String from(String? constraint) => constraint == null
        ? '—'
        : '${constraint.replaceFirst(RegExp(r'\^|>='), '')}+';
    final builtOn = _builtOn[name];
    final core = name == 'durable_queue' ? null : read('durable_queue');
    out.writeln(
      '| [`$name`](https://pub.dev/packages/$name) | ${read('version')} | '
      '${from(core)} | ${from(read('sdk'))} | ${from(read('flutter'))} | '
      '${builtOn == null ? '—' : '`$builtOn` ${from(read(builtOn))}'} |',
    );
  }
  return out.toString();
}

/// [page] with [table] as the table of its "Packages and versions" section.
String _withTable(String page, String table) {
  final section = page.indexOf('## Packages and versions');
  final end = page.indexOf('\n## ', section);
  if (section < 0 || end < 0) {
    throw StateError('docs/compatibility.md has no "Packages and versions"');
  }
  final start = page.indexOf('\n| ', section);
  final intro = start < 0 || start > end
      ? page.substring(0, end).trimRight()
      : page.substring(0, start).trimRight();
  return '$intro\n\n$table${page.substring(end)}';
}
