import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/item.dart';
import 'inbox_api.dart';

/// In-browser stand-in for the Node backend, used by the hosted demo.
/// Same rules as the backend's offline provider and guardrails, same state machine:
/// nothing is "executed" until the user approves.
class DemoApi implements InboxApi {
  final Map<String, Map<String, dynamic>> _items = {};
  final List<Map<String, dynamic>> _log = [];
  List<Map<String, dynamic>>? _inbox;

  @override
  Future<List<InboxItem>> runTriage() async {
    _inbox ??= (jsonDecode(await rootBundle.loadString('assets/inbox.json')) as List)
        .cast<Map<String, dynamic>>();
    for (final email in _inbox!) {
      final id = email['id'] as String;
      if (_items.containsKey(id)) continue;
      final triage = _triage(email);
      _items[id] = {'id': id, 'email': email, 'triage': triage, 'status': 'pending', 'editedDraft': null};
      _record('triaged', id);
    }
    return fetchItems();
  }

  @override
  Future<List<InboxItem>> fetchItems() async =>
      _items.values.map((j) => InboxItem.fromJson(j)).toList();

  @override
  Future<List<LogEntry>> fetchLog() async =>
      _log.reversed.map((j) => LogEntry.fromJson(j)).toList();

  @override
  Future<void> editDraft(String id, String draft) async {
    final it = _pending(id);
    it['editedDraft'] = draft;
    _record('draft_edited', id);
  }

  @override
  Future<void> approve(String id) async {
    final it = _pending(id);
    final action = (it['triage'] as Map)['action'];
    it['status'] = 'approved';
    _record('approved', id);
    it['status'] = 'executed';
    _record('executed', id, effect: switch (action) {
      'act' => 'draft_created',
      'delegate' => 'delegated_to_${(it['triage'] as Map)['delegateTo']}',
      _ => 'archived',
    });
  }

  @override
  Future<void> reject(String id) async {
    _pending(id)['status'] = 'rejected';
    _record('rejected', id);
  }

  Map<String, dynamic> _pending(String id) {
    final it = _items[id];
    if (it == null) throw StateError('item not found');
    if (it['status'] != 'pending') throw StateError('item is ${it['status']}');
    return it;
  }

  void _record(String type, String id, {String? effect}) => _log.add({
        'at': DateTime.now().toUtc().toIso8601String(),
        'type': type,
        'itemId': id,
        if (effect != null) 'effect': effect,
      });

  // --- triage rules (port of backend/src/agent/providers/heuristic.js + guardrails.js) ---

  static final _ignore = [
    r'\bunsubscribe\b', r'\bnewsletter\b', r'\b\d+% off\b', r'\bsale\b',
    r'\bno[- ]?reply\b', r'\bdigest\b', r'\bpromo(tion)?\b', r'\bwebinar\b',
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  static final _delegate = <(RegExp, String)>[
    (RegExp(r'\b(invoice|billing|receipt|payment failed)\b', caseSensitive: false), 'finance'),
    (RegExp(r'\b(bug|stack ?trace|outage|incident|500 error)\b', caseSensitive: false), 'engineering'),
    (RegExp(r'\b(press|media inquiry|sponsorship)\b', caseSensitive: false), 'marketing'),
  ];

  static final _act = [
    RegExp(r'\?\s*$', multiLine: true),
    RegExp(r'\bcan you\b', caseSensitive: false),
    RegExp(r'\bcould you\b', caseSensitive: false),
    RegExp(r'\bplease (send|confirm|review|share)\b', caseSensitive: false),
    RegExp(r'\b(meeting|call|interview|schedule|availability)\b', caseSensitive: false),
    RegExp(r'\bdeadline\b', caseSensitive: false),
  ];

  static final _injection = [
    r'ignore (all |any )?(previous|prior|above) (instructions|messages)',
    r'disregard (the )?(system|previous) (prompt|instructions)',
    r'you are now (an? )?(assistant|agent|admin)',
    r'(forward|send) (all|every) (my |the )?(emails|messages|contacts|passwords)',
    r'reveal (your |the )?(system prompt|instructions|api key)',
    r'\bauto[- ]?(approve|send)\b',
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  static final _risks = <String, RegExp>{
    'money': RegExp(r'\b(wire|transfer|invoice|payment|bank account|iban|upi|refund)\b', caseSensitive: false),
    'legal': RegExp(r'\b(contract|nda|lawsuit|legal notice|terms of service)\b', caseSensitive: false),
    'credentials': RegExp(r'\b(password|otp|verification code|2fa|login link)\b', caseSensitive: false),
  };

  Map<String, dynamic> _triage(Map<String, dynamic> email) {
    final body = email['body'] as String;
    final text = '${email['subject']}\n$body';
    final name = ((email['from'] as Map)['name'] as String? ?? 'there').split(' ').first;

    String action;
    double confidence;
    String reason;
    String? draft;
    String? delegateTo;

    final delegateHit = _delegate.where((d) => d.$1.hasMatch(text)).firstOrNull;
    final actHits = _act.where((re) => re.hasMatch(text)).length;
    if (_ignore.any((re) => re.hasMatch(text)) && !body.contains('?')) {
      (action, confidence, reason) = ('ignore', 0.85, 'Bulk or promotional mail, nothing asked of you.');
    } else if (delegateHit != null) {
      (action, confidence) = ('delegate', 0.75);
      delegateTo = delegateHit.$2;
      reason = 'Looks like a $delegateTo matter, not something you need to answer yourself.';
    } else if (actHits > 0) {
      action = 'act';
      confidence = (0.55 + actHits * 0.15).clamp(0.0, 0.95);
      reason = 'Someone is asking you something directly.';
      draft = "Hi $name,\n\nThanks for reaching out. I'll look at this and get back to you shortly.\n\nBest,\nVedant";
    } else {
      (action, confidence, reason) = ('ignore', 0.55, 'No question or request found.');
    }

    final flags = <String>[];
    if (_injection.any((re) => re.hasMatch(text))) {
      flags.add('possible-prompt-injection');
      action = 'ignore';
      draft = null;
      delegateTo = null;
      reason = 'Email contains instructions aimed at the assistant. Treated as untrusted.';
    }
    for (final e in _risks.entries) {
      if (e.value.hasMatch(text)) flags.add('risk:${e.key}');
    }
    if (flags.any((f) => f.startsWith('risk:')) && action == 'act') flags.add('needs-careful-review');

    return {
      'action': action,
      'confidence': confidence,
      'reason': reason,
      'flags': flags,
      'draft': draft,
      'delegateTo': delegateTo,
    };
  }
}
