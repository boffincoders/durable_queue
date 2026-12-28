import 'package:devtools_app_shared/service.dart';
import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:material_ui/material_ui.dart';

import 'src/panel.dart';
import 'src/panel_controller.dart';
import 'src/queue_link.dart';

void main() {
  runApp(const DevToolsExtension(child: _ConnectedPanel()));
}

/// Shows the panel while DevTools is connected to an app, and starts over
/// when it connects to another one.
class _ConnectedPanel extends StatefulWidget {
  const _ConnectedPanel();

  @override
  State<_ConnectedPanel> createState() => _ConnectedPanelState();
}

class _ConnectedPanelState extends State<_ConnectedPanel> {
  final ServiceManager _services = serviceManager;
  PanelController? _controller;
  Object? _service;

  @override
  void initState() {
    super.initState();
    _services.connectedState.addListener(_connect);
    _connect();
  }

  void _connect() {
    final service = _services.connectedState.value.connected
        ? _services.service
        : null;
    if (identical(service, _service)) return;
    final old = _controller;
    setState(() {
      _service = service;
      _controller = service == null
          ? null
          : (PanelController(VmServiceLink(service))..start());
    });
    // After the frame that stops using it.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  @override
  void dispose() {
    _services.connectedState.removeListener(_connect);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_controller) {
    null => const Center(child: Text('Waiting for a connected app…')),
    final controller => QueuePanel(
      key: ObjectKey(controller),
      controller: controller,
    ),
  };
}
