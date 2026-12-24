import 'screens/login_screen.dart';
import 'screens/products_screen.dart';
import 'screens/orders_screen.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://zatepa.onrender.com');
const green = Color(0xFF1E8E3E), yellow = Color(0xFFF9B800);

class Api {
  static String? token; static String? role; static bool isMain = false;
  static Future<dynamic> call(String m, String path, [Map? body]) async {
    final r = await http.Request(m, Uri.parse('$apiUrl$path'))
      ..headers.addAll({'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'})
      ..body = body == null ? '' : jsonEncode(body);
    final res = await http.Response.fromStream(await r.send());
    final data = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 400) throw (data is Map && data['error'] != null) ? data['error'] : 'Kuna tatizo, jaribu tena';
    return data;
  }
}

void main() => runApp(const ZatepaAdmin());

class ZatepaAdmin extends StatelessWidget {
  const ZatepaAdmin({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
  title: 'ZATEPA',
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(
      seedColor: green,
      primary: green,
      secondary: yellow,
      surface: Colors.white,
    ),
    // fontFamily: 'GoogleSansFlex', // enable after adding font files
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
      ),
    ),
  ),
  home: const Splash(),
);
}

class Splash extends StatefulWidget { const Splash({super.key}); @override State<Splash> createState() => _S(); }
class _S extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();
  @override void initState() { super.initState(); _go(); }
  Future<void> _go() async {
    final p = await SharedPreferences.getInstance();
    await Future.delayed(const Duration(milliseconds: 1800));
    Api.token = p.getString('token'); Api.role = p.getString('role'); Api.isMain = p.getBool('main') ?? false;
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Api.token == null ? const Login()
      : Api.role == 'delivery' ? const DeliveryHome() : const AdminHome()));
  }
  @override Widget build(BuildContext c) => Scaffold(body: Center(child: FadeTransition(opacity: a,
    child: ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/logo.png', width: 110, errorBuilder: (_, __, ___) => const Icon(Icons.local_shipping, size: 90, color: green)),
        const SizedBox(height: 12),
        Text('ZATEPA', style: GoogleFonts.leckerliOne(fontSize: 40, color: green)),
      ])))));
}

// Single login: backend detects admin vs delivery person
class Login extends StatefulWidget { const Login({super.key}); @override State<Login> createState() => _L(); }
class _L extends State<Login> {
  final id = TextEditingController(), pw = TextEditingController(); bool busy = false;
  Future<void> go() async {
    setState(() => busy = true);
    try {
      final r = await Api.call('POST', '/auth/login', {'identifier': id.text.trim(), 'password': pw.text});
      final p = await SharedPreferences.getInstance();
      await p.setString('token', r['token']); await p.setString('role', r['role']); await p.setBool('main', r['is_main']);
      Api.token = r['token']; Api.role = r['role']; Api.isMain = r['is_main'];
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => r['role'] == 'delivery' ? const DeliveryHome() : const AdminHome()));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
    if (mounted) setState(() => busy = false);
  }
  @override Widget build(BuildContext c) => Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(28),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('ZATEPA', style: GoogleFonts.leckerliOne(fontSize: 44, color: green)),
      const SizedBox(height: 32),
      TextField(controller: id, decoration: const InputDecoration(labelText: 'Barua pepe au namba ya simu')),
      const SizedBox(height: 14),
      TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'Nenosiri')),
      const SizedBox(height: 22),
      ElevatedButton(onPressed: busy ? null : go,
        child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Ingia')),
    ]))));
}

Future<void> logout(BuildContext c) async {
  (await SharedPreferences.getInstance()).clear(); Api.token = null;
  if (c.mounted) Navigator.pushAndRemoveUntil(c, MaterialPageRoute(builder: (_) => const Login()), (_) => false);
}

class Loader extends StatelessWidget { const Loader({super.key}); @override Widget build(BuildContext c) => const Center(child: CircularProgressIndicator(color: green)); }

