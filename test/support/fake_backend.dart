// A fake backend for widget tests and screen renders: answers the app's API requests with canned
// JSON, in the backend's response format, instead of going to the network.
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hydrate_mobile_flutter/src/models/auth.dart';
import 'package:hydrate_mobile_flutter/src/utils/api.dart' as api;
import 'package:hydrate_mobile_flutter/src/utils/stores.dart';

class FakeResponse {
  final int status;
  final Object? body;

  const FakeResponse(this.status, [this.body]);
}

class FakeBackend {
  static const baseUrl = 'http://fake-backend.test';

  // Keyed by "METHOD path", where path is everything after /api/ without the query string
  final Map<String, FakeResponse Function(http.Request request)> _routes = {};

  // Every request the app made, for checking what it sent
  final List<http.Request> requests = [];

  FakeBackend() {
    // The signed in user's token is always valid
    on('GET', 'auth', null);
  }

  void on(String method, String path, Object? body, {int status = 200}) {
    _routes['$method $path'] = (_) => FakeResponse(status, body);
  }

  void onRequest(String method, String path, FakeResponse Function(http.Request request) respond) {
    _routes['$method $path'] = respond;
  }

  // Requests the app made to a path, optionally only those with a given method
  List<http.Request> requestsTo(String path, {String? method}) => requests
      .where((request) => request.url.path == '/api/$path' && (method == null || request.method == method))
      .toList();

  // Points the app at this backend and signs in as the given user (or stays signed out for null)
  void install({String? username = 'alice'}) {
    dotenv.testLoad(fileInput: 'BACKEND_API_URL=$baseUrl');
    // Tokens are kept in secure storage, which is a plugin, so use its in-memory test version
    FlutterSecureStorage.setMockInitialValues({});
    api.httpClient = MockClient(_handle);
    if (username == null) {
      useTokenStore().clearTokens();
      return;
    }
    useTokenStore().setTokens(AuthSuccessResponse(
      accessToken: 'fake-access-token',
      refreshToken: 'fake-refresh-token',
      tokenType: 'Bearer',
      expires: DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000,
      username: username,
    ));
  }

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path.replaceFirst('/api/', '');
    final route = _routes['${request.method} $path'];
    if (route == null) {
      return http.Response('No fake response for ${request.method} $path', 404);
    }
    final response = route(request);
    final body = response.body;
    return http.Response(body is String ? body : jsonEncode(body), response.status,
        headers: {'content-type': 'application/json'});
  }
}
