import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const InvoiceApp());
}

class InvoiceApp extends StatelessWidget {
  const InvoiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InvoiceGen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      home: const InvoiceHome(),
    );
  }
}

class LineItem {
  String name;
  int qty;
  double price;
  double discount; // percentage discount 0 - 100

  LineItem({
    required this.name,
    required this.qty,
    required this.price,
    this.discount = 0,
  });

  double lineTotal() {
    final raw = qty * price;
    final afterDiscount = raw * (1 - discount / 100);
    return afterDiscount;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'qty': qty,
        'price': price,
        'discount': discount,
      };

  factory LineItem.fromJson(Map<String, dynamic> json) => LineItem(
        name: json['name'],
        qty: json['qty'],
        price: (json['price'] as num).toDouble(),
        discount: (json['discount'] as num).toDouble(),
      );
}

class Invoice {
  final String id;
  final DateTime date;
  final List<LineItem> items;
  final double taxPercent;

  Invoice({
    required this.id,
    required this.date,
    required this.items,
    required this.taxPercent,
  });

  double get subtotal => items.fold(0.0, (s, it) => s + it.lineTotal());
  double get tax => subtotal * (taxPercent / 100);
  double get total => subtotal + tax;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'taxPercent': taxPercent,
      };

  factory Invoice.fromJson(Map<String, dynamic> json) => Invoice(
        id: json['id'],
        date: DateTime.parse(json['date']),
        items: (json['items'] as List).map((e) => LineItem.fromJson(e)).toList(),
        taxPercent: (json['taxPercent'] as num).toDouble(),
      );
}

class HistoryService {
  static const String _key = 'invoice_history';

  static Future<void> saveInvoice(Invoice invoice) async {
    final prefs = await SharedPreferences.getInstance();
    final List<Invoice> history = await getHistory();
    history.insert(0, invoice);
    await prefs.setString(_key, jsonEncode(history.map((e) => e.toJson()).toList()));
  }

  static Future<List<Invoice>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_key);
    if (data == null) return [];
    try {
      final List<dynamic> decoded = jsonDecode(data);
      return decoded.map((e) => Invoice.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }
}

