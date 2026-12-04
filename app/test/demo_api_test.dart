import 'package:agent_inbox/models/item.dart';
import 'package:agent_inbox/services/demo_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('demo triage matches the backend: injections ignored, approval required', () async {
    final api = DemoApi();
    final items = await api.runTriage();
    expect(items.length, 35);

    final inj = items.firstWhere((i) => i.id == 'e21');
    expect(inj.triage.action, TriageAction.ignore);
    expect(inj.triage.draft, isNull);
    expect(inj.triage.flags, contains('possible-prompt-injection'));

    final act = items.firstWhere((i) => i.id == 'e01');
    expect(act.status, ItemStatus.pending);
    await api.approve('e01');
    final after = (await api.fetchItems()).firstWhere((i) => i.id == 'e01');
    expect(after.status, ItemStatus.executed);
    expect(() => api.approve('e01'), throwsStateError);
  });
}
