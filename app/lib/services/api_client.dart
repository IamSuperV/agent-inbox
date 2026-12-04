import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/item.dart';
import 'inbox_api.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiClient implements InboxApi {
  ApiClient({required this.baseUrl, http.Client? client}) : _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;

  @override
  Future<List<InboxItem>> runTriage() async => _items(await _send('POST', '/api/triage'));
  @override
  Future<List<InboxItem>> fetchItems() async => _items(await _send('GET', '/api/items'));

  @override
  Future<List<LogEntry>> fetchLog() async {
    final data = await _send('GET', '/api/log') as List;
    return data.map((e) => LogEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> approve(String id) => _send('POST', '/api/items/$id/approve');
  @override
  Future<void> reject(String id) => _send('POST', '/api/items/$id/reject');
  @override
  Future<void> editDraft(String id, String draft) =>
      _send('PATCH', '/api/items/$id/draft', body: {'draft': draft});

  List<InboxItem> _items(dynamic data) =>
      (data as List).map((e) => InboxItem.fromJson(e as Map<String, dynamic>)).toList();

  Future<dynamic> _send(String method, String path, {Map<String, dynamic>? body}) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['content-type'] = 'application/json';
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await _http.send(req));
    final decoded = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 400) {
      throw ApiException(decoded is Map ? '${decoded['error']}' : 'Request failed (${res.statusCode})');
    }
    return decoded;
  }
}
