import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api_service.dart';
import '../theme.dart';

class TaxInvoiceScreen extends StatefulWidget {
  final String orderId;
  final bool autoTriggerDownload;

  const TaxInvoiceScreen({
    super.key,
    required this.orderId,
    this.autoTriggerDownload = false,
  });

  @override
  State<TaxInvoiceScreen> createState() => _TaxInvoiceScreenState();
}

class _TaxInvoiceScreenState extends State<TaxInvoiceScreen> {
  static const MethodChannel _channel = MethodChannel('com.kiranabazar/invoice');

  Map<String, dynamic>? _invoice;
  bool _loading = true;
  bool _downloading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInvoice();
  }

  Future<void> _loadInvoice() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final data = await ApiService.getOrderInvoiceJson(widget.orderId);
    if (!mounted) return;
    if (data == null) {
      setState(() {
        _loading = false;
        _error = 'Unable to load Tax Invoice right now. Please try again.';
      });
      return;
    }
    setState(() {
      _invoice = data;
      _loading = false;
    });
    if (widget.autoTriggerDownload) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _downloadOrPrintPdf();
      });
    }
  }

  Future<void> _downloadOrPrintPdf() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final invNo = _invoice?['invoiceNumber']?.toString() ?? widget.orderId;
      final jobName = 'Tax_Invoice_$invNo';

      if (!kIsWeb) {
        final html = await ApiService.getOrderInvoiceHtml(widget.orderId);
        if (html != null && html.isNotEmpty) {
          await _channel.invokeMethod('printHtmlInvoice', {
            'html': html,
            'jobName': jobName,
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Select "Save as PDF" at the top right to save your Tax Invoice PDF.'),
                backgroundColor: Color(0xFF0C831F),
                duration: Duration(seconds: 3),
              ),
            );
          }
          return;
        }
      }

      // Fallback: open direct invoice URL in browser
      await _openInBrowser();
    } catch (_) {
      await _openInBrowser();
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _openInBrowser() async {
    final url = ApiService.getOrderInvoiceUrl(widget.orderId, autoPrint: true);
    try {
      if (!kIsWeb) {
        await _channel.invokeMethod('openExternalUrl', {'url': url});
        return;
      }
    } catch (_) {}
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice link copied to clipboard! Open in browser to download PDF.'),
          backgroundColor: Color(0xFF0C831F),
        ),
      );
    }
  }

  String _num2(dynamic v) {
    final d = (v is num) ? v.toDouble() : (double.tryParse(v?.toString() ?? '0') ?? 0.0);
    return d.toStringAsFixed(2);
  }

  String _num3(dynamic v) {
    final d = (v is num) ? v.toDouble() : (double.tryParse(v?.toString() ?? '0') ?? 0.0);
    return d.toStringAsFixed(3);
  }

  @override
  Widget build(BuildContext context) {
    final invNo = _invoice?['invoiceNumber']?.toString() ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tax Invoice',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
            ),
            Text(
              invNo.isNotEmpty ? 'Inv #$invNo • Order #${widget.orderId}' : 'Order #${widget.orderId}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
          ],
        ),
        actions: [
          if (_invoice != null)
            IconButton(
              icon: const Icon(Icons.open_in_browser_rounded, color: AppTheme.textPrimary),
              tooltip: 'Open in Browser',
              onPressed: _openInBrowser,
            ),
        ],
      ),
      bottomNavigationBar: _invoice == null
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 12,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _downloading ? null : _downloadOrPrintPdf,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0C831F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _downloading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                          )
                        : const Icon(Icons.download_rounded, size: 20),
                    label: Text(
                      _downloading ? 'Preparing Tax Invoice PDF...' : 'Download / Save Tax Invoice (PDF)',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.strongSaffron))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.receipt_long_outlined, size: 48, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadInvoice,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildBlinkitInvoicePaper(),
    );
  }

  Widget _buildBlinkitInvoicePaper() {
    final inv = _invoice!;
    final seller = Map<String, dynamic>.from((inv['seller'] as Map?) ?? {});
    final buyer = Map<String, dynamic>.from((inv['buyer'] as Map?) ?? {});
    final totals = Map<String, dynamic>.from((inv['totals'] as Map?) ?? {});
    final annexure = Map<String, dynamic>.from((inv['annexure'] as Map?) ?? {});
    final annexRows = (annexure['rows'] as List?) ?? [];
    final annexTotal = Map<String, dynamic>.from((annexure['total'] as Map?) ?? {});
    final lineItems = (inv['lineItems'] as List?) ?? [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // Paper Sheet Container matching attached Blinkit Tax Invoice layout
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black87, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Brand Logo + "Tax Invoice" Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.1)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.8),
                          children: [
                            TextSpan(text: 'kirana', style: TextStyle(color: Color(0xFF111827))),
                            TextSpan(text: 'bazar', style: TextStyle(color: Color(0xFF16A34A))),
                          ],
                        ),
                      ),
                      const Text(
                        'Tax Invoice',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.black),
                      ),
                    ],
                  ),
                ),

                // 2. Sold By / Seller + QR & Invoice Number
                Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.1)),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 64,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: const BoxDecoration(
                              border: Border(right: BorderSide(color: Colors.black87, width: 1.0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Sold By / Seller', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900)),
                                const SizedBox(height: 2),
                                Text(
                                  seller['legalName']?.toString() ?? 'KIRANA BAZAR COMMERCE PRIVATE LIMITED',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  seller['branchTitle']?.toString() ?? '',
                                  style: const TextStyle(fontSize: 10, color: Colors.black87),
                                ),
                                Text(
                                  seller['address']?.toString() ?? '',
                                  style: const TextStyle(fontSize: 10, color: Colors.black87),
                                ),
                                const SizedBox(height: 6),
                                _kvLine('GSTIN', seller['gstin']?.toString() ?? ''),
                                const Divider(height: 10, color: Colors.black54),
                                _kvLine('FSSAI License No.', seller['fssai']?.toString() ?? ''),
                                _kvLine('CIN', seller['cin']?.toString() ?? ''),
                                _kvLine('PAN', seller['pan']?.toString() ?? ''),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 36,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.black87),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(Icons.qr_code_2_rounded, size: 62, color: Colors.black),
                                ),
                                const SizedBox(height: 6),
                                const Text('Invoice Number :', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700)),
                                Text(
                                  inv['invoiceNumber']?.toString() ?? '',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Invoice To (Customer Address) + Order Id / Date / Place of Supply
                Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.1)),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 60,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: const BoxDecoration(
                              border: Border(right: BorderSide(color: Colors.black87, width: 1.0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Invoice To', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900)),
                                const SizedBox(height: 3),
                                _kvLine('Name', buyer['name']?.toString() ?? ''),
                                _kvLine('Address', buyer['address']?.toString() ?? ''),
                                _kvLine('Pin code', buyer['pincode']?.toString() ?? ''),
                                _kvLine('State', buyer['state']?.toString() ?? ''),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 40,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _kvLine('Order Id', inv['orderId']?.toString() ?? '', keyWidth: 62),
                                _kvLine('Invoice Date', inv['invoiceDate']?.toString() ?? '', keyWidth: 62),
                                _kvLine('Place of Supply', buyer['placeOfSupply']?.toString() ?? '', keyWidth: 62),
                                _kvLine('Payment', totals['paymentMethod']?.toString() ?? 'COD', keyWidth: 62),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 4. Horizontally Scrollable 14-Column Blinkit Tax Table (with HSN, UPC, CGST, SGST)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 780,
                    child: Column(
                      children: [
                        _buildTableHeader(),
                        ...lineItems.expand((rawItem) {
                          final item = Map<String, dynamic>.from(rawItem as Map);
                          final widgets = <Widget>[_buildMainItemRow(item)];
                          if (item['ancillary'] is Map) {
                            widgets.add(_buildAncillaryRow(Map<String, dynamic>.from(item['ancillary'] as Map)));
                          }
                          return widgets;
                        }),
                        _buildTotalRow(totals),
                      ],
                    ),
                  ),
                ),

                // 5. Amount in Words
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.0)),
                  ),
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 10.5, color: Colors.black),
                      children: [
                        const TextSpan(text: 'Amount in Words:  ', style: TextStyle(fontWeight: FontWeight.w900)),
                        TextSpan(
                          text: totals['amountInWords']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),

                // 6. Company Signatory Block
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              seller['legalName']?.toString() ?? 'KIRANA BAZAR COMMERCE PRIVATE LIMITED',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 3),
                            Text('GSTIN: ${seller['gstin'] ?? ''}  |  PAN: ${seller['pan'] ?? ''}', style: const TextStyle(fontSize: 9.5)),
                            Text('FSSAI: ${seller['fssai'] ?? ''}', style: const TextStyle(fontSize: 9.5)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: const [
                          Text(
                            'KiranaBazar',
                            style: TextStyle(fontSize: 16, fontStyle: FontStyle.italic, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                          ),
                          SizedBox(height: 2),
                          Text('Authorised Signatory', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ],
                  ),
                ),

                // 7. Reverse Charge & Terms
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.black87, width: 1.0)),
                  ),
                  child: const Text(
                    'Whether the tax is payable on reverse charge - No',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Terms & Conditions:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
                      SizedBox(height: 3),
                      Text('1. For queries regarding this order, please reach out via Kirana Bazar Help & Support.', style: TextStyle(fontSize: 9.2)),
                      Text('2. Seller FSSAI details can be verified at https://foscos.fssai.gov.in/.', style: TextStyle(fontSize: 9.2)),
                      Text('3. MRP displayed is as printed on product packaging; payable value includes offers & GST.', style: TextStyle(fontSize: 9.2)),
                      Text('4. Delivery & other charges are ancillary to the principal supply of goods.', style: TextStyle(fontSize: 9.2)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Wallet / COD / UPI Settlement Summary Strip
          if ((_toDouble(totals['walletUsed']) > 0) || (_toDouble(totals['tip']) > 0)) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Payment Settlement Breakdown', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  _settlementRow('Tax Invoice Total', '₹${_num2(totals['invoiceTotal'])}'),
                  if (_toDouble(totals['tip']) > 0)
                    _settlementRow('Delivery Partner Tip', '₹${_num2(totals['tip'])}'),
                  if (_toDouble(totals['walletUsed']) > 0)
                    _settlementRow('Paid via Kirana Cash Wallet', '-₹${_num2(totals['walletUsed'])}', color: const Color(0xFF0C831F)),
                  const Divider(height: 12),
                  _settlementRow(
                    'Net Paid (${totals['paymentMethod'] ?? 'COD'})',
                    '₹${_num2(totals['netPayableAfterWallet'])}',
                    bold: true,
                  ),
                ],
              ),
            ),
          ],

          // Annexure Table (matching Page 2 of Blinkit Tax Invoice)
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Annexure — ${annexure['natureOfCharge'] ?? 'Delivery & handling charge'}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black87, width: 1.0),
            ),
            child: Column(
              children: [
                Container(
                  color: const Color(0xFFF9FAFB),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  child: const Row(
                    children: [
                      Expanded(flex: 2, child: Text('Tax Rate', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 3, child: Text('Taxable Val', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 2, child: Text('CGST', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 2, child: Text('SGST', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 2, child: Text('Cess', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                    ],
                  ),
                ),
                if (annexRows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    child: Row(
                      children: [
                        Expanded(flex: 2, child: Text('0.00% (FREE)', style: TextStyle(fontSize: 9.5))),
                        Expanded(flex: 3, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5))),
                        Expanded(flex: 2, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5))),
                        Expanded(flex: 2, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5))),
                        Expanded(flex: 2, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5))),
                      ],
                    ),
                  )
                else
                  ...annexRows.map((raw) {
                    final r = Map<String, dynamic>.from(raw as Map);
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Colors.black26))),
                      child: Row(
                        children: [
                          Expanded(flex: 2, child: Text('${_num2(r['taxRate'])}%', style: const TextStyle(fontSize: 9.5))),
                          Expanded(flex: 3, child: Text(_num3(r['taxableValue']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5))),
                          Expanded(flex: 2, child: Text(_num3(r['cgst']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5))),
                          Expanded(flex: 2, child: Text(_num3(r['sgst']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5))),
                          const Expanded(flex: 2, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5))),
                        ],
                      ),
                    );
                  }),
                Container(
                  color: const Color(0xFFF9FAFB),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Colors.black87))),
                  child: Row(
                    children: [
                      const Expanded(flex: 2, child: Text('Total', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 3, child: Text(_num3(annexTotal['taxableValue']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 2, child: Text(_num3(annexTotal['cgst']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      Expanded(flex: 2, child: Text(_num3(annexTotal['sgst']), textAlign: TextAlign.right, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                      const Expanded(flex: 2, child: Text('0.000', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  Widget _kvLine(String k, String v, {double keyWidth = 86}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: keyWidth,
            child: Text(k, style: const TextStyle(fontSize: 9.8, fontWeight: FontWeight.w800)),
          ),
          const Text(': ', style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w700)),
          Expanded(
            child: Text(v, style: const TextStyle(fontSize: 9.8, color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  Widget _settlementRow(String label, String val, {Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 11, fontWeight: bold ? FontWeight.w900 : FontWeight.w600)),
          Text(
            val,
            style: TextStyle(
              fontSize: bold ? 12.5 : 11,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w800,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  static const List<int> _colFlex = [4, 8, 23, 7, 7, 4, 9, 6, 7, 6, 7, 7];

  Widget _buildTableHeader() {
    const headers = [
      'Sr.',
      'UPC',
      'Item Description (HSN)',
      'MRP',
      'Disc.',
      'Qty',
      'Taxable',
      'CGST%',
      'CGST ₹',
      'SGST%',
      'SGST ₹',
      'Total ₹',
    ];
    return Container(
      color: const Color(0xFFF9FAFB),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black87, width: 1.0)),
      ),
      child: Row(
        children: List.generate(headers.length, (i) {
          return Expanded(
            flex: _colFlex[i],
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              decoration: BoxDecoration(
                border: Border(
                  right: i < headers.length - 1
                      ? const BorderSide(color: Colors.black54, width: 0.7)
                      : BorderSide.none,
                ),
              ),
              child: Text(
                headers[i],
                textAlign: i == 2 ? TextAlign.left : TextAlign.center,
                style: const TextStyle(fontSize: 9.2, fontWeight: FontWeight.w900),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildMainItemRow(Map<String, dynamic> item) {
    final cells = [
      item['srNo']?.toString() ?? '',
      item['upc']?.toString() ?? '',
      item['description']?.toString() ?? '',
      _num2(item['mrp']),
      _num2(item['discount']),
      item['qty']?.toString() ?? '1',
      _num2(item['taxableValue']),
      _num2(item['cgstPct']),
      _num2(item['cgstAmt']),
      _num2(item['sgstPct']),
      _num2(item['sgstAmt']),
      _num2(item['total']),
    ];
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black45, width: 0.7)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(cells.length, (i) {
            final align = i == 2
                ? TextAlign.left
                : (i == 0 || i == 1 || i == 5)
                    ? TextAlign.center
                    : TextAlign.right;
            return Expanded(
              flex: _colFlex[i],
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: i < cells.length - 1
                        ? const BorderSide(color: Colors.black38, width: 0.7)
                        : BorderSide.none,
                  ),
                ),
                child: Text(
                  cells[i],
                  textAlign: align,
                  style: TextStyle(
                    fontSize: i == 1 ? 8.5 : 9.3,
                    fontFamily: i == 1 ? 'monospace' : null,
                    fontWeight: i == 11 ? FontWeight.w900 : FontWeight.w500,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildAncillaryRow(Map<String, dynamic> anc) {
    final cells = [
      '',
      '',
      anc['description']?.toString() ?? 'Delivery and other charges',
      '-',
      '-',
      '-',
      _num2(anc['taxableValue']),
      _num2(anc['cgstPct']),
      _num2(anc['cgstAmt']),
      _num2(anc['sgstPct']),
      _num2(anc['sgstAmt']),
      _num2(anc['total']),
    ];
    return Container(
      color: const Color(0xFFFCFCFC),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black54, width: 0.7)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(cells.length, (i) {
            final align = i == 2
                ? TextAlign.left
                : (i <= 5)
                    ? TextAlign.center
                    : TextAlign.right;
            return Expanded(
              flex: _colFlex[i],
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: i < cells.length - 1
                        ? const BorderSide(color: Colors.black38, width: 0.7)
                        : BorderSide.none,
                  ),
                ),
                child: Text(
                  cells[i],
                  textAlign: align,
                  style: const TextStyle(fontSize: 8.8, color: Colors.black87),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildTotalRow(Map<String, dynamic> totals) {
    final cells = [
      '',
      '',
      'Total',
      '',
      '',
      totals['totalQty']?.toString() ?? '',
      _num2(totals['totalTaxable']),
      '',
      _num2(totals['totalCgst']),
      '',
      _num2(totals['totalSgst']),
      _num2(totals['invoiceTotal']),
    ];
    return Container(
      color: const Color(0xFFF3F4F6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black87, width: 1.0)),
      ),
      child: Row(
        children: List.generate(cells.length, (i) {
          final align = i == 2
              ? TextAlign.left
              : (i == 5)
                  ? TextAlign.center
                  : TextAlign.right;
          return Expanded(
            flex: _colFlex[i],
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              decoration: BoxDecoration(
                border: Border(
                  right: i < cells.length - 1
                      ? const BorderSide(color: Colors.black54, width: 0.7)
                      : BorderSide.none,
                ),
              ),
              child: Text(
                cells[i],
                textAlign: align,
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900),
              ),
            ),
          );
        }),
      ),
    );
  }
}
