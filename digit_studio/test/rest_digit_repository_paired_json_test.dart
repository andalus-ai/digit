import 'dart:convert';

import 'package:digit_studio/digit_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('REST repository writes and reads unknown paired JSON fields', () async {
    final document = <String, Object?>{
      'id': 'factory-a',
      'name': 'Factory A',
      'domainType': 'factory',
      'futureRootField': {'vendor': 'extension-x'},
      'elements': [
        {
          'id': 'machine-01',
          'futureElementField': 'keep-me',
        },
      ],
    };
    http.Request? savedRequest;
    final client = MockClient((request) async {
      if (request.method == 'PUT') {
        savedRequest = request;
        return http.Response('', 204);
      }
      if (request.method == 'GET') {
        return http.Response(jsonEncode(document), 200);
      }
      return http.Response('', 405);
    });
    final repository = RestLayoutRepository(
      LayoutBackendConfig(baseUrl: Uri.parse('https://digit.example/api/layouts')),
      client: client,
    );

    await repository.saveJson(document);
    expect(savedRequest, isNotNull);
    expect(savedRequest!.url.path, '/api/layouts/factory-a');
    expect(
      jsonDecode(savedRequest!.body),
      document,
    );

    final loaded = await repository.findJson('factory-a');
    expect(loaded?['futureRootField'], {'vendor': 'extension-x'});
    final element = (loaded?['elements'] as List).single as Map;
    expect(element['futureElementField'], 'keep-me');

    repository.dispose();
  });
}
