import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class OperatorSession {
  const OperatorSession({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.accessToken,
    required this.refreshToken,
  });

  final String id;
  final String username;
  final String fullName;
  final String role;
  final String accessToken;
  final String refreshToken;

  factory OperatorSession.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException('Data pengguna dari server tidak valid.');
    }
    return OperatorSession(
      id: _stringValue(user['id']),
      username: _stringValue(user['username']),
      fullName: _stringValue(user['full_name']),
      role: _stringValue(user['role']),
      accessToken: _stringValue(json['access_token']),
      refreshToken: _stringValue(json['refresh_token']),
    );
  }

  Map<String, Object?> toJson() => {
    'user': {
      'id': id,
      'username': username,
      'full_name': fullName,
      'role': role,
    },
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };
}

class PosProduct {
  const PosProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.barcode,
    required this.price,
    required this.stock,
    required this.icon,
  });

  final String id;
  final String name;
  final String category;
  final String barcode;
  final double price;
  final double stock;
  final IconData icon;

  factory PosProduct.fromJson(Map<String, dynamic> json) {
    final category = json['category'] is String
        ? json['category'] as String
        : 'Lainnya';
    final icon = switch (category.toLowerCase()) {
      'minuman' => Icons.water_drop_outlined,
      'makanan' => Icons.ramen_dining_outlined,
      'snack' => Icons.cookie_outlined,
      _ => Icons.inventory_2_outlined,
    };
    return PosProduct(
      id: _stringValue(json['id']),
      name: _stringValue(json['name']),
      category: category,
      barcode: _stringValue(json['barcode']),
      price: _numberValue(json['price']),
      stock: _numberValue(json['stock']),
      icon: icon,
    );
  }
}

class StockItem {
  const StockItem({
    required this.productId,
    required this.barcode,
    required this.name,
    required this.stock,
    required this.minStock,
    required this.unit,
    required this.isLowStock,
  });

  final String productId;
  final String barcode;
  final String name;
  final double stock;
  final double minStock;
  final String unit;
  final bool isLowStock;

  factory StockItem.fromJson(Map<String, dynamic> json) {
    return StockItem(
      productId: _stringValue(json['product_id']),
      barcode: _stringValue(json['barcode']),
      name: _stringValue(json['name']),
      stock: _numberValue(json['stock']),
      minStock: _numberValue(json['min_stock']),
      unit: _stringValue(json['unit']),
      isLowStock: json['is_low_stock'] == true,
    );
  }
}