class PdfService {
  static Future<void> generatePdf(Invoice invoice) async {
    final pdf = pw.Document();
    final dateStr = DateFormat.yMMMMd().format(invoice.date);
    final qrData = 'INV:${invoice.id};DATE:$dateStr;TOTAL:\$${invoice.total.toStringAsFixed(2)}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Dev Company', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                  pw.Text('123 Example Road'),
                  pw.Text('PHX, AZ 00000'),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('INVOICE', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Invoice #: ${invoice.id}'),
                  pw.Text('Date: $dateStr'),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Table.fromTextArray(
            headers: ['Item', 'Qty', 'Price', 'Discount', 'Line Total'],
            data: invoice.items.map((it) => [
                  it.name,
                  it.qty.toString(),
                  '\$${it.price.toStringAsFixed(2)}',
                  '${it.discount.toStringAsFixed(1)}%',
                  '\$${it.lineTotal().toStringAsFixed(2)}',
                ]).toList(),
            cellAlignment: pw.Alignment.centerLeft,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: pw.BoxDecoration(color: PdfColors.grey300),
            cellHeight: 24,
          ),
          pw.Divider(),
          pw.Container(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Expanded(child: pw.Container()),
                    pw.Text('Subtotal: ', style: pw.TextStyle(fontSize: 12)),
                    pw.SizedBox(width: 8),
                    pw.Text('\$${invoice.subtotal.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12)),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Expanded(child: pw.Container()),
                    pw.Text('Tax (${invoice.taxPercent.toStringAsFixed(1)}%): ', style: pw.TextStyle(fontSize: 12)),
                    pw.SizedBox(width: 8),
                    pw.Text('\$${invoice.tax.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12)),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Expanded(child: pw.Container()),
                    pw.Text('Total: ', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(width: 8),
                    pw.Text('\$${invoice.total.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Notes:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                  pw.Text('Thank you for your business!'),
                ],
              ),
              pw.Container(
                width: 80,
                height: 80,
                child: pw.BarcodeWidget(
                  data: qrData,
                  barcode: pw.Barcode.qrCode(),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }
}

class InvoiceHome extends StatefulWidget {
  const InvoiceHome({super.key});

  @override
  State<InvoiceHome> createState() => _InvoiceHomeState();
}

class _InvoiceHomeState extends State<InvoiceHome> {
  final _items = <LineItem>[];
  final _nameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _priceCtrl = TextEditingController(text: '0.00');
  final _discountCtrl = TextEditingController(text: '0');
  double taxPercent = 0.0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  void _addItem() {
    final name = _nameCtrl.text.trim();
    final qty = int.tryParse(_qtyCtrl.text) ?? 1;
    final price = double.tryParse(_priceCtrl.text) ?? 0.0;
    final discount = double.tryParse(_discountCtrl.text) ?? 0.0;
    if (name.isEmpty) return;
    setState(() {
      _items.add(LineItem(name: name, qty: qty, price: price, discount: discount));
      _nameCtrl.clear();
      _qtyCtrl.text = '1';
      _priceCtrl.text = '0.00';
      _discountCtrl.text = '0';
    });
  }

  double get subtotal => _items.fold(0.0, (s, it) => s + it.lineTotal());
  double get tax => subtotal * (taxPercent / 100);
  double get total => subtotal + tax;

  Future<void> _saveAndGenerate() async {
    final invoiceNumber = DateFormat('yyyyMMddHHmmss').format(DateTime.now());
    final invoice = Invoice(
      id: invoiceNumber,
      date: DateTime.now(),
      items: List.from(_items),
      taxPercent: taxPercent,
    );

    await HistoryService.saveInvoice(invoice);
    await PdfService.generatePdf(invoice);
    
    setState(() {
      _items.clear();
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invoice saved and generated')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Simple Invoice'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Invoice History',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Item name'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    decoration: const InputDecoration(labelText: 'Qty'),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    decoration: const InputDecoration(labelText: 'Price'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _discountCtrl,
                    decoration: const InputDecoration(labelText: 'Discount %'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _addItem, child: const Text('Add')),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: [
                      Expanded(
                        child: _items.isEmpty
                            ? const Center(child: Text('No items yet'))
                            : ListView.separated(
                                itemCount: _items.length,
                                separatorBuilder: (_, __) => const Divider(),
                                itemBuilder: (context, i) {
                                  final it = _items[i];
                                  return ListTile(
                                    title: Text(it.name),
                                    subtitle: Text('${it.qty} × \$${it.price.toStringAsFixed(2)} • ${it.discount.toStringAsFixed(1)}% off'),
                                    trailing: Text('\$${it.lineTotal().toStringAsFixed(2)}'),
                                    onLongPress: () {
                                      setState(() => _items.removeAt(i));
                                    },
                                  );
                                },
                              ),
                      ),
                      const Divider(),
                      Row(
                        children: [
                          const Text('Tax %:'),
                          Expanded(
                            child: Slider(
                              value: taxPercent,
                              onChanged: (v) => setState(() => taxPercent = v),
                              min: 0,
                              max: 25,
                              divisions: 25,
                              label: '${taxPercent.toStringAsFixed(1)}%',
                            ),
                          ),
                          SizedBox(width: 74, child: Text('\$${tax.toStringAsFixed(2)}')),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Subtotal: \$${subtotal.toStringAsFixed(2)}'),
                          Text('Total: \$${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _items.isEmpty ? null : _saveAndGenerate,
                              icon: const Icon(Icons.picture_as_pdf),
                              label: const Text('Generate & Save to History'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Invoice> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await HistoryService.getHistory();
    setState(() {
      _history = history;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice History'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _history.isEmpty
              ? const Center(child: Text('No history found'))
              : ListView.builder(
                  itemCount: _history.length,
                  itemBuilder: (context, index) {
                    final invoice = _history[index];
                    return ListTile(
                      title: Text('Invoice #${invoice.id}'),
                      subtitle: Text(DateFormat.yMMMd().add_jm().format(invoice.date)),
                      trailing: Text(
                        '\$${invoice.total.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => InvoiceDetailScreen(invoice: invoice),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}

class InvoiceDetailScreen extends StatelessWidget {
  final Invoice invoice;
  const InvoiceDetailScreen({super.key, required this.invoice});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Invoice #${invoice.id}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: () => PdfService.generatePdf(invoice),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Date: ${DateFormat.yMMMMd().add_jm().format(invoice.date)}', style: const TextStyle(fontSize: 16)),
            const Divider(height: 32),
            Expanded(
              child: ListView.builder(
                itemCount: invoice.items.length,
                itemBuilder: (context, index) {
                  final it = invoice.items[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(it.name),
                    subtitle: Text('${it.qty} × \$${it.price.toStringAsFixed(2)} • ${it.discount.toStringAsFixed(1)}% off'),
                    trailing: Text('\$${it.lineTotal().toStringAsFixed(2)}'),
                  );
                },
              ),
            ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal:'),
                Text('\$${invoice.subtotal.toStringAsFixed(2)}'),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Tax (${invoice.taxPercent.toStringAsFixed(1)}%):'),
                Text('\$${invoice.tax.toStringAsFixed(2)}'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                Text('\$${invoice.total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
