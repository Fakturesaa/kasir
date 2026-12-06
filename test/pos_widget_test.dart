import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasir/main.dart';
import 'package:kasir/pos/pos_api.dart';

void main() {
  testWidgets('desktop layout shows products loaded from the API', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FakeCashierApi();

    await tester.pumpWidget(JteMartApp(api: api));
    await tester.pump();
    await tester.pump();

    expect(find.text('Kasir'), findsWidgets);
    expect(find.text('Air Mineral 600ml'), findsOneWidget);
  });

  testWidgets('mobile layout shows cashier navigation', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(JteMartApp(api: FakeCashierApi()));
    await tester.pump();
    await tester.pump();

    expect(find.text('JTE Mart'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Kasir'), findsWidgets);
  });

  testWidgets('checkout saves the transaction through the API', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FakeCashierApi();

    await tester.pumpWidget(JteMartApp(api: api));
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.text('Air Mineral 600ml'));
    await tester.tap(find.text('Air Mineral 600ml'));
    await tester.pump();
    await tester.tap(find.byTooltip('Keranjang'));
    await tester.pumpAndSettle();
    expect(find.text('Air Mineral 600ml'), findsNWidgets(2));
    await tester.tap(find.text('Lanjut ke pembayaran'));
    await tester.pumpAndSettle();
    final paymentInput = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Jumlah diterima',
    );
    await tester.enterText(paymentInput, '5000');
    await tester.pump();
    final payButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Selesaikan transaksi'),
    );
    expect(payButton.onPressed, isNotNull);
    await tester.tap(find.text('Selesaikan transaksi'));
    await tester.pumpAndSettle();

    expect(api.savedAmount, isNotNull);
    expect(api.savedItems, [(productId: 'product-1', quantity: 1)]);
    expect(api.savedAmount, 5000);
    expect(api.savedMethod, 'cash');
    expect(
      find.text('Transaksi berhasil disimpan ke database'),
      findsOneWidget,
    );
  });

  testWidgets('signed-out employee can log in', (WidgetTester tester) async {
    final api = FakeCashierApi(startSignedIn: false);

    await tester.pumpWidget(JteMartApp(api: api));
    await tester.pump();
    await tester.pump();

    expect(find.text('Masuk ke JTE Mart'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'kasir');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Air Mineral 600ml'), findsOneWidget);
  });
}

class FakeCashierApi implements CashierApi {
  FakeCashierApi({bool startSignedIn = true})
    : currentSession = startSignedIn ? _session : null;

  static const _session = OperatorSession(
    id: 'user-1',
    username: 'kasir',
    fullName: 'Karyawan Kasir',
    role: 'KASIR',
    accessToken: 'access-token',
    refreshToken: 'refresh-token',
  );

  OperatorSession? currentSession;
  List<({String productId, int quantity})> savedItems = [];
  double? savedAmount;
  String? savedMethod;

  @override
  Future<void> clearSession() async {
    currentSession = null;
  }

  @override
  Future<Map<String, dynamic>> createTransaction({
    required List<({String productId, int quantity})> items,
    required double paymentAmount,
    required String paymentMethod,
    required String clientTransactionId,
  }) async {
    savedItems = items;
    savedAmount = paymentAmount;
    savedMethod = paymentMethod;
    return {'transaction_number': 'JTE-TEST'};
  }

  @override
  Future<void> logout() async {
    currentSession = null;
  }

  @override
  Future<OperatorSession> login(String username, String password) async {
    currentSession = _session;
    return _session;
  }

  @override
  Future<List<PosProduct>> products() async => const [
    PosProduct(
      id: 'product-1',
      name: 'Air Mineral 600ml',
      category: 'Minuman',
      barcode: '8991002100011',
      price: 4000,
      stock: 30,
      icon: Icons.water_drop_outlined,
    ),
  ];

  @override
  Future<PosProduct> createProduct({
    required String barcode,
    required String name,
    required double price,
    required double stock,
    required String category,
  }) async => PosProduct(
    id: 'created-product',
    name: name,
    category: category,
    barcode: barcode,
    price: price,
    stock: stock,
    icon: Icons.inventory_2_outlined,
  );

  @override
  Future<PosProduct> updateProduct({
    required String id,
    required String barcode,
    required String name,
    required double price,
    required String category,
    required bool isActive,
  }) async => PosProduct(
    id: id,
    name: name,
    category: category,
    barcode: barcode,
    price: price,
    stock: 30,
    icon: Icons.inventory_2_outlined,
  );

  @override
  Future<void> deleteProduct(String id) async {}

  @override
  Future<List<StockItem>> stockItems() async => const [];

  @override
  Future<Map<String, dynamic>> adjustStock({
    required String productId,
    required String changeType,
    required double quantity,
    String? note,
  }) async => const {};

  @override
  Future<List<TransactionRecord>> transactions() async => const [];

  @override
  Future<TodaySalesSummary> todaySummary() async =>
      const TodaySalesSummary(
        totalTransactions: 0,
        totalItems: 0,
        totalSales: 0,
      );

  @override
  Future<OperatorSession?> restoreSession() async => currentSession;
}