class StockLogItem {
  const StockLogItem({
    required this.id,
    required this.productId,
    required this.changeType,
    required this.quantityChange,
    required this.previousStock,
    required this.newStock,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String productId;
  final String changeType;
  final double quantityChange;
  final double previousStock;
  final double newStock;
  final String? note;
  final DateTime? createdAt;

  factory StockLogItem.fromJson(Map<String, dynamic> json) {
    return StockLogItem(
      id: _stringValue(json['id']),
      productId: _stringValue(json['product_id']),
      changeType: _stringValue(json['change_type']),
      quantityChange: _numberValue(json['quantity_change']),
      previousStock: _numberValue(json['previous_stock']),
      newStock: _numberValue(json['new_stock']),
      note: json['note'] is String ? json['note'] as String : null,
      createdAt: _dateValue(json['created_at']),
    );
  }
}

class TransactionRecord {
  const TransactionRecord({
    required this.id,
    required this.number,
    required this.total,
    required this.paymentAmount,
    required this.changeAmount,
    required this.paymentMethod,
    required this.cashierName,
    required this.createdAt,
  });

  final String id;
  final String number;
  final double total;
  final double paymentAmount;
  final double changeAmount;
  final String paymentMethod;
  final String cashierName;
  final DateTime? createdAt;

  factory TransactionRecord.fromJson(Map<String, dynamic> json) {
    final cashier = json['cashier'];
    return TransactionRecord(
      id: _stringValue(json['id']),
      number: _stringValue(json['transaction_number']),
      total: _numberValue(json['total']),
      paymentAmount: _numberValue(json['payment_amount']),
      changeAmount: _numberValue(json['change_amount']),
      paymentMethod: _stringValue(json['payment_method']),
      cashierName: cashier is Map
          ? _stringValue(cashier['full_name'])
          : '',
      createdAt: _dateValue(json['created_at']),
    );
  }
}

class TodaySalesSummary {
  const TodaySalesSummary({
    required this.totalTransactions,
    required this.totalItems,
    required this.totalSales,
  });

  final int totalTransactions;
  final double totalItems;
  final double totalSales;

  factory TodaySalesSummary.fromJson(Map<String, dynamic> json) {
    return TodaySalesSummary(
      totalTransactions: _intValue(json['total_transactions'], fallback: 0),
      totalItems: _numberValue(json['total_items']),
      totalSales: _numberValue(json['total_sales']),
    );
  }
}

abstract interface class CashierApi {
  Future<OperatorSession?> restoreSession();

  Future<OperatorSession> login(String username, String password);

  Future<List<PosProduct>> products();

  Future<Map<String, dynamic>> createTransaction({
    required List<({String productId, int quantity})> items,
    required double paymentAmount,
    required String paymentMethod,
    required String clientTransactionId,
  });

  Future<PosProduct> createProduct({
    required String barcode,
    required String name,
    required double price,
    required double stock,
    required String category,
  });

  Future<PosProduct> updateProduct({
    required String id,
    required String barcode,
    required String name,
    required double price,
    required String category,
    required bool isActive,
  });

  Future<void> deleteProduct(String id);

  Future<List<StockItem>> stockItems();

  Future<Map<String, dynamic>> adjustStock({
    required String productId,
    required String changeType,
    required double quantity,
    String? note,
  });

  Future<List<TransactionRecord>> transactions();

  Future<TodaySalesSummary> todaySummary();

  Future<void> logout();

  Future<void> clearSession();
}

class PosApiException implements Exception {
  const PosApiException(this.message, {this.sessionExpired = false});

  final String message;
  final bool sessionExpired;

  @override
  String toString() => message;
}

abstract interface class PosSessionStore {
  Future<String?> read();

  Future<void> write(String value);

  Future<void> delete();
}

class SecurePosSessionStore implements PosSessionStore {
  SecurePosSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'jte_mart_operator_session';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _sessionKey);

  @override
  Future<void> write(String value) =>
      _storage.write(key: _sessionKey, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _sessionKey);
}

class PosApiClient implements CashierApi {
  PosApiClient({
    String? baseUrl,
    http.Client? client,
    PosSessionStore? sessionStore,
  }) : _baseUrl = _normalizeBaseUrl(
         baseUrl ?? const String.fromEnvironment('API_BASE_URL'),
       ),
       _client = client ?? http.Client(),
       _storage = sessionStore ?? SecurePosSessionStore();

  final String _baseUrl;
  final http.Client _client;
  final PosSessionStore _storage;
  OperatorSession? _session;

  static String _normalizeBaseUrl(String configured) {
    final value = configured.trim().isNotEmpty
        ? configured.trim()
        : defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';
    return value.replaceFirst(RegExp(r'/+$'), '');
  }

