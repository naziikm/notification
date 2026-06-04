import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:push_noti/models/user_session.dart';

class FrappeAuthException implements Exception {
  FrappeAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class FrappeAuthService {
  FrappeAuthService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? _sessionCookie;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_sessionCookie case final cookie?) 'Cookie': cookie,
      };

  /// Login to ERPNext/Frappe and resolve linked Employee ID (e.g. HR-EMP-00001).
  Future<UserSession> login({
    required String username,
    required String password,
  }) async {
    final loginUrl = Uri.parse('$baseUrl/api/method/login');
    final loginResponse = await _client.post(
      loginUrl,
      headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: jsonEncode({'usr': username, 'pwd': password}),
    );

    if (loginResponse.statusCode != 200) {
      throw FrappeAuthException('Login failed (${loginResponse.statusCode})');
    }

    final loginBody = jsonDecode(loginResponse.body) as Map<String, dynamic>;
    if (loginBody['message'] != 'Logged In') {
      throw FrappeAuthException(
        loginBody['message']?.toString() ?? 'Invalid credentials',
      );
    }

    _sessionCookie = _extractCookie(loginResponse.headers['set-cookie']);
    if (_sessionCookie == null) {
      throw FrappeAuthException('No session cookie received from server');
    }

    final loggedUser = await _getLoggedUser();
    final employee = await _getEmployeeForUser(loggedUser);

    return UserSession(
      username: loggedUser,
      employeeId: employee['name'] as String,
      employeeName: employee['employee_name'] as String? ?? '',
      siteUrl: baseUrl,
    );
  }

  Future<String> _getLoggedUser() async {
    final url = Uri.parse('$baseUrl/api/method/frappe.auth.get_logged_user');
    final response = await _client.get(url, headers: _headers);

    if (response.statusCode != 200) {
      throw FrappeAuthException('Could not fetch logged-in user');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final user = body['message']?.toString();
    if (user == null || user.isEmpty || user == 'Guest') {
      throw FrappeAuthException('Not authenticated');
    }
    return user;
  }

  Future<Map<String, dynamic>> _getEmployeeForUser(String userId) async {
    final filters = jsonEncode([
      ['user_id', '=', userId],
    ]);
    final fields = jsonEncode(['name', 'employee_name', 'user_id']);
    final url = Uri.parse(
      '$baseUrl/api/resource/Employee?filters=${Uri.encodeComponent(filters)}&fields=${Uri.encodeComponent(fields)}&limit_page_length=1',
    );

    final response = await _client.get(url, headers: _headers);
    if (response.statusCode != 200) {
      throw FrappeAuthException('Could not fetch employee record');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>?;
    if (data == null || data.isEmpty) {
      throw FrappeAuthException(
        'No Employee linked to user "$userId". Link user_id on the Employee record in ERPNext.',
      );
    }

    return data.first as Map<String, dynamic>;
  }

  String? _extractCookie(String? setCookie) {
    if (setCookie == null) return null;
    final match = RegExp(r'sid=([^;]+)').firstMatch(setCookie);
    if (match == null) return null;
    return 'sid=${match.group(1)}';
  }

  void dispose() => _client.close();
}
