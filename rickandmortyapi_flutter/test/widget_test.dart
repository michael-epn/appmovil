import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rick_and_morty_api/main.dart';

void main() {
  testWidgets(
      'loads characters from the API and fetches the next page on scroll',
      (tester) async {
    final requestedPages = <String>[];
    final client = MockClient((request) async {
      final page = request.url.queryParameters['page'] ?? '1';
      requestedPages.add(page);
      final isFirstPage = page == '1';
      return httpResponse(
        infoNext: isFirstPage
            ? 'https://rickandmortyapi.com/api/character?page=2'
            : null,
        results: isFirstPage
            ? List.generate(20, (index) => characterJson('Character $index'))
            : [characterJson('Rick Sanchez')],
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: CharacterList(client: client)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Character 0'), findsOneWidget);
    expect(find.text('Human · Alive · Earth'), findsWidgets);
    expect(requestedPages, ['1']);

    await tester.drag(find.byType(ListView), const Offset(0, -2500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Rick Sanchez'), findsOneWidget);
    expect(requestedPages, ['1', '2']);

    await tester.pumpWidget(const SizedBox());
    client.close();
  });
}

Map<String, dynamic> characterJson(String name) => {
      'name': name,
      'status': 'Alive',
      'species': 'Human',
      'origin': {'name': 'Earth'},
      'image': 'https://example.com/avatar.png',
    };

http.Response httpResponse({
  required String? infoNext,
  required List<Map<String, dynamic>> results,
}) {
  return http.Response(
    jsonEncode({
      'info': {'next': infoNext},
      'results': results,
    }),
    200,
    headers: {'content-type': 'application/json'},
  );
}