// ---------- Delivery ----------
class DeliveryHome extends StatefulWidget { const DeliveryHome({super.key}); @override State<DeliveryHome> createState() => _D(); }
class _D extends State<DeliveryHome> {
  List? orders; String? busyId;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { try { final r = await Api.call('GET', '/orders'); if (mounted) setState(() => orders = r); } catch (_) { if (mounted) setState(() => orders = []); } }
  Future<void> done(String id) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Thibitisha uwasilishaji'),
      content: const Text('Je, umefikisha order hii kwa mteja?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ndiyo, imefikishwa')),
      ],
    ));
    if (confirmed != true) return;
    setState(() => busyId = id);
    try { await Api.call('POST', '/orders/$id/delivered'); await load(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
    if (mounted) setState(() => busyId = null);
  }
  @override Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text('Order zangu', style: GoogleFonts.leckerliOne(color: green)), actions: [IconButton(onPressed: () => logout(c), icon: const Icon(Icons.logout))]),
    body: orders == null ? const Loader() : RefreshIndicator(onRefresh: load, child: orders!.isEmpty
      ? ListView(children: const [SizedBox(height: 200), Center(child: Text('Hakuna order kwa sasa'))])
      : ListView(padding: const EdgeInsets.all(16), children: [for (final o in orders!) Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${o['customer_name'] ?? 'Mteja'}  ${o['customer_phone'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${o['ward']}, ${o['district']}'), if ((o['address_note'] ?? '') != '') Text(o['address_note']),
            const SizedBox(height: 6), for (final i in (o['items'] ?? [])) Text('${i['qty']} x ${i['name']}'),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: busyId == o['id'] ? null : () => done(o['id']),
              child: busyId == o['id'] ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Thibitisha imefikishwa')),
          ])))])));
}

// ---------- Admin ----------
class AdminHome extends StatefulWidget { const AdminHome({super.key}); @override State<AdminHome> createState() => _A(); }
class _A extends State<AdminHome> {
  int tab = 0;
  @override Widget build(BuildContext c) {
    final role = Api.role;
    late final List<Widget> pages;
    late final List<NavigationDestination> destinations;
    if (role == 'sales') {
      pages = [const OrdersTab()];
      destinations = [const NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Oda')];
    } else if (role == 'production') {
      pages = [const ProductionTab()];
      destinations = [const NavigationDestination(icon: Icon(Icons.precision_manufacturing), label: 'Production')];
    } else if (role == 'store') {
      pages = [const StockTab()];
      destinations = [const NavigationDestination(icon: Icon(Icons.inventory), label: 'Akiba')];
    } else {
      pages = [const OrdersTab(), const ProductsTab(), const DeliveryTab(), if (Api.isMain) const AdminsTab(), const AuditTab()];
      destinations = [
        const NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Oda'),
        const NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Bidhaa'),
        const NavigationDestination(icon: Icon(Icons.two_wheeler), label: 'Wasambazaji'),
        if (Api.isMain) const NavigationDestination(icon: Icon(Icons.admin_panel_settings), label: 'Wafanyakazi'),
        const NavigationDestination(icon: Icon(Icons.history), label: 'Audit'),
      ];
    }
    if (tab >= pages.length) tab = 0;
    return Scaffold(
      appBar: AppBar(title: Text('ZATEPA', style: GoogleFonts.leckerliOne(color: green)), actions: [IconButton(onPressed: () => logout(c), icon: const Icon(Icons.logout))]),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: destinations,
      ));
  }
}

