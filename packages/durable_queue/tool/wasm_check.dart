// Compiled by CI with `dart compile wasm` so the core's WebAssembly claim
// stays true. Not an example to copy.
import 'package:durable_queue/durable_queue.dart';

void main() {
  final queue = DurableQueue(storage: MemoryQueueStorage());
  queue.register<Ping>(
    type: 'ping',
    decoder: Ping.fromJson,
    handler: (task, context) async {},
  );
}

final class Ping extends DurableTask {
  const Ping();

  @override
  String get type => 'ping';

  @override
  Map<String, dynamic> toJson() => const {};

  static Ping fromJson(Map<String, dynamic> _) => const Ping();
}
