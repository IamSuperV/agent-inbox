import 'dart:convert';

import 'package:agent_inbox/main.dart';
import 'package:agent_inbox/models/item.dart';
import 'package:agent_inbox/services/api_client.dart';
import 'package:agent_inbox/state/inbox_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _item(String id, String action, {String status = 'pending'}) => {
      'id': id,
      'email': {
        'id': id,
        'from': {'name': 'Ana Lee', 'address': 'ana@example.com'},
        'subject': 'Subject $id',
        'body': 'Can you reply?',
      },
      'triage': {
        'action': action,
        'confidence': 0.9,
        'reason': 'Someone asked',
        'flags': <String>[],
        'draft': action == 'act' ? 'Hi Ana' : null,
        'delegateTo': action == 'delegate' ? 'finance' : null,
      },
      'status': status,
      'editedDraft': null,
    };

InboxController _controller(List<http.Request> seen) {
  final client = MockClient((req) async {
    seen.add(req);
    if (req.url.path == '/api/triage') {
      return http.Response(jsonEncode([_item('a', 'act'), _item('b', 'ignore')]), 200);
    }
    if (req.url.path == '/api/log') return http.Response('[]', 200);
    if (req.url.path == '/api/items') {
      return http.Response(jsonEncode([_item('a', 'act', status: 'executed'), _item('b', 'ignore')]), 200);
    }
    return http.Response(jsonEncode(_item('a', 'act', status: 'executed')), 200);
  });
  return InboxController(ApiClient(baseUrl: 'http://x', client: client));
}

void main() {
  test('triage groups pending items by action', () async {
    final c = _controller([]);
    await c.triage();
    expect(c.pendingCount(TriageAction.act), 1);
    expect(c.pendingCount(TriageAction.ignore), 1);
    expect(c.pendingCount(TriageAction.delegate), 0);
  });

  test('approve sends the edited draft first, then approves, then reloads', () async {
    final seen = <http.Request>[];
    final c = _controller(seen);
    await c.triage();
    seen.clear();
    await c.approve('a', editedDraft: 'Edited', originalDraft: 'Hi Ana');
    expect(seen.map((r) => '${r.method} ${r.url.path}').take(2), ['PATCH /api/items/a/draft', 'POST /api/items/a/approve']);
    expect(c.pendingCount(TriageAction.act), 0, reason: 'executed items leave the pending list');
  });

  testWidgets('shows triage tabs with counts', (tester) async {
    final c = _controller([]);
    await c.triage();
    await tester.pumpWidget(AgentInboxApp(controller: c));
    expect(find.text('Act (1)'), findsOneWidget);
    expect(find.text('Subject a'), findsOneWidget);
  });
}