Future<Map<String, String>?> formDialog(
  BuildContext c,
  String title,
  List<String> fields, {
  Map<String, String> initialValues = const {},
}) {
  final ctrls = {
    for (final f in fields) f: TextEditingController(text: initialValues[f] ?? ''),
  };
  return showDialog<Map<String, String>>(context: c, builder: (_) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)), title: Text(title),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (final f in fields) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: ctrls[f], decoration: InputDecoration(labelText: f)))])),
    actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Ghairi')),
      FilledButton(onPressed: () => Navigator.pop(c, {for (final e in ctrls.entries) e.key: e.value.text.trim()}), child: const Text('Hifadhi'))]));
}

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class OrdersTab extends StatefulWidget { const OrdersTab({super.key}); @override State<OrdersTab> createState() => _O(); }
class _O extends State<OrdersTab> {
  List? orders; final selected = <String>{};
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { try { final r = await Api.call('GET', '/orders'); if (mounted) setState(() => orders = r); } catch (_) { if (mounted) setState(() => orders = []); } }
  Future<void> createOrder() async {
    try {
      final products = await Api.call('GET', '/products') as List;
      if (!mounted) return;
      final order = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _NewOrderDialog(products: products),
      );
      if (order == null) return;
      await Api.call('POST', '/orders/admin', order);
      await load();
      if (mounted) toast(context, 'Order mpya imehifadhiwa');
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> shareOrder(Map order) async {
    try {
      final items = (order['items'] as List? ?? []).cast<Map>();
      final document = pw.Document();
      document.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text('ZATEPA ORDER', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 16),
          pw.Text('Order: ${order['id']}'),
          pw.Text('Customer: ${order['customer_name'] ?? 'Customer'}'),
          pw.Text('Phone: ${order['customer_phone'] ?? '-'}'),
          pw.Text('Delivery: ${order['ward']}, ${order['district']}, ${order['region']}'),
          if ((order['address_note'] ?? '').toString().isNotEmpty) pw.Text('Address note: ${order['address_note']}'),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headers: const ['Qty', 'Item', 'Unit price (TZS)', 'Amount (TZS)'],
            data: [for (final item in items) [
              '${item['qty']}', '${item['name']}', '${item['unit_price']}', '${(num.parse('${item['unit_price']}') * num.parse('${item['qty']}')).toStringAsFixed(0)}',
            ]],
          ),
          pw.SizedBox(height: 18),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('TOTAL: TZS ${order['total']}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ));
      await Share.shareXFiles(
        [XFile.fromData(await document.save(), name: 'zatepa-${order['id']}.pdf', mimeType: 'application/pdf')],
        subject: 'ZATEPA order ${order['id']}',
        text: 'Order details attached as a PDF.',
      );
    } catch (e) { if (mounted) toast(context, 'PDF haikuweza kushirikiwa: $e'); }
  }
  Future<void> assign() async {
    final people = (await Api.call('GET', '/delivery-people') as List).where((p) => p['is_free'] == true).toList();
    if (!mounted) return;
    if (people.isEmpty) return toast(context, 'Hakuna mtumaji aliye huru kwa sasa');
    final pick = await showModalBottomSheet<String>(context: context, builder: (_) => ListView(children: [
      const ListTile(title: Text('Chagua mtumaji aliye huru', style: TextStyle(fontWeight: FontWeight.bold))),
      for (final p in people) ListTile(title: Text(p['name']), subtitle: Text(p['phone']), onTap: () => Navigator.pop(context, p['id']))]));
    if (pick == null) return;
    try { await Api.call('POST', '/orders/assign', {'order_ids': selected.toList(), 'delivery_person_id': pick}); selected.clear(); await load(); }
    catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> sendToProduction(Map order) async {
    try {
      await Api.call('POST', '/orders/${order['id']}/send-to-production');
      await load();
      if (mounted) toast(context, 'Order imetumwa Production');
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> editOrder(Map order) async {
    final orderItems = (order['items'] as List? ?? []).cast<Map>();
    final f = await formDialog(context, 'Hariri oda', [
      'Jina la mteja',
      'Namba ya simu',
      'Mkoa',
      'Wilaya',
      'Kata',
      'Maelezo ya anwani',
      'Bidhaa (product_id:qty, product_id:qty)',
    ], initialValues: {
      'Jina la mteja': '${order['customer_name'] ?? ''}',
      'Namba ya simu': '${order['customer_phone'] ?? ''}',
      'Mkoa': '${order['region'] ?? ''}',
      'Wilaya': '${order['district'] ?? ''}',
      'Kata': '${order['ward'] ?? ''}',
      'Maelezo ya anwani': '${order['address_note'] ?? ''}',
      'Bidhaa (product_id:qty, product_id:qty)': orderItems
          .map((item) => '${item['product_id']}:${item['qty']}')
          .join(', '),
    });
    if (f == null) return;
    final items = <Map<String, dynamic>>[];
    try {
      for (final entry in (f['Bidhaa (product_id:qty, product_id:qty)'] ?? '').split(',')) {
        final parts = entry.trim().split(':');
        if (parts.length != 2) throw Exception();
        final qty = int.tryParse(parts[1].trim());
        if (qty == null || qty < 1) throw Exception();
        items.add({'product_id': parts[0].trim(), 'qty': qty});
      }
    } catch (_) {
      if (mounted) toast(context, 'Mfano sahihi: product-id:2, product-id:1');
      return;
    }
    if (items.isEmpty) return;
    try {
      await Api.call('PUT', '/orders/${order['id']}/admin', {
        'customer_name': f['Jina la mteja'],
        'customer_phone': f['Namba ya simu'],
        'region': f['Mkoa'],
        'district': f['Wilaya'],
        'ward': f['Kata'],
        'address_note': f['Maelezo ya anwani'],
        'price_mode': order['price_mode'] ?? 'retail',
        'items': items,
      });
      await load();
      if (mounted) toast(context, 'Oda imehaririwa');
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  @override Widget build(BuildContext c) => orders == null ? const Loader() : Scaffold(
    floatingActionButton: selected.isEmpty
      ? FloatingActionButton.extended(onPressed: createOrder, backgroundColor: green, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Order mpya'))
      : (Api.role == 'admin' || Api.role == 'super_admin')
        ? FloatingActionButton.extended(onPressed: assign, backgroundColor: yellow, label: Text('Pangia mtumaji (${selected.length})'))
        : null,
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(12), children: [for (final o in orders!) Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        leading: (Api.role == 'admin' || Api.role == 'super_admin') &&
                ['placed','pending'].contains(o['status']) &&
                o['production_status'] == null
            ? Checkbox(value: selected.contains(o['id']), onChanged: (v) => setState(() => v! ? selected.add(o['id']) : selected.remove(o['id'])))
            : const Icon(Icons.check_circle_outline, color: green),
        title: Text('${o['customer_name'] ?? 'Mteja'} - TSh ${o['total']}'),
        subtitle: Text('${o['ward']}, ${o['district']}\n${(o['items'] ?? []).map((i) => '${i['qty']} x ${i['name']}').join(', ')}\nHali: ${o['status']}${o['delivery_name'] != null ? ' (${o['delivery_name']})' : ''}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if ((Api.role == 'sales' || Api.role == 'admin' || Api.role == 'super_admin') &&
              ['placed','pending'].contains(o['status']) && o['production_status'] == null)
            IconButton(tooltip: 'Hariri oda', icon: const Icon(Icons.edit_outlined), onPressed: () => editOrder(o)),
          if ((Api.role == 'sales' || Api.role == 'admin' || Api.role == 'super_admin') &&
              ['placed','pending'].contains(o['status']) && o['production_status'] == null)
            IconButton(tooltip: 'Tuma Production', icon: const Icon(Icons.factory_outlined), onPressed: () => sendToProduction(o)),
          IconButton(tooltip: 'Shiriki PDF kupitia WhatsApp', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: () => shareOrder(o)),
        ]),
        isThreeLine: true))])));
}

class _NewOrderDialog extends StatefulWidget {
  final List products;
  const _NewOrderDialog({required this.products});
  @override State<_NewOrderDialog> createState() => _NewOrderDialogState();
}

class _NewOrderDialogState extends State<_NewOrderDialog> {
  final formKey = GlobalKey<FormState>();
  final controllers = {
    for (final field in ['Jina la mteja', 'Namba ya simu', 'Mkoa', 'Wilaya', 'Kata', 'Maelezo ya anwani (si lazima)'])
      field: TextEditingController(),
  };
  final quantities = <String, int>{};
  String priceMode = 'retail';
  bool itemsError = false;

