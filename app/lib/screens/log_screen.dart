import 'package:flutter/material.dart';

import '../state/inbox_controller.dart';

class LogScreen extends StatelessWidget {
  const LogScreen({super.key, required this.controller});

  final InboxController controller;

  static String _describe(String type, String? effect) => switch (type) {
        'triaged' => 'Agent triaged',
        'draft_edited' => 'You edited the draft',
        'approved' => 'You approved',
        'rejected' => 'You rejected',
        'executed' => 'Done: ${effect ?? 'executed'}',
        'failed' => 'Failed',
        _ => type,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Action log')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.log.isEmpty) return const Center(child: Text('No activity yet.'));
          return ListView.builder(
            itemCount: controller.log.length,
            itemBuilder: (context, i) {
              final e = controller.log[i];
              final subject = controller.find(e.itemId)?.email.subject ?? e.itemId;
              final t = TimeOfDay.fromDateTime(e.at).format(context);
              return ListTile(
                dense: true,
                title: Text(_describe(e.type, e.effect)),
                subtitle: Text(subject, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(t),
              );
            },
          );
        },
      ),
    );
  }
}
