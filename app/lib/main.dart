import 'package:flutter/material.dart';

import 'screens/inbox_screen.dart';
import 'services/api_client.dart';
import 'services/demo_api.dart';
import 'services/inbox_api.dart';
import 'state/inbox_controller.dart';

// Point at your machine when running on a device: --dart-define=API_URL=http://192.168.1.5:8787
// 10.0.2.2 is the host machine as seen from the Android emulator.
const _apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8787');

// Build the hosted demo with --dart-define=DEMO=true: no backend, runs on the sandbox inbox in the browser.
const _demo = bool.fromEnvironment('DEMO');

void main() => runApp(const AgentInboxApp());

class AgentInboxApp extends StatefulWidget {
  const AgentInboxApp({super.key, this.controller});

  final InboxController? controller;

  @override
  State<AgentInboxApp> createState() => _AgentInboxAppState();
}

class _AgentInboxAppState extends State<AgentInboxApp> {
  late final InboxController _controller =
      widget.controller ?? InboxController(_demo ? DemoApi() : ApiClient(baseUrl: _apiUrl) as InboxApi);

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agent Inbox',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: InboxScreen(controller: _controller, demo: _demo),
    );
  }
}
