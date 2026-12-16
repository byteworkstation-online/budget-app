import 'dart:convert';

import 'package:http/http.dart' as http;

/// Talks to the same server as the web app (server.py). Saves carry the
/// X-Budget-Client header: the server refuses saves from clients that don't
/// know the current data shape.
class Api {
  static const base = 'https://expensetracker.byteworkstation.online';
  static const _client = {'X-Budget-Client': '3'};
  static const _timeout = Duration(seconds: 20);

  Future<Map<String, Map<String, dynamic>>> getMonths() async {
    final r = await http.get(Uri.parse('$base/api/months'), headers: _client).timeout(_timeout);
    _check(r);
    final out = <String, Map<String, dynamic>>{};
    for (final row in (jsonDecode(r.body) as List)) {
      if (row is Map<String, dynamic> && row['id'] is String && row['data'] is Map<String, dynamic>) {
        out[row['id'] as String] = row['data'] as Map<String, dynamic>;
      }
    }
    return out;
  }

  Future<List<dynamic>> getLoans() async {
    final r = await http.get(Uri.parse('$base/api/loans'), headers: _client).timeout(_timeout);
    _check(r);
    final body = jsonDecode(r.body);
    final data = body is Map ? body['data'] : null;
    return data is List ? data : <dynamic>[];
  }

  Future<void> putMonth(String id, Map<String, dynamic> data) async {
    final r = await http
        .put(Uri.parse('$base/api/months/$id'), headers: {..._client, 'Content-Type': 'application/json'}, body: jsonEncode(data))
        .timeout(_timeout);
    _check(r);
  }

  Future<void> putLoans(List<dynamic> loans) async {
    final r = await http
        .put(Uri.parse('$base/api/loans'), headers: {..._client, 'Content-Type': 'application/json'}, body: jsonEncode(loans))
        .timeout(_timeout);
    _check(r);
  }

  void _check(http.Response r) {
    if (r.statusCode == 409) throw ApiError('This app is out of date. Install the newest version.');
    if (r.statusCode < 200 || r.statusCode >= 300) throw ApiError('Server error (${r.statusCode}).');
  }
}

class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}
