import 'dart:async';

import 'package:vm_service/vm_service.dart';

import 'model.dart';

/// The queues found in the app.
final class QueueScan {
  const QueueScan(this.queues, {this.paused = false, this.newer = false});

  final List<QueueRef> queues;

  /// Whether an isolate that may have queues is stopped, for example at a
  /// breakpoint, and cannot answer.
  final bool paused;

  /// Whether a queue answered with replies this panel is too old for.
  final bool newer;
}

/// A problem to show as it is.
final class QueueLinkException implements Exception {
  const QueueLinkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// How the panel talks to the queues of the app.
abstract interface class QueueLink {
  Future<QueueScan> scan();

  Future<Map<String, dynamic>> call(
    QueueRef queue,
    String method, [
    Map<String, String> arguments = const {},
  ]);

  Stream<ActivityBatch> get activity;
}

/// Talks to the app over its VM service.
final class VmServiceLink implements QueueLink {
  VmServiceLink(this._service);

  static const _prefix = 'ext.durable_queue.';
  static const _timeout = Duration(seconds: 10);

  final VmService _service;
  Future<void>? _listening;

  Future<void> _listen() => _listening ??= () async {
    try {
      await _service.streamListen(EventStreams.kExtension);
    } on RPCError catch (error) {
      // DevTools may have subscribed already.
      if (error.code != RPCErrorKind.kStreamAlreadySubscribed.code) rethrow;
    }
  }();

  @override
  Future<QueueScan> scan() async {
    await _listen();
    final vm = await _service.getVM().timeout(_timeout);
    final queues = <QueueRef>[];
    var paused = false;
    var newer = false;
    // Queues can live in any isolate, such as a background job's.
    for (final ref in vm.isolates ?? const <IsolateRef>[]) {
      try {
        final isolate = await _service.getIsolate(ref.id!).timeout(_timeout);
        final methods = isolate.extensionRPCs ?? const [];
        if (!methods.contains('${_prefix}queues')) continue;
        if (_isPaused(isolate)) {
          paused = true;
          continue;
        }
        final reply = await _call(ref.id!, 'queues', const {});
        if ((reply['protocol'] as int) > supportedProtocol) {
          newer = true;
          continue;
        }
        for (final queue in reply['queues'] as List) {
          queues.add(
            QueueRef.fromJson(
              (queue as Map).cast(),
              isolateId: ref.id!,
              isolateName: ref.name ?? 'isolate',
            ),
          );
        }
      } on SentinelException {
        // The isolate ended meanwhile.
      }
    }
    return QueueScan(queues, paused: paused, newer: newer);
  }

  static bool _isPaused(Isolate isolate) {
    final kind = isolate.pauseEvent?.kind;
    return kind != null &&
        kind.startsWith('Pause') &&
        kind != EventKind.kPausePostRequest;
  }

  @override
  Future<Map<String, dynamic>> call(
    QueueRef queue,
    String method, [
    Map<String, String> arguments = const {},
  ]) => _call(queue.isolateId, method, {'queue': '${queue.id}', ...arguments});

  Future<Map<String, dynamic>> _call(
    String isolateId,
    String method,
    Map<String, String> arguments,
  ) async {
    try {
      final reply = await _service
          .callServiceExtension(
            '$_prefix$method',
            isolateId: isolateId,
            args: arguments,
          )
          .timeout(_timeout);
      return reply.json!;
    } on TimeoutException {
      throw const QueueLinkException(
        'The app did not answer. It may be paused at a breakpoint, or its '
        'storage may be busy.',
      );
    } on RPCError catch (error) {
      throw QueueLinkException(error.details ?? error.message);
    }
  }

  @override
  Stream<ActivityBatch> get activity => _service.onExtensionEvent
      .where((event) => event.extensionKind == 'durable_queue:activity')
      .map((event) {
        final data = event.extensionData!.data;
        return ActivityBatch(
          isolateId: event.isolate?.id ?? '',
          queueId: data['queue'] as int,
          entries: [
            for (final entry in data['entries'] as List)
              ActivityEntry((entry as Map).cast()),
          ],
          dropped: data['dropped'] as int? ?? 0,
        );
      });
}
