import '../models/item.dart';

/// What the UI needs from a backend. Two implementations: the real HTTP client
/// and an in-browser demo that runs on the sandbox inbox.
abstract class InboxApi {
  Future<List<InboxItem>> runTriage();
  Future<List<InboxItem>> fetchItems();
  Future<List<LogEntry>> fetchLog();
  Future<void> approve(String id);
  Future<void> reject(String id);
  Future<void> editDraft(String id, String draft);
}