  @override void dispose() {
    for (final controller in controllers.values) { controller.dispose(); }
    super.dispose();
  }

  @override Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tengeneza order mpya'),
    content: SizedBox(width: 520, child: SingleChildScrollView(child: Form(
      key: formKey,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final field in controllers.keys) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            controller: controllers[field],
            decoration: InputDecoration(labelText: field),
            validator: field.contains('si lazima') ? null : (value) => value == null || value.trim().isEmpty ? 'Jaza taarifa hii' : null,
          ),
        ),
        DropdownButtonFormField<String>(
          value: priceMode,
          decoration: const InputDecoration(labelText: 'Aina ya bei'),
          items: const [
            DropdownMenuItem(value: 'retail', child: Text('Rejareja')),
            DropdownMenuItem(value: 'wholesale', child: Text('Jumla')),
          ],
          onChanged: (value) => setState(() => priceMode = value ?? 'retail'),
        ),
        const SizedBox(height: 14),
        const Align(alignment: Alignment.centerLeft, child: Text('Bidhaa', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final product in widget.products) ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(product['name']),
          subtitle: Text('TZS ${priceMode == 'wholesale' ? product['wholesale_price'] ?? product['retail_price'] : product['retail_price']}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(onPressed: () => setState(() {
              final quantity = (quantities[product['id']] ?? 0) - 1;
              if (quantity <= 0) { quantities.remove(product['id']); } else { quantities[product['id']] = quantity; }
              itemsError = false;
            }), icon: const Icon(Icons.remove_circle_outline)),
            Text('${quantities[product['id']] ?? 0}'),
            IconButton(onPressed: () => setState(() {
              quantities[product['id']] = (quantities[product['id']] ?? 0) + 1;
              itemsError = false;
            }), icon: const Icon(Icons.add_circle_outline)),
          ]),
        ),
        if (itemsError) const Align(alignment: Alignment.centerLeft, child: Text('Chagua angalau bidhaa moja', style: TextStyle(color: Colors.red))),
      ]),
    ))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ghairi')),
      FilledButton(onPressed: () {
        if (!formKey.currentState!.validate()) return;
        if (quantities.isEmpty) { setState(() => itemsError = true); return; }
        Navigator.pop(context, <String, dynamic>{
          'customer_name': controllers['Jina la mteja']!.text.trim(),
          'customer_phone': controllers['Namba ya simu']!.text.trim(),
          'region': controllers['Mkoa']!.text.trim(),
          'district': controllers['Wilaya']!.text.trim(),
          'ward': controllers['Kata']!.text.trim(),
          'address_note': controllers['Maelezo ya anwani (si lazima)']!.text.trim(),
          'price_mode': priceMode,
          'items': [for (final entry in quantities.entries) {'product_id': entry.key, 'qty': entry.value}],
        });
      }, child: const Text('Hifadhi order')),
    ],
  );
}

