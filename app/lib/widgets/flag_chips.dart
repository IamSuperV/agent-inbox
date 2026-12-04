import 'package:flutter/material.dart';

class FlagChips extends StatelessWidget {
  const FlagChips(this.flags, {super.key});

  final List<String> flags;

  static String label(String f) => switch (f) {
        'possible-prompt-injection' => 'Possible injection',
        'low-confidence' => 'Low confidence',
        'draft-contains-new-link' => 'Link removed',
        'agent-failed' => 'Agent failed',
        'needs-careful-review' => 'Review carefully',
        _ when f.startsWith('risk:') => 'Risk: ${f.substring(5)}',
        _ => f,
      };

  @override
  Widget build(BuildContext context) {
    if (flags.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final f in flags)
          Chip(
            label: Text(label(f), style: const TextStyle(fontSize: 11)),
            visualDensity: VisualDensity.compact,
            backgroundColor: scheme.errorContainer,
            side: BorderSide.none,
          ),
      ],
    );
  }
}
