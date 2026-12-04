import 'package:flutter/material.dart';

import '../models/item.dart';
import '../state/inbox_controller.dart';
import '../widgets/flag_chips.dart';

/// The approval step. The agent proposes; nothing happens until the button at the bottom is tapped.
class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.controller, required this.itemId});

  final InboxController controller;
  final String itemId;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late final TextEditingController _draft;

  InboxItem? get _item => widget.controller.find(widget.itemId);

  @override
  void initState() {
    super.initState();
    _draft = TextEditingController(text: _item?.currentDraft ?? '');
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _approve(InboxItem item) async {
    await widget.controller.approve(item.id, editedDraft: _draft.text, originalDraft: item.currentDraft);
    if (mounted && widget.controller.error == null) Navigator.of(context).pop();
  }

  Future<void> _reject(InboxItem item) async {
    await widget.controller.reject(item.id);
    if (mounted && widget.controller.error == null) Navigator.of(context).pop();
  }

  String _approveLabel(InboxItem item) => switch (item.triage.action) {
        TriageAction.act => 'Approve and save as Gmail draft',
        TriageAction.delegate => 'Approve delegation to ${item.triage.delegateTo}',
        TriageAction.ignore => 'Approve and archive',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final item = _item;
        if (item == null) return const Scaffold(body: Center(child: Text('Item not found')));
        final t = item.triage;
        final text = Theme.of(context).textTheme;
        return Scaffold(
          appBar: AppBar(title: Text(item.email.from)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(item.email.subject, style: text.titleLarge),
              const SizedBox(height: 8),
              Text(item.email.body),
              const Divider(height: 32),
              Text('Agent says: ${t.action.name.toUpperCase()}  ·  ${(t.confidence * 100).round()}% sure', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(t.reason),
              const SizedBox(height: 8),
              FlagChips(t.flags),
              if (t.action == TriageAction.act) ...[
                const SizedBox(height: 16),
                Text('Draft reply (editable)', style: text.labelLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _draft,
                  maxLines: 8,
                  enabled: item.isPending,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
              ],
              if (widget.controller.error != null) ...[
                const SizedBox(height: 12),
                Text(widget.controller.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
          bottomNavigationBar: item.isPending
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        OutlinedButton(
                          onPressed: widget.controller.loading ? null : () => _reject(item),
                          child: const Text('Reject'),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: widget.controller.loading ? null : () => _approve(item),
                            child: Text(_approveLabel(item)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }
}