class ProductsTab extends StatefulWidget { const ProductsTab({super.key}); @override State<ProductsTab> createState() => _P(); }
class _P extends State<ProductsTab> {
  List? items;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { final r = await Api.call('GET', '/products'); if (mounted) setState(() => items = r); }
  Future<void> add() async {
    final f = await formDialog(context, 'Bidhaa mpya', ['Jina', 'Maelezo', 'Kinachojumuishwa', 'Bei ya rejareja', 'Bei ya jumla', 'Link ya picha']);
    if (f == null) return;
    try {
      await Api.call('POST', '/products', {'name': f['Jina'], 'description': f['Maelezo'], 'includes': f['Kinachojumuishwa'],
        'retail_price': num.parse(f['Bei ya rejareja']!), 'wholesale_price': num.tryParse(f['Bei ya jumla'] ?? ''), 'image_url': f['Link ya picha']});
      await load();
    } catch (e) { if (mounted) toast(context, 'Hakikisha umejaza jina na bei'); }
  }
  @override Widget build(BuildContext c) => items == null ? const Loader() : Scaffold(
    floatingActionButton: FloatingActionButton(onPressed: add, backgroundColor: green, foregroundColor: Colors.white, child: const Icon(Icons.add)),
    body: ListView(padding: const EdgeInsets.all(12), children: [for (final p in items!) Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(title: Text(p['name']), subtitle: Text('Rejareja ${p['retail_price']}  Jumla ${p['wholesale_price'] ?? '-'}'),
        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async { await Api.call('DELETE', '/products/${p['id']}'); load(); })))]));
}