  @override
  Future<OperatorSession?> restoreSession() async {
    final json = await _storage.read();
    if (json == null) return null;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Sesi tersimpan tidak valid.');
      }
      final session = OperatorSession.fromJson(decoded);
      if (session.accessToken.isEmpty || session.refreshToken.isEmpty) {
        throw const FormatException('Token sesi tidak tersedia.');
      }
      _session = session;
      return session;
    } on FormatException {
      await clearSession();
      return null;
    }
  }

  @override
  Future<OperatorSession> login(String username, String password) async {
    final envelope = await _request(
      'POST',
      '/auth/login',
      authenticated: false,
      body: {'username': username, 'password': password},
    );
    final session = OperatorSession.fromJson(_mapValue(envelope['data']));
    await _saveSession(session);
    return session;
  }

  @override
  Future<List<PosProduct>> products() async {
    final result = <PosProduct>[];
    var page = 1;
    var totalPages = 1;
    do {
      final envelope = await _request(
        'GET',
        '/products',
        query: {'page': '$page', 'page_size': '100', 'is_active': 'true'},
      );
      final rows = envelope['data'];
      final meta = _mapValue(envelope['meta']);
      if (rows is! List) {
        throw const PosApiException('Format daftar produk dari server salah.');
      }
      result.addAll(rows.map((row) => PosProduct.fromJson(_mapValue(row))));
      totalPages = _intValue(meta['total_pages'], fallback: 1);
      page++;
    } while (page <= totalPages);
    return result;
  }

  @override
  Future<Map<String, dynamic>> createTransaction({
    required List<({String productId, int quantity})> items,
    required double paymentAmount,
    required String paymentMethod,
    required String clientTransactionId,
  }) async {
    final envelope = await _request(
      'POST',
      '/transactions',
      body: {
        'client_transaction_id': clientTransactionId,
        'items': [
          for (final item in items)
            {'product_id': item.productId, 'quantity': item.quantity},
        ],
        'payment_amount': paymentAmount,
        'payment_method': paymentMethod,
      },
    );
    return _mapValue(envelope['data']);
  }

  @override
  Future<PosProduct> createProduct({
    required String barcode,
    required String name,
    required double price,
    required double stock,
    required String category,
  }) async {
    final envelope = await _request(
      'POST',
      '/products',
      body: {
        'barcode': barcode,
        'name': name,
        'price': price,
        'stock': stock,
        'category': category,
      },
    );
    return PosProduct.fromJson(_mapValue(envelope['data']));
  }

  @override
  Future<PosProduct> updateProduct({
    required String id,
    required String barcode,
    required String name,
    required double price,
    required String category,
    required bool isActive,
  }) async {
    final envelope = await _request(
      'PATCH',
      '/products/$id',
      body: {
        'barcode': barcode,
        'name': name,
        'price': price,
        'category': category,
        'is_active': isActive,
      },
    );
    return PosProduct.fromJson(_mapValue(envelope['data']));
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _request('DELETE', '/products/$id');
  }

  @override
  Future<List<StockItem>> stockItems() async {
    final envelope = await _request('GET', '/stock');
    final rows = envelope['data'];
    if (rows is! List) {
      throw const PosApiException('Format data stok dari server salah.');
    }
    return rows.map((row) => StockItem.fromJson(_mapValue(row))).toList();
  }

  @override
  Future<Map<String, dynamic>> adjustStock({
    required String productId,
    required String changeType,
    required double quantity,
    String? note,
  }) async {
    final envelope = await _request(
      'POST',
      '/stock/adjustments',
      body: {
        'product_id': productId,
        'change_type': changeType,
        'quantity': quantity,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return _mapValue(envelope['data']);
  }

  @override
  Future<List<TransactionRecord>> transactions() async {
    final result = <TransactionRecord>[];
    var page = 1;
    var totalPages = 1;
    do {
      final envelope = await _request(
        'GET',
        '/transactions',
        query: {'page': '$page', 'page_size': '100'},
      );
      final rows = envelope['data'];
      final meta = _mapValue(envelope['meta']);
      if (rows is! List) {
        throw const PosApiException('Format riwayat transaksi salah.');
      }
      result.addAll(
        rows.map((row) => TransactionRecord.fromJson(_mapValue(row))),
      );
      totalPages = _intValue(meta['total_pages'], fallback: 1);
      page++;
    } while (page <= totalPages);
    return result;
  }

  @override
  Future<TodaySalesSummary> todaySummary() async {
    final envelope = await _request('GET', '/transactions/summary/today');
    return TodaySalesSummary.fromJson(_mapValue(envelope['data']));
  }

  @override
  Future<void> logout() async {
    try {
      if (_session != null) {
        await _request('POST', '/auth/logout');
      }
    } finally {
      await clearSession();
    }
  }

  @override
  Future<void> clearSession() async {
    _session = null;
    await _storage.delete();
  }

  Future<void> _saveSession(OperatorSession session) async {
    _session = session;
    await _storage.write(jsonEncode(session.toJson()));
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool authenticated = true,
    bool retryAfterRefresh = true,
  }) async {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
    final request = http.Request(method, uri);
    request.headers['accept'] = 'application/json';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (authenticated) {
      final accessToken = _session?.accessToken;
      if (accessToken == null || accessToken.isEmpty) {
        throw const PosApiException(
          'Sesi kasir berakhir. Silakan masuk kembali.',
          sessionExpired: true,
        );
      }
      request.headers['authorization'] = 'Bearer $accessToken';
    }

    late final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 20)),
      ).timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const PosApiException(
        'Tidak dapat terhubung ke server. Periksa alamat API dan jaringan.',
      );
    } on TimeoutException {
      throw const PosApiException('Server terlalu lama merespons. Coba lagi.');
    }

    final payload = _decodeResponse(response);
    if (response.statusCode == 401 && authenticated) {
      if (retryAfterRefresh) {
        await _refreshSession();
        return _request(
          method,
          path,
          query: query,
          body: body,
          authenticated: authenticated,
          retryAfterRefresh: false,
        );
      }
      await clearSession();
      throw const PosApiException(
        'Sesi kasir berakhir. Silakan masuk kembali.',
        sessionExpired: true,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PosApiException(_errorMessage(payload));
    }
    if (payload is! Map<String, dynamic> || payload['success'] != true) {
      throw const PosApiException('Format respons server tidak valid.');
    }
    return payload;
  }

  Future<void> _refreshSession() async {
    final session = _session;
    if (session == null || session.refreshToken.isEmpty) {
      await clearSession();
      throw const PosApiException(
        'Sesi kasir berakhir. Silakan masuk kembali.',
        sessionExpired: true,
      );
    }
    final uri = Uri.parse('$_baseUrl/auth/refresh');
    final request = http.Request('POST', uri)
      ..headers['accept'] = 'application/json'
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode({'refresh_token': session.refreshToken});
    late final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 20)),
      ).timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const PosApiException(
        'Tidak dapat terhubung ke server. Periksa alamat API dan jaringan.',
      );
    } on TimeoutException {
      throw const PosApiException('Server terlalu lama merespons. Coba lagi.');
    }
    final payload = _decodeResponse(response);
    if (response.statusCode == 401) {
      await clearSession();
      throw const PosApiException(
        'Sesi kasir berakhir. Silakan masuk kembali.',
        sessionExpired: true,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PosApiException(_errorMessage(payload));
    }
    if (payload is! Map<String, dynamic> || payload['success'] != true) {
      throw const PosApiException('Format respons server tidak valid.');
    }
    final tokens = _mapValue(payload['data']);
    await _saveSession(
      OperatorSession(
        id: session.id,
        username: session.username,
        fullName: session.fullName,
        role: session.role,
        accessToken: _stringValue(tokens['access_token']),
        refreshToken: _stringValue(tokens['refresh_token']),
      ),
    );
  }

  Object? _decodeResponse(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const PosApiException('Server mengirim respons yang tidak valid.');
    }
  }

  String _errorMessage(Object? payload) {
    if (payload is Map<String, dynamic>) {
      final errors = payload['errors'];
      if (errors is List && errors.isNotEmpty) {
        return errors.join('\n');
      }
      if (payload['message'] is String) return payload['message'] as String;
    }
    return 'Permintaan ke server gagal.';
  }

  static String newTransactionId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

Map<String, dynamic> _mapValue(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const PosApiException('Format data dari server tidak valid.');
}

String _stringValue(Object? value) {
  if (value is String) return value;
  throw const PosApiException('Data teks dari server tidak valid.');
}

double _numberValue(Object? value) {
  if (value is num) return value.toDouble();
  throw const PosApiException('Data angka dari server tidak valid.');
}

int _intValue(Object? value, {required int fallback}) {
  if (value is int) return value;
  return fallback;
}

DateTime? _dateValue(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}
