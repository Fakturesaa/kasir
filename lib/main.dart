import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kasir/pos/pos_api.dart';

void main() {
  runApp(JteMartApp());
}

class JteMartApp extends StatelessWidget {
  JteMartApp({super.key, CashierApi? api}) : api = api ?? PosApiClient();

  final CashierApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JTE Mart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3F6F9),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1769AA),
          brightness: Brightness.light,
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 30,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
          titleLarge: TextStyle(fontWeight: FontWeight.w800),
          titleMedium: TextStyle(fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(height: 1.35),
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: Color(0xFFE1E8EF)),
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDCE4EC)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDCE4EC)),
          ),
        ),
      ),
      home: _AuthGate(api: api),
    );
  }
}

class CartItem {
  CartItem({required this.product, required this.quantity});

  final PosProduct product;
  int quantity;
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.api});

  final CashierApi api;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  OperatorSession? session;
  String? restoreError;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      loading = true;
      restoreError = null;
    });
    try {
      session = await widget.api.restoreSession();
    } on Exception catch (error) {
      restoreError = error.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _logout() async {
    String? error;
    try {
      await widget.api.logout();
    } on Exception catch (exception) {
      error = exception.toString();
    }
    if (mounted) {
      setState(() {
        session = null;
        restoreError = error;
      });
    }
  }

  Future<void> _expireSession() async {
    await widget.api.clearSession();
    if (mounted) setState(() => session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final activeSession = session;
    if (activeSession != null) {
      return PosShell(
        api: widget.api,
        session: activeSession,
        onLogout: _logout,
        onSessionExpired: _expireSession,
      );
    }
    return _LoginScreen(
      api: widget.api,
      initialError: restoreError,
      onAuthenticated: (value) => setState(() {
        session = value;
        restoreError = null;
      }),
      onRetryRestore: _restoreSession,
    );
  }
}

class _LoginScreen extends StatefulWidget {
  const _LoginScreen({
    required this.api,
    required this.initialError,
    required this.onAuthenticated,
    required this.onRetryRestore,
  });

  final CashierApi api;
  final String? initialError;
  final ValueChanged<OperatorSession> onAuthenticated;
  final Future<void> Function() onRetryRestore;

  @override
  State<_LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<_LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  String? error;
  bool submitting = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final session = await widget.api.login(
        usernameController.text.trim(),
        passwordController.text,
      );
      if (mounted) widget.onAuthenticated(session);
    } on Exception catch (exception) {
      if (mounted) setState(() => error = exception.toString());
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.storefront_rounded,
                        color: Color(0xFF1769AA),
                        size: 44,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Masuk ke JTE Mart',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF172B43),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Gunakan akun karyawan untuk membuka kasir.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.blueGrey.shade600),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: usernameController,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'Masukkan username.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: passwordController,
                        obscureText: obscurePassword,
                        onFieldSubmitted: (_) => _login(),
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: obscurePassword
                                ? 'Tampilkan password'
                                : 'Sembunyikan password',
                            onPressed: () => setState(
                              () => obscurePassword = !obscurePassword,
                            ),
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'Masukkan password.'
                            : null,
                      ),
                      if (error != null || widget.initialError != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          error ?? widget.initialError!,
                          style: const TextStyle(
                            color: Color(0xFFB3261E),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: submitting ? null : _login,
                          child: submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Masuk'),
                        ),
                      ),
                      if (widget.initialError != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: widget.onRetryRestore,
                          child: const Text('Coba pulihkan sesi lagi'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PosShell extends StatefulWidget {
  const PosShell({
    super.key,
    required this.api,
    required this.session,
    required this.onLogout,
    required this.onSessionExpired,
  });

  final CashierApi api;
  final OperatorSession session;
  final Future<void> Function() onLogout;
  final Future<void> Function() onSessionExpired;

  @override
  State<PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<PosShell> {
  int selectedNav = 0;
  final List<CartItem> cart = [];
  List<PosProduct> products = [];
  List<StockItem> stockItems = [];
  List<TransactionRecord> transactions = [];
  TodaySalesSummary todaySummary = const TodaySalesSummary(
    totalTransactions: 0,
    totalItems: 0,
    totalSales: 0,
  );
  final searchController = TextEditingController();
  String selectedCategory = 'Semua';
  bool loadingProducts = true;
  String? productsError;
  bool loadingStock = false;
  bool loadingTransactions = false;
  String? stockError;
  String? transactionsError;
  String? paymentAttemptId;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadStock() async {
    setState(() {
      loadingStock = true;
      stockError = null;
    });
    try {
      final result = await widget.api.stockItems();
      if (mounted) setState(() => stockItems = result);
    } on PosApiException catch (error) {
      if (error.sessionExpired) {
        await widget.onSessionExpired();
      } else if (mounted) {
        setState(() => stockError = error.message);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => stockError = error.toString());
    } finally {
      if (mounted) setState(() => loadingStock = false);
    }
  }

  Future<void> _loadTransactions() async {
    setState(() {
      loadingTransactions = true;
      transactionsError = null;
    });
    try {
      final results = await Future.wait([
        widget.api.transactions(),
        widget.api.todaySummary(),
      ]);
      if (!mounted) return;
      setState(() {
        transactions = results[0] as List<TransactionRecord>;
        todaySummary = results[1] as TodaySalesSummary;
      });
    } on PosApiException catch (error) {
      if (error.sessionExpired) {
        await widget.onSessionExpired();
      } else if (mounted) {
        setState(() => transactionsError = error.message);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => transactionsError = error.toString());
    } finally {
      if (mounted) setState(() => loadingTransactions = false);
    }
  }

  Future<void> _loadProducts() async {
    setState(() {
      loadingProducts = true;
      productsError = null;
    });
    try {
      final result = await widget.api.products();
      if (mounted) setState(() => products = result);
    } on PosApiException catch (error) {
      if (error.sessionExpired) {
        await widget.onSessionExpired();
      } else if (mounted) {
        setState(() => productsError = error.message);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => productsError = error.toString());
    } finally {
      if (mounted) setState(() => loadingProducts = false);
    }
  }

  double get total =>
      cart.fold(0, (sum, item) => sum + item.product.price * item.quantity);

  int get itemCount => cart.fold(0, (sum, item) => sum + item.quantity);

  void addProduct(PosProduct product) {
    final index = cart.indexWhere(
      (item) => item.product.barcode == product.barcode,
    );
    if (product.stock < 1 ||
        (index >= 0 && cart[index].quantity >= product.stock)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stok ${product.name} tidak mencukupi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      if (index >= 0) {
        cart[index].quantity++;
      } else {
        cart.add(CartItem(product: product, quantity: 1));
      }
    });
  }

  void changeQuantity(CartItem item, int delta) {
    if (delta > 0 && item.quantity >= item.product.stock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stok ${item.product.name} tidak mencukupi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      item.quantity += delta;
      if (item.quantity <= 0) {
        cart.remove(item);
      }
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void _selectNav(int index) {
    setState(() => selectedNav = index);
    if (index == 2 && !loadingStock && stockItems.isEmpty) {
      unawaited(_loadStock());
    }
    if (index == 3 && !loadingTransactions && transactions.isEmpty) {
      unawaited(_loadTransactions());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    final navItems = const [
      (Icons.point_of_sale_outlined, 'Kasir'),
      (Icons.inventory_2_outlined, 'Produk'),
      (Icons.swap_vert, 'Stok'),
      (Icons.receipt_long_outlined, 'Transaksi'),
    ];

    final content = switch (selectedNav) {
      0 => _buildCashier(context),
      1 => _buildProductsPage(context),
      2 => _buildStockPage(context),
      3 => _buildTransactionsPage(context),
      _ => _buildCashier(context),
    };

    if (!isWide) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFFF3F6F9),
          surfaceTintColor: Colors.transparent,
          title: const Text(
            'JTE Mart',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Keluar',
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
            ),
            IconButton(
              tooltip: 'Keranjang',
              onPressed: () => _openCartSheet(context),
              icon: Badge(
                isLabelVisible: itemCount > 0,
                label: Text('$itemCount'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
          ],
        ),
        body: content,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedNav,
          onDestinationSelected: _selectNav,
          destinations: [
            for (final item in navItems)
              NavigationDestination(icon: Icon(item.$1), label: item.$2),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          _buildSidebar(navItems),
          Expanded(child: content),
        ],
      ),
    );
  }

  Future<void> _signOut() => widget.onLogout();

  Widget _buildSidebar(List<(IconData, String)> navItems) {
    return Container(
      width: 224,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      decoration: const BoxDecoration(
        color: Color(0xFF172B43),
        border: Border(right: BorderSide(color: Color(0xFF243D58))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 0, 10, 28),
            child: Row(
              children: [
                Icon(
                  Icons.storefront_rounded,
                  color: Color(0xFFF5CB46),
                  size: 30,
                ),
                SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JTE Mart',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'POS Kasir',
                      style: TextStyle(color: Color(0xFFB7C7D8), fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
          for (var i = 0; i < navItems.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: i == selectedNav
                    ? const Color(0xFFF5CB46)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _selectNav(i),
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Icon(
                          navItems[i].$1,
                          size: 20,
                          color: i == selectedNav
                              ? const Color(0xFF172B43)
                              : const Color(0xFFB7C7D8),
                        ),
                        const SizedBox(width: 11),
                        Text(
                          navItems[i].$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: i == selectedNav
                                ? const Color(0xFF172B43)
                                : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF344B65)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFF5CB46),
                  child: Text(
                    _initials(widget.session.fullName),
                    style: const TextStyle(
                      color: Color(0xFF172B43),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.session.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.session.role == 'ADMIN' ? 'Admin' : 'Kasir',
                        style: const TextStyle(
                          color: Color(0xFFB7C7D8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Keluar',
                  onPressed: _signOut,
                  color: const Color(0xFFB7C7D8),
                  icon: const Icon(Icons.logout, size: 19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashier(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final query = searchController.text.toLowerCase();
    final categories = [
      'Semua',
      ...products.map((product) => product.category).toSet().toList()..sort(),
    ];
    final visibleProducts = products.where((product) {
      final matchesCategory =
          selectedCategory == 'Semua' || product.category == selectedCategory;
      final matchesQuery =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.barcode.contains(query);
      return matchesCategory && matchesQuery;
    }).toList();

    final productsPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kasir',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pindai barang atau pilih dari daftar produk.',
                    style: TextStyle(color: Colors.blueGrey.shade600),
                  ),
                ],
              ),
            ),
            if (isWide)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE7F3EB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 9, color: Color(0xFF27834A)),
                    const SizedBox(width: 8),
                    Text(
                      'Shift aktif · ${widget.session.username}',
                      style: const TextStyle(
                        color: Color(0xFF23623B),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        TextField(
          controller: searchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Pindai barcode atau cari nama produk',
            prefixIcon: Icon(Icons.document_scanner_outlined),
            suffixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selectedCategory == category,
                    selectedColor: const Color(0xFF1769AA),
                    side: BorderSide(
                      color: selectedCategory == category
                          ? const Color(0xFF1769AA)
                          : const Color(0xFFDCE4EC),
                    ),
                    labelStyle: TextStyle(
                      color: selectedCategory == category
                          ? Colors.white
                          : const Color(0xFF42556A),
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: Colors.white,
                    onSelected: (_) =>
                        setState(() => selectedCategory = category),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: loadingProducts
              ? const Center(child: CircularProgressIndicator())
              : productsError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: Color(0xFFB3261E),
                        size: 38,
                      ),
                      const SizedBox(height: 10),
                      Text(productsError!, textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _loadProducts,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                )
              : visibleProducts.isEmpty
              ? Center(
                  child: Text(
                    products.isEmpty
                        ? 'Belum ada produk aktif di database.'
                        : 'Produk tidak ditemukan.',
                    textAlign: TextAlign.center,
                  ),
                )
              : GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        isWide && MediaQuery.sizeOf(context).width >= 1280
                        ? 3
                        : 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: isWide ? 1.18 : 0.92,
                  ),
                  itemCount: visibleProducts.length,
                  itemBuilder: (context, index) =>
                      _buildProductCard(visibleProducts[index]),
                ),
        ),
      ],
    );

    if (!isWide) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: productsPanel,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: Padding(
              padding: const EdgeInsets.only(right: 20),
              child: productsPanel,
            ),
          ),
          SizedBox(width: 350, child: _buildCartPanel(context)),
        ],
      ),
    );
  }

  Widget _buildProductCard(PosProduct product) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: product.stock > 0 ? () => addProduct(product) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    product.icon,
                    size: 38,
                    color: const Color(0xFF1769AA),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatRupiah(product.price),
                      style: const TextStyle(
                        color: Color(0xFF1769AA),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    product.stock > 0
                        ? '${_formatQuantity(product.stock)} stok'
                        : 'Habis',
                    style: TextStyle(
                      fontSize: 11,
                      color: product.stock > 0
                          ? const Color(0xFF708196)
                          : const Color(0xFFB3261E),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCartPanel(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 680),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE1E8EF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Keranjang',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3FB),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$itemCount item',
                    style: const TextStyle(
                      color: Color(0xFF1769AA),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: cart.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shopping_basket_outlined,
                          size: 44,
                          color: Color(0xFFAEB8AD),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Belum ada produk',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: cart.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final item = cart[index];
                      return Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.product.icon,
                              color: const Color(0xFF1769AA),
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.product.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  formatRupiah(item.product.price),
                                  style: TextStyle(
                                    color: const Color(0xFF708196),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _quantityControl(item),
                        ],
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      formatRupiah(total),
                      style: const TextStyle(
                        color: Color(0xFF172B43),
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: cart.isEmpty
                        ? null
                        : () => _openPaymentSheet(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1769AA),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFE7EDF3),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Lanjut ke pembayaran'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityControl(CartItem item) {
    return Container(
      height: 34,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFDCE4EC)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: () => changeQuantity(item, -1),
            icon: const Icon(Icons.remove, size: 16),
          ),
          SizedBox(
            width: 24,
            child: Text(
              '${item.quantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: () => changeQuantity(item, 1),
            icon: const Icon(Icons.add, size: 16),
          ),
        ],
      ),
    );
  }

  void _openCartSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.78,
          child: _buildCartPanel(sheetContext),
        ),
      ),
    );
  }

  void _openPaymentSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => _PaymentSheet(
        total: total,
        onPaid: (paymentAmount, paymentMethod, clientTransactionId) async {
          try {
            await widget.api.createTransaction(
              items: [
                for (final item in cart)
                  (productId: item.product.id, quantity: item.quantity),
              ],
              paymentAmount: paymentAmount,
              paymentMethod: paymentMethod,
              clientTransactionId: clientTransactionId,
            );
          } on PosApiException catch (error) {
            if (error.sessionExpired) {
              if (sheetContext.mounted) Navigator.pop(sheetContext);
              await widget.onSessionExpired();
            }
            rethrow;
          }
          if (!mounted || !context.mounted) return;
          setState(() => cart.clear());
          if (sheetContext.mounted) Navigator.pop(sheetContext);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Transaksi berhasil disimpan ke database'),
              behavior: SnackBarBehavior.floating,
              backgroundColor: Color(0xFF172B43),
            ),
          );
          unawaited(_loadProducts());
        },
      ),
    );
  }

  Widget _buildProductsPage(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 26 : 16, 20, isWide ? 26 : 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Produk',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                ),
              ),
              if (widget.session.role == 'ADMIN')
                FilledButton.icon(
                  onPressed: () => _openProductDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah produk'),
                ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loadProducts,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Kelola katalog, harga, kategori, dan status produk.',
            style: TextStyle(color: Colors.blueGrey.shade600),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: loadingProducts
                ? const Center(child: CircularProgressIndicator())
                : productsError != null
                ? _buildPageError(productsError!, _loadProducts)
                : products.isEmpty
                ? const Center(child: Text('Belum ada produk aktif.'))
                : ListView.separated(
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFEAF3FB),
                            child: Icon(product.icon, color: const Color(0xFF1769AA)),
                          ),
                          title: Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${product.category} · ${product.barcode}',
                          ),
                          trailing: SizedBox(
                            width: isWide ? 260 : 150,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    formatRupiah(product.price),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      color: Color(0xFF1769AA),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (widget.session.role == 'ADMIN') ...[
                                  IconButton(
                                    tooltip: 'Edit produk',
                                    onPressed: () =>
                                        _openProductDialog(context, product: product),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Nonaktifkan produk',
                                    onPressed: () =>
                                        _confirmDeleteProduct(context, product),
                                    icon: const Icon(Icons.delete_outline),
                                    color: const Color(0xFFB3261E),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockPage(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final lowCount = stockItems.where((item) => item.isLowStock).length;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 26 : 16, 20, isWide ? 26 : 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Stok',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loadStock,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Pantau stok minimum dan lakukan penyesuaian.',
            style: TextStyle(color: Colors.blueGrey.shade600),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  'Produk',
                  '${stockItems.length}',
                  Icons.inventory_2_outlined,
                  const Color(0xFF1769AA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  'Stok rendah',
                  '$lowCount',
                  Icons.warning_amber_rounded,
                  lowCount > 0
                      ? const Color(0xFFB3261E)
                      : const Color(0xFF27834A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: loadingStock
                ? const Center(child: CircularProgressIndicator())
                : stockError != null
                ? _buildPageError(stockError!, _loadStock)
                : stockItems.isEmpty
                ? const Center(child: Text('Belum ada data stok.'))
                : ListView.separated(
                    itemCount: stockItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = stockItems[index];
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            item.isLowStock
                                ? Icons.warning_amber_rounded
                                : Icons.inventory_outlined,
                            color: item.isLowStock
                                ? const Color(0xFFB3261E)
                                : const Color(0xFF27834A),
                          ),
                          title: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            'Minimum ${_formatQuantity(item.minStock)} ${item.unit}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${_formatQuantity(item.stock)} ${item.unit}',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: item.isLowStock
                                          ? const Color(0xFFB3261E)
                                          : const Color(0xFF172B43),
                                    ),
                                  ),
                                  Text(
                                    item.isLowStock ? 'Stok rendah' : 'Aman',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: item.isLowStock
                                          ? const Color(0xFFB3261E)
                                          : const Color(0xFF27834A),
                                    ),
                                  ),
                                ],
                              ),
                              if (widget.session.role == 'ADMIN') ...[
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Sesuaikan stok',
                                  onPressed: () =>
                                      _openStockDialog(context, item),
                                  icon: const Icon(Icons.tune),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsPage(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Padding(
      padding: EdgeInsets.fromLTRB(isWide ? 26 : 16, 20, isWide ? 26 : 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Transaksi',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loadTransactions,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cari dan tinjau riwayat penjualan.',
            style: TextStyle(color: Colors.blueGrey.shade600),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  'Penjualan hari ini',
                  formatRupiah(todaySummary.totalSales),
                  Icons.payments_outlined,
                  const Color(0xFF27834A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  'Transaksi',
                  '${todaySummary.totalTransactions}',
                  Icons.receipt_long_outlined,
                  const Color(0xFF1769AA),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: loadingTransactions
                ? const Center(child: CircularProgressIndicator())
                : transactionsError != null
                ? _buildPageError(transactionsError!, _loadTransactions)
                : transactions.isEmpty
                ? const Center(child: Text('Belum ada transaksi.'))
                : ListView.separated(
                    itemCount: transactions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final transaction = transactions[index];
                      final date = transaction.createdAt;
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFEAF3FB),
                            child: Icon(
                              Icons.receipt_long_outlined,
                              color: Color(0xFF1769AA),
                            ),
                          ),
                          title: Text(
                            transaction.number,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${_paymentLabel(transaction.paymentMethod)}'
                            '${transaction.cashierName.isEmpty ? '' : ' · ${transaction.cashierName}'}'
                            '${date == null ? '' : ' · ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}'}',
                          ),
                          trailing: Text(
                            formatRupiah(transaction.total),
                            style: const TextStyle(
                              color: Color(0xFF172B43),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.blueGrey.shade600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageError(String message, Future<void> Function() onRetry) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, color: Color(0xFFB3261E)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductDialog(
    BuildContext context, {
    PosProduct? product,
  }) async {
    final barcodeController = TextEditingController(text: product?.barcode);
    final nameController = TextEditingController(text: product?.name);
    final priceController = TextEditingController(
      text: product == null ? '' : product.price.toStringAsFixed(0),
    );
    final stockController = TextEditingController(
      text: product == null ? '0' : '',
    );
    final categoryController = TextEditingController(
      text: product?.category ?? 'Lainnya',
    );
    var isActive = true;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(product == null ? 'Tambah produk' : 'Edit produk'),
        content: SizedBox(
          width: 440,
          child: StatefulBuilder(
            builder: (context, setDialogState) => SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: barcodeController,
                    decoration: const InputDecoration(labelText: 'Barcode'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Nama produk'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga',
                      prefixText: 'Rp ',
                    ),
                  ),
                  if (product == null) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: stockController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Stok awal'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: categoryController,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                  ),
                  if (product != null) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Produk aktif'),
                      value: isActive,
                      onChanged: (value) =>
                          setDialogState(() => isActive = value),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final barcode = barcodeController.text.trim();
              final price = double.tryParse(
                    priceController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
                  ) ??
                  0;
              if (name.isEmpty ||
                  barcode.isEmpty ||
                  price <= 0 ||
                  categoryController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Lengkapi nama, barcode, kategori, dan harga.'),
                  ),
                );
                return;
              }
              try {
                if (product == null) {
                  await widget.api.createProduct(
                    barcode: barcode,
                    name: name,
                    price: price,
                    stock:
                        double.tryParse(stockController.text.trim()) ?? 0,
                    category: categoryController.text.trim(),
                  );
                } else {
                  await widget.api.updateProduct(
                    id: product.id,
                    barcode: barcode,
                    name: name,
                    price: price,
                    category: categoryController.text.trim(),
                    isActive: isActive,
                  );
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                await _loadProducts();
              } on Exception catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(error.toString())),
                  );
                }
              }
            },
            child: Text(product == null ? 'Simpan' : 'Perbarui'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteProduct(
    BuildContext context,
    PosProduct product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nonaktifkan produk?'),
        content: Text('${product.name} tidak akan tampil di kasir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB3261E),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteProduct(product.id);
      await _loadProducts();
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _openStockDialog(
    BuildContext context,
    StockItem item,
  ) async {
    var type = 'in';
    final quantityController = TextEditingController();
    final noteController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Sesuaikan stok · ${item.name}'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Jenis perubahan'),
                  items: const [
                    DropdownMenuItem(value: 'in', child: Text('Stok masuk')),
                    DropdownMenuItem(value: 'out', child: Text('Stok keluar')),
                    DropdownMenuItem(value: 'adjustment', child: Text('Set jumlah')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => type = value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: quantityController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: type == 'adjustment'
                        ? 'Jumlah stok baru'
                        : 'Jumlah',
                    suffixText: item.unit,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final quantity =
                  double.tryParse(quantityController.text.trim()) ?? 0;
              if (quantity <= 0) return;
              try {
                await widget.api.adjustStock(
                  productId: item.productId,
                  changeType: type,
                  quantity: quantity,
                  note: noteController.text,
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                await _loadStock();
              } on Exception catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(error.toString())),
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.total, required this.onPaid});

  final double total;
  final Future<void> Function(
    double paymentAmount,
    String paymentMethod,
    String clientTransactionId,
  )
  onPaid;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  String method = 'Tunai';
  final controller = TextEditingController();
  final clientTransactionId = PosApiClient.newTransactionId();
  bool submitting = false;
  String? submitError;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  double get received => method == 'Tunai'
      ? double.tryParse(controller.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0
      : widget.total;

  Future<void> _submit() async {
    setState(() {
      submitting = true;
      submitError = null;
    });
    final paymentMethod = switch (method) {
      'QRIS' => 'e_wallet',
      'Kartu' => 'card',
      _ => 'cash',
    };
    try {
      await widget.onPaid(received, paymentMethod, clientTransactionId);
    } on Exception catch (error) {
      if (mounted) setState(() => submitError = error.toString());
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final change = received >= widget.total ? received - widget.total : 0.0;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE1D7),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Pembayaran',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (final item in [
                  ('Tunai', Icons.payments_outlined),
                  ('QRIS', Icons.qr_code_2),
                  ('Kartu', Icons.credit_card_outlined),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(item.$2, size: 18),
                        label: Text(item.$1),
                        selected: method == item.$1,
                        selectedColor: const Color(0xFFF5CB46),
                        onSelected: (_) => setState(() => method = item.$1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (method == 'Tunai')
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Jumlah diterima',
                  prefixText: 'Rp ',
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('Jumlah pembayaran ${formatRupiah(widget.total)}'),
              ),
            if (submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                submitError!,
                style: const TextStyle(
                  color: Color(0xFFB3261E),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Kembalian',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    formatRupiah(change),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: received >= widget.total && !submitting
                    ? _submit
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1769AA),
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
                child: submitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Selesaikan transaksi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty);
  if (parts.isEmpty) return 'K';
  return parts.take(2).map((part) => part[0].toUpperCase()).join();
}

String _paymentLabel(String method) => switch (method) {
  'cash' => 'Tunai',
  'card' => 'Kartu',
  'e_wallet' => 'QRIS',
  'transfer' => 'Transfer',
  _ => 'Lainnya',
};

String _formatQuantity(double value) => value % 1 == 0
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

String formatRupiah(num value) {
  final amount = value % 1 == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  final parts = amount.split('.');
  final digits = parts.first;
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final position = digits.length - i;
    buffer.write(digits[i]);
    if (position > 1 && position % 3 == 1) {
      buffer.write('.');
    }
  }
  final decimals = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  return 'Rp $buffer${decimals.isEmpty ? '' : ',$decimals'}';
}
