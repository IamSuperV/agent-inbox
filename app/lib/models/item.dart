enum TriageAction { act, delegate, ignore }

enum ItemStatus { pending, approved, rejected, executed, failed }

class Triage {
  const Triage({
    required this.action,
    required this.confidence,
    required this.reason,
    required this.flags,
    this.draft,
    this.delegateTo,
  });

  final TriageAction action;
  final double confidence;
  final String reason;
  final List<String> flags;
  final String? draft;
  final String? delegateTo;

  factory Triage.fromJson(Map<String, dynamic> j) => Triage(
        action: TriageAction.values.byName(j['action'] as String),
        confidence: (j['confidence'] as num).toDouble(),
        reason: j['reason'] as String,
        flags: List<String>.from(j['flags'] as List? ?? const []),
        draft: j['draft'] as String?,
        delegateTo: j['delegateTo'] as String?,
      );
}

class Email {
  const Email({required this.id, required this.from, required this.subject, required this.body});

  final String id;
  final String from;
  final String subject;
  final String body;

  factory Email.fromJson(Map<String, dynamic> j) {
    final f = j['from'] as Map<String, dynamic>;
    final name = (f['name'] as String?) ?? '';
    return Email(
      id: j['id'] as String,
      from: name.isEmpty ? f['address'] as String : name,
      subject: j['subject'] as String,
      body: j['body'] as String,
    );
  }
}

class InboxItem {
  const InboxItem({
    required this.id,
    required this.email,
    required this.triage,
    required this.status,
    this.editedDraft,
  });

  final String id;
  final Email email;
  final Triage triage;
  final ItemStatus status;
  final String? editedDraft;

  String? get currentDraft => editedDraft ?? triage.draft;
  bool get isPending => status == ItemStatus.pending;
  bool get isRisky => triage.flags.any((f) => f.startsWith('risk:') || f == 'possible-prompt-injection');

  factory InboxItem.fromJson(Map<String, dynamic> j) => InboxItem(
        id: j['id'] as String,
        email: Email.fromJson(j['email'] as Map<String, dynamic>),
        triage: Triage.fromJson(j['triage'] as Map<String, dynamic>),
        status: ItemStatus.values.byName(j['status'] as String),
        editedDraft: j['editedDraft'] as String?,
      );
}

class LogEntry {
  const LogEntry({required this.at, required this.type, required this.itemId, this.effect});

  final DateTime at;
  final String type;
  final String itemId;
  final String? effect;

  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(
        at: DateTime.parse(j['at'] as String).toLocal(),
        type: j['type'] as String,
        itemId: j['itemId'] as String,
        effect: j['effect'] as String?,
      );
}