class DeliveryTab extends StatefulWidget { const DeliveryTab({super.key}); @override State<DeliveryTab> createState() => _DT(); }
class _DT extends State<DeliveryTab> {
  List? people;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { final r = await Api.call('GET', '/delivery-people'); if (mounted) setState(() => people = r); }
  Future<void> add() async {
    final f = await formDialog(context, 'Msambazaji mpya', ['Jina', 'Namba ya simu', 'Nenosiri', 'Mkoa', 'Wilaya']);
    if (f == null) return;
    try { await Api.call('POST', '/delivery-people', {'name': f['Jina'], 'phone': f['Namba ya simu'], 'password': f['Nenosiri'], 'region': f['Mkoa'], 'district': f['Wilaya']}); await load(); }
    catch (e) { if (mounted) toast(context, 'Namba hii imeshasajiliwa au taarifa hazijakamilika'); }
  }
  @override Widget build(BuildContext c) => people == null ? const Loader() : Scaffold(
    floatingActionButton: FloatingActionButton(onPressed: add, backgroundColor: green, foregroundColor: Colors.white, child: const Icon(Icons.person_add)),
    body: ListView(padding: const EdgeInsets.all(12), children: [for (final p in people!) Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(title: Text(p['name']), subtitle: Text(p['phone']),
        trailing: Chip(label: Text(p['is_free'] ? 'Yuko huru' : 'Yuko kazini'), backgroundColor: p['is_free'] ? green.withOpacity(.15) : yellow.withOpacity(.3), shape: const StadiumBorder())))]));
}

class ProductionTab extends StatefulWidget { const ProductionTab({super.key}); @override State<ProductionTab> createState() => _ProductionTab(); }
class _ProductionTab extends State<ProductionTab> {
  List? orders;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final r = await Api.call('GET', '/orders'); if (mounted) setState(() => orders = r); }
    catch (_) { if (mounted) setState(() => orders = []); }
  }
  Future<void> setStatus(Map order, String status) async {
    try {
      await Api.call('POST', '/orders/${order['id']}/production-status', {'status': status});
      await load();
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> batchReport(Map order) async {
    final f = await formDialog(context, 'Ripoti ya batch', ['Idadi iliyozalishwa', 'Maelezo ya batch']);
    if (f == null) return;
    final quantity = num.tryParse(f['Idadi iliyozalishwa'] ?? '');
    if (quantity == null || quantity < 0) return toast(context, 'Idadi si sahihi');
    try {
      await Api.call('POST', '/orders/${order['id']}/batch-report', {'quantity': quantity, 'report': f['Maelezo ya batch']});
      await load();
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  @override Widget build(BuildContext c) => orders == null ? const Loader() : RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(12), children: [
      for (final o in orders!) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${o['customer_name'] ?? 'Mteja'} - ${o['total']}', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('Hali: ${o['production_status'] ?? 'pending'}'),
          const SizedBox(height: 10),
          Row(children: [
            DropdownButton<String>(
              value: ['pending','in_production','ready'].contains(o['production_status']) ? o['production_status'] : 'pending',
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(value: 'in_production', child: Text('In Production')),
                DropdownMenuItem(value: 'ready', child: Text('Ready')),
              ],
              onChanged: (v) { if (v != null) setStatus(o, v); },
            ),
            const Spacer(),
            FilledButton.tonal(onPressed: () => batchReport(o), child: const Text('Batch report')),
          ]),
        ],
      ))),
    ]),
  );
}

