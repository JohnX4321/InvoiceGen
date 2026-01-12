import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

void main() {
runApp(const InvoiceApp());
}

class InvoiceApp extends StatelessWidget {
const InvoiceApp({super.key});

@override
Widget build(BuildContext context) {
return MaterialApp(
title: 'InvoiceGen',
theme: ThemeData(
primarySwatch: Colors.teal,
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
double taxPercent = 0.0; // custom feature: tax control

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

Future<void> _generatePdf() async {
final pdf = pw.Document();
final date = DateFormat.yMMMMd().format(DateTime.now());
final invoiceNumber = DateFormat('yyyyMMddHHmmss').format(DateTime.now());

// Custom
final qrData = 'INV:$invoiceNumber;DATE:$date;TOTAL:\$${total.toStringAsFixed(2)}';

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
pw.Text('Invoice #: $invoiceNumber'),
pw.Text('Date: $date'),
],
),
],
),
pw.SizedBox(height: 20),

pw.Table.fromTextArray(
headers: ['Item', 'Qty', 'Price', 'Discount', 'Line Total'],
data: _items.map((it) => [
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
pw.Text('\$${subtotal.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12)),
],
),
pw.Row(
mainAxisAlignment: pw.MainAxisAlignment.end,
children: [
pw.Expanded(child: pw.Container()),
pw.Text('Tax (${taxPercent.toStringAsFixed(1)}%): ', style: pw.TextStyle(fontSize: 12)),
pw.SizedBox(width: 8),
pw.Text('\$${tax.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12)),
],
),
pw.SizedBox(height: 6),
pw.Row(
mainAxisAlignment: pw.MainAxisAlignment.end,
children: [
pw.Expanded(child: pw.Container()),
pw.Text('Total: ', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
pw.SizedBox(width: 8),
pw.Text('\$${total.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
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

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: AppBar(
title: const Text('Simple Invoice'),
actions: [
IconButton(
icon: const Icon(Icons.picture_as_pdf),
tooltip: 'Generate PDF',
onPressed: _items.isEmpty
? null
    : () async {
await _generatePdf();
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
ElevatedButton.icon(
onPressed: _items.isEmpty
? null
    : () {
setState(() {

_nameCtrl.text = '';
});
},
icon: const Icon(Icons.save),
label: const Text('Save Draft (local)'),
),
const SizedBox(width: 12),
ElevatedButton.icon(
onPressed: _items.isEmpty
? null
    : () async {
await _generatePdf();
},
icon: const Icon(Icons.share),
label: const Text('Preview / Export PDF'),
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
