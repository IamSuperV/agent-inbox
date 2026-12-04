import 'package:flutter/foundation.dart';

import '../models/item.dart';
import '../services/api_client.dart';
import '../services/inbox_api.dart';

/// Single source of truth for the UI. Every mutation goes to the backend first;
/// the app never decides locally that something was approved or executed.
class InboxController extends ChangeNotifier {
  InboxController(this._api);

  final InboxApi _api;

  List<InboxItem> items = const [];
  List<LogEntry> log = const [];
  bool loading = false;
  String? error;

  Iterable<InboxItem> byAction(TriageAction a) =>
      items.where((i) => i.triage.action == a && i.isPending);

  int pendingCount(TriageAction a) => byAction(a).length;

  InboxItem? find(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<void> triage() => _run(() async {
        items = await _api.runTriage();
        log = await _api.fetchLog();
      });

  Future<void> refresh() => _run(() async {
        items = await _api.fetchItems();
        log = await _api.fetchLog();
      });

  Future<void> approve(String id, {String? editedDraft, String? originalDraft}) => _run(() async {
        if (editedDraft != null && editedDraft != originalDraft) {
          await _api.editDraft(id, editedDraft);
        }
        await _api.approve(id);
        await _reload();
      });

  Future<void> reject(String id) => _run(() async {
        await _api.reject(id);
        await _reload();
      });

  Future<void> _reload() async {
    items = await _api.fetchItems();
    log = await _api.fetchLog();
  }

  Future<void> _run(Future<void> Function() job) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await job();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not reach the backend. Is it running?';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