class StockTab extends StatefulWidget { const StockTab({super.key}); @override State<StockTab> createState() => _StockTab(); }
class _StockTab extends State<StockTab> {
  List? stock;
  List? orders;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final s = await Api.call('GET', '/stock') as List;
      final o = await Api.call('GET', '/orders') as List;
      if (mounted) setState(() { stock = s; orders = o; });
    } catch (_) { if (mounted) setState(() { stock = []; orders = []; }); }
  }
  Future<void> movement(Map product) async {
    final f = await formDialog(context, 'Badilisha akiba', ['Aina (in/out/adjustment)', 'Kiasi', 'Sababu']);
    if (f == null) return;
    final quantity = num.tryParse(f['Kiasi'] ?? '');
    final type = f['Aina (in/out/adjustment)'];
    if (quantity == null || !['in','out','adjustment'].contains(type)) return toast(context, 'Taarifa za stock si sahihi');
    try {
      await Api.call('POST', '/stock/${product['id']}/movement', {'quantity': quantity, 'movement_type': type, 'reason': f['Sababu']});
      await load();
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> dispatch(Map order) async {
    try { await Api.call('POST', '/orders/${order['id']}/dispatched'); await load(); }
    catch (e) { if (mounted) toast(context, '$e'); }
  }
  @override Widget build(BuildContext c) => stock == null ? const Loader() : RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(12), children: [
      const Text('Akiba', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      for (final p in stock!) Card(child: ListTile(
        title: Text(p['name']), subtitle: Text('Stock: ${p['quantity']}'),
        trailing: FilledButton.tonal(onPressed: () => movement(p), child: const Text('Hariri')),
      )),
      const SizedBox(height: 18),
      const Text('Oda ready', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      for (final o in (orders ?? []).where((o) => o['production_status'] == 'ready' && o['status'] != 'dispatched'))
        Card(child: ListTile(
          title: Text('${o['customer_name']} - ${o['total']}'),
          trailing: FilledButton(onPressed: () => dispatch(o), child: const Text('Dispatched')),
        )),
    ]),
  );
}

class AuditTab extends StatefulWidget { const AuditTab({super.key}); @override State<AuditTab> createState() => _AuditTab(); }
class _AuditTab extends State<AuditTab> {
  List? logs;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final r = await Api.call('GET', '/audit-log') as List; if (mounted) setState(() => logs = r); }
    catch (_) { if (mounted) setState(() => logs = []); }
  }
  @override Widget build(BuildContext c) => logs == null ? const Loader() : RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(12), children: [
      for (final l in logs!) Card(child: ListTile(
        title: Text('${l['action']} - ${l['entity_type']}'),
        subtitle: Text('${l['actor_name'] ?? l['actor_id'] ?? '-'} (${l['actor_role'] ?? '-'}) | ${l['created_at'] ?? ''}\n${l['details'] ?? ''}'),
      )),
    ]),
  );
}

class AdminsTab extends StatefulWidget {
  const AdminsTab({super.key});
  @override State<AdminsTab> createState() => _AdminsTab();
}
class _AdminsTab extends State<AdminsTab> {
  List? admins;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final r = await Api.call('GET', '/admins') as List; if (mounted) setState(() => admins = r); }
    catch (_) { if (mounted) setState(() => admins = []); }
  }
  Future<void> register() async {
    final f = await formDialog(context, 'Mfanyakazi mpya', ['Jina', 'Barua pepe', 'Nenosiri', 'Mkoa', 'Wilaya (tenganisha kwa koma)', 'Role (sales/production/store/admin/super_admin)']);
    if (f == null) return;
    try {
      await Api.call('POST', '/admins', {'name': f['Jina'], 'email': f['Barua pepe'], 'password': f['Nenosiri'], 'region': f['Mkoa'],
        'districts': f['Wilaya (tenganisha kwa koma)']!.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        'role': f['Role (sales/production/store/admin/super_admin)']});
      await load();
      if (mounted) toast(context, 'Mfanyakazi amesajiliwa');
    } catch (e) { if (mounted) toast(context, '$e'); }
  }
  Future<void> changeRole(Map user, String role) async {
    try { await Api.call('PUT', '/admins/${user['id']}/role', {'role': role}); await load(); }
    catch (e) { if (mounted) toast(context, '$e'); }
  }
  @override Widget build(BuildContext c) => admins == null ? const Loader() : Scaffold(
    floatingActionButton: FloatingActionButton.extended(onPressed: register, icon: const Icon(Icons.person_add), label: const Text('Sajili mfanyakazi')),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(12), children: [
      for (final u in admins!) Card(child: ListTile(
        title: Text(u['name']),
        subtitle: Text(u['email']),
        trailing: DropdownButton<String>(
          value: ['sales','production','store','admin','super_admin'].contains(u['role']) ? u['role'] : 'admin',
          items: const [
            DropdownMenuItem(value: 'sales', child: Text('Sales')),
            DropdownMenuItem(value: 'production', child: Text('Production')),
            DropdownMenuItem(value: 'store', child: Text('Store')),
            DropdownMenuItem(value: 'admin', child: Text('Admin')),
            DropdownMenuItem(value: 'super_admin', child: Text('Super Admin')),
          ],
          onChanged: (role) { if (role != null) changeRole(u, role); },
        ),
      )),
    ])),
  );
}
