import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kasir/pos/pos_api.dart';

void main() {
  test(
    'loads products and saves a transaction using the backend contract',
    () async {
      final storage = MemoryPosSessionStore();
      Map<String, dynamic>? transactionBody;
      final client = PosApiClient(
        baseUrl: 'http://localhost:3000',
        sessionStore: storage,
        client: MockClient((request) async {
          if (request.url.path == '/auth/login') {
            expect(request.method, 'POST');
            return _jsonResponse({'success': true, 'data': _session.toJson()});
          }
          if (request.url.path == '/products') {
            expect(request.headers['authorization'], 'Bearer access-token');
            expect(request.url.queryParameters['is_active'], 'true');
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id': 'product-1',
                  'barcode': '8991002100011',
                  'name': 'Air Mineral 600ml',
                  'price': 4000,
                  'stock': 5,
                  'category': 'Minuman',
                },
              ],
              'meta': {'total_pages': 1},
            });
          }
          if (request.url.path == '/transactions') {
            transactionBody = jsonDecode(request.body) as Map<String, dynamic>;
            expect(request.headers['authorization'], 'Bearer access-token');
            return _jsonResponse({
              'success': true,
              'data': {'transaction_number': 'JTE-TEST'},
            });
          }
          throw StateError('Unexpected API request: ${request.url}');
        }),
      );

      await client.login('kasir', 'secret');
      final products = await client.products();
      await client.createTransaction(
        items: [(productId: products.single.id, quantity: 2)],
        paymentAmount: 10000,
        paymentMethod: 'cash',
        clientTransactionId: 'client-transaction-1',
      );

      expect(products.single.name, 'Air Mineral 600ml');
      expect(products.single.price, 4000);
      expect(transactionBody, {
        'client_transaction_id': 'client-transaction-1',
        'items': [
          {'product_id': 'product-1', 'quantity': 2},
        ],
        'payment_amount': 10000,
        'payment_method': 'cash',
      });
      expect(storage.value, isNotNull);
    },
  );

  test('refreshes an expired access token before loading products', () async {
    final storage = MemoryPosSessionStore()
      ..value = jsonEncode(_session.toJson());
    final seenAccessTokens = <String>[];
    final client = PosApiClient(
      baseUrl: 'http://localhost:3000',
      sessionStore: storage,
      client: MockClient((request) async {
        if (request.url.path == '/products') {
          seenAccessTokens.add(request.headers['authorization']!);
          if (seenAccessTokens.length == 1) {
            return _jsonResponse({
              'success': false,
              'message': 'Invalid or expired access token',
            }, statusCode: 401);
          }
          return _jsonResponse({
            'success': true,
            'data': [],
            'meta': {'total_pages': 1},
          });
        }
        if (request.url.path == '/auth/refresh') {
          expect(jsonDecode(request.body), {'refresh_token': 'refresh-token'});
          return _jsonResponse({
            'success': true,
            'data': {
              'user': {
                'id': 'user-1',
                'username': 'kasir',
                'full_name': 'Karyawan',
                'role': 'KASIR',
              },
              'access_token': 'new-access-token',
              'refresh_token': 'new-refresh-token',
            },
          });
        }
        throw StateError('Unexpected API request: ${request.url}');
      }),
    );

    await client.restoreSession();
    expect(await client.products(), isEmpty);
    expect(seenAccessTokens, [
      'Bearer access-token',
      'Bearer new-access-token',
    ]);
    expect(jsonDecode(storage.value!)['refresh_token'], 'new-refresh-token');
  });
}

const _session = OperatorSession(
  id: 'user-1',
  username: 'kasir',
  fullName: 'Karyawan',
  role: 'KASIR',
  accessToken: 'access-token',
  refreshToken: 'refresh-token',
);

http.Response _jsonResponse(Object body, {int statusCode = 200}) =>
    http.Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json'},
    );

class MemoryPosSessionStore implements PosSessionStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}
