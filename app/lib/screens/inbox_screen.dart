import 'package:flutter/material.dart';

import '../models/item.dart';
import '../state/inbox_controller.dart';
import '../widgets/flag_chips.dart';
import 'detail_screen.dart';
import 'log_screen.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key, required this.controller, this.demo = false});

  final InboxController controller;
  final bool demo;

  static const _tabs = [
    (TriageAction.act, 'Act', Icons.reply),
    (TriageAction.delegate, 'Delegate', Icons.forward_to_inbox),
    (TriageAction.ignore, 'Ignore', Icons.archive_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => DefaultTabController(
        length: _tabs.length,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Agent Inbox'),
            actions: [
              IconButton(
                tooltip: 'Action log',
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => LogScreen(controller: controller)),
                ),
              ),
            ],
            bottom: TabBar(
              tabs: [
                for (final t in _tabs)
                  Tab(icon: Icon(t.$3), text: '${t.$2} (${controller.pendingCount(t.$1)})'),
              ],
            ),
          ),
          body: Column(
            children: [
              if (demo) const _DemoBanner(),
              if (controller.loading) const LinearProgressIndicator(),
              if (controller.error != null) _ErrorBanner(controller.error!),
              Expanded(
                child: TabBarView(
                  children: [for (final t in _tabs) _ItemList(controller: controller, action: t.$1)],
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: controller.loading ? null : controller.triage,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Triage inbox'),
          ),
        ),
      ),
    );
  }
}

class _ItemList extends StatelessWidget {
  const _ItemList({required this.controller, required this.action});

  final InboxController controller;
  final TriageAction action;

  @override
  Widget build(BuildContext context) {
    final items = controller.byAction(action).toList();
    if (items.isEmpty) {
      return const Center(child: Text('Nothing here. Run triage or you are done.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final item = items[i];
        return ListTile(
          title: Text(item.email.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item.email.from} · ${item.triage.reason}', maxLines: 2, overflow: TextOverflow.ellipsis),
              FlagChips(item.triage.flags),
            ],
          ),
          trailing: Text('${(item.triage.confidence * 100).round()}%'),
          isThreeLine: true,
          leading: item.isRisky ? const Icon(Icons.warning_amber, color: Colors.orange) : null,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DetailScreen(controller: controller, itemId: item.id),
            ),
          ),
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Theme.of(context).colorScheme.errorContainer,
        padding: const EdgeInsets.all(12),
        child: Text(message),
      );
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Theme.of(context).colorScheme.secondaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: const Text(
          'Demo mode: sandbox inbox, runs in your browser. Tap "Triage inbox", open an email, approve. Nothing is sent anywhere.',
          style: TextStyle(fontSize: 12),
        ),
      );
}
