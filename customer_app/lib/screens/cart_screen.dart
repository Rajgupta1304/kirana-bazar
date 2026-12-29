import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../theme.dart';
import '../api_service.dart';
import '../widgets/app_image.dart';
import '../widgets/wallet_sheet.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  String _paymentMethod = 'COD'; // COD | UPI
  bool _useWallet = false;
  double _tip = 0.0;
  String _deliveryInstruction = '';
  final TextEditingController _couponCtrl = TextEditingController();
  String _appliedCouponCode = '';
  double _couponDiscount = 0.0;
  String? _couponMessage;
  bool _couponLoading = false;
  List<Map<String, dynamic>> _availableCoupons = [];

  @override
  void initState() {
    super.initState();
    _loadCoupons();
  }

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCoupons() async {
    final list = await ApiService.getCoupons();
    if (mounted) {
      setState(() => _availableCoupons = list);
    }
  }

  Future<void> _applyCoupon(String code, double subtotal) async {
    if (code.trim().isEmpty) return;
    setState(() {
      _couponLoading = true;
      _couponMessage = null;
    });
    final res = await ApiService.validateCoupon(code.trim(), subtotal);
    if (!mounted) return;
    setState(() {
      _couponLoading = false;
      if (res['valid'] == true) {
        _appliedCouponCode = (res['code'] ?? code.trim().toUpperCase()).toString();
        _couponDiscount = double.tryParse((res['discount'] ?? 0).toString()) ?? 0.0;
        _couponCtrl.text = _appliedCouponCode;
        _couponMessage = 'Applied $_appliedCouponCode — You save ₹${_couponDiscount.toStringAsFixed(0)}!';
      } else {
        _appliedCouponCode = '';
        _couponDiscount = 0.0;
        _couponMessage = (res['error'] ?? 'Invalid coupon code').toString();
      }
    });
  }

  void _removeCoupon() {
    setState(() {
      _appliedCouponCode = '';
      _couponDiscount = 0.0;
      _couponMessage = null;
      _couponCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    if (cart.items.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(title: Text(context.tr('checkout'))),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(context.tr('cart_empty'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(context.tr('cart_empty_sub'), style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => cart.goToHome(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.strongSaffron,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(context.tr('explore_products'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    final double itemTotal = cart.totalAmount;
    final double effectiveDiscount = _appliedCouponCode.isNotEmpty ? _couponDiscount.clamp(0, itemTotal) : 0.0;
    final double deliveryFee = itemTotal >= 500 ? 0.0 : 15.0;
    final double preWalletTotal = (itemTotal - effectiveDiscount + deliveryFee + _tip).clamp(0, double.infinity);
    final double walletAvail = cart.walletBalance;
    final double walletUsed = (_useWallet && walletAvail > 0) ? (walletAvail < preWalletTotal ? walletAvail : preWalletTotal) : 0.0;
    final double remainingWallet = (walletAvail - walletUsed).clamp(0, double.infinity);
    final double grandTotal = (preWalletTotal - walletUsed).clamp(0, double.infinity);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(context.tr('checkout'))),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer, color: AppTheme.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('delivery_in_mins'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                          Text(
                            'Shipment of ${cart.totalItems} item${cart.totalItems == 1 ? '' : 's'}',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = cart.items[index];
                final reachedMax = item.product.stock > 0 && item.quantity >= item.product.stock;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AppImage(
                          imageUrl: item.product.image,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorWidget: Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.image, color: Colors.grey),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.product.displayName(cart.languageCode), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textPrimary)),
                            const SizedBox(height: 4),
                            Text(item.product.displayUnit(cart.languageCode), style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('₹${item.product.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: AppTheme.textPrimary)),
                          ],
                        ),
                      ),
                      // Clean AllBlink-style Outlined Quantity Stepper
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderLight, width: 1.2),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, color: AppTheme.textPrimary, size: 15),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              onPressed: () => cart.remove(item.product),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppTheme.textPrimary)),
                            ),
                            IconButton(
                              icon: Icon(Icons.add, color: reachedMax ? Colors.grey.shade300 : AppTheme.strongSaffron, size: 15),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              onPressed: reachedMax ? null : () => cart.add(item.product),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
              childCount: cart.items.length,
            ),
          ),

          // Coupons, Tip, Instructions, Payment & Bill Details
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Promo Code Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.local_offer_outlined, size: 18, color: AppTheme.accent),
                            const SizedBox(width: 8),
                            Text(context.tr('apply_coupon'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _couponCtrl,
                                textCapitalization: TextCapitalization.characters,
                                decoration: InputDecoration(
                                  hintText: 'Enter code (e.g. FLAT50)',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _appliedCouponCode.isNotEmpty
                                ? TextButton(
                                    onPressed: _removeCoupon,
                                    child: const Text('Remove', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                  )
                                : ElevatedButton(
                                    onPressed: _couponLoading ? null : () => _applyCoupon(_couponCtrl.text, itemTotal),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.accent,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: Text(_couponLoading ? '...' : 'Apply', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                          ],
                        ),
                        if (_couponMessage != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _couponMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _appliedCouponCode.isNotEmpty ? const Color(0xFF0C831F) : Colors.redAccent,
                            ),
                          ),
                        ],
                        if (_availableCoupons.isNotEmpty && _appliedCouponCode.isEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _availableCoupons.map((c) {
                              final code = (c['code'] ?? '').toString();
                              final title = (c['title'] ?? code).toString();
                              return ActionChip(
                                label: Text('$code · $title', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                backgroundColor: const Color(0xFFECFDF5),
                                side: const BorderSide(color: Color(0xFFA7F3D0)),
                                onPressed: () => _applyCoupon(code, itemTotal),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Tip & Delivery Instructions
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.tr('tip_partner'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [0.0, 10.0, 20.0, 30.0].map((amt) {
                            final selected = _tip == amt;
                              return ChoiceChip(
                                label: Text(amt == 0 ? 'No Tip' : '₹${amt.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: selected ? Colors.white : AppTheme.textPrimary)),
                                selected: selected,
                                selectedColor: AppTheme.strongSaffron,
                                onSelected: (_) => setState(() => _tip = amt),
                              );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Text(context.tr('delivery_instructions'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: ['Leave at door', "Don't ring bell", 'Call on arrival'].map((note) {
                            final selected = _deliveryInstruction == note;
                            return ChoiceChip(
                              label: Text(note, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: selected ? Colors.white : Colors.black87)),
                              selected: selected,
                              selectedColor: AppTheme.secondary,
                              onSelected: (_) => setState(() => _deliveryInstruction = selected ? '' : note),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Payment Method Selector + Kirana Cash Split Wallet
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Kirana Cash Wallet Section (always visible so users can split payment or top up)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: _useWallet && walletAvail > 0 ? AppTheme.cardMintSoft : AppTheme.saffronSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _useWallet && walletAvail > 0 ? const Color(0xFFBBF7D0) : AppTheme.saffronBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.account_balance_wallet_rounded, color: AppTheme.accent, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(context.tr('use_wallet'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppTheme.textPrimary)),
                                        Text(
                                          walletAvail > 0
                                              ? 'Available: ₹${walletAvail.toStringAsFixed(0)} (can combine with COD / UPI)'
                                              : 'Balance: ₹0 · Tap Add Money to top up',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: walletAvail > 0 ? AppTheme.accent : AppTheme.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (walletAvail > 0)
                                    Switch(
                                      value: _useWallet,
                                      activeColor: AppTheme.accent,
                                      onChanged: (v) => setState(() => _useWallet = v),
                                    )
                                  else
                                    TextButton(
                                      onPressed: () => showKiranaWalletSheet(context),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        backgroundColor: AppTheme.strongSaffron,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: const Text('+ Add', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                                    ),
                                ],
                              ),
                              if (_useWallet && walletUsed > 0) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFBBF7D0)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        grandTotal == 0
                                            ? '✓ Full order paid via Wallet (₹${walletUsed.toStringAsFixed(0)})'
                                            : 'Using Wallet: -₹${walletUsed.toStringAsFixed(0)}  •  Remaining Payable: ₹${grandTotal.toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.accent),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Remaining Wallet Balance after order: ₹${remainingWallet.toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (grandTotal > 0) ...[
                          Text(
                            walletUsed > 0
                                ? 'Pay Remaining ₹${grandTotal.toStringAsFixed(0)} via'
                                : 'Payment Method',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppTheme.textPrimary),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _paymentMethod = 'COD'),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _paymentMethod == 'COD' ? AppTheme.saffronSoft : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _paymentMethod == 'COD' ? AppTheme.strongSaffron : AppTheme.borderLight, width: 1.4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.payments_outlined, size: 17, color: _paymentMethod == 'COD' ? AppTheme.strongSaffron : AppTheme.textSecondary),
                                        const SizedBox(width: 6),
                                        Text(context.tr('cod'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _paymentMethod == 'COD' ? AppTheme.textPrimary : AppTheme.textSecondary)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setState(() => _paymentMethod = 'UPI'),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _paymentMethod == 'UPI' ? AppTheme.saffronSoft : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _paymentMethod == 'UPI' ? AppTheme.strongSaffron : AppTheme.borderLight, width: 1.4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.qr_code_2_rounded, size: 17, color: _paymentMethod == 'UPI' ? AppTheme.strongSaffron : AppTheme.textSecondary),
                                        const SizedBox(width: 6),
                                        Text(context.tr('upi'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _paymentMethod == 'UPI' ? AppTheme.textPrimary : AppTheme.textSecondary)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Bill Details
                  Text(context.tr('bill_details'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        _BillRow(title: 'Item Total', amount: itemTotal),
                        if (effectiveDiscount > 0)
                          _BillRow(title: 'Coupon ($_appliedCouponCode)', amount: -effectiveDiscount, isDiscount: true),
                        _BillRow(title: 'Delivery Fee', amount: deliveryFee, isFree: deliveryFee == 0),
                        const _BillRow(title: 'Handling Charge', amount: 0, isFree: true),
                        if (_tip > 0) _BillRow(title: 'Rider Tip', amount: _tip),
                        if (walletUsed > 0) ...[
                          _BillRow(title: 'Kirana Cash Used', amount: -walletUsed, isDiscount: true),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Remaining Wallet Balance', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w600)),
                                Text('₹${remainingWallet.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12.5, color: AppTheme.accent, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                        ],
                        if (itemTotal < 500)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Add ₹${(500 - itemTotal).toStringAsFixed(0)} more for FREE delivery',
                                style: const TextStyle(fontSize: 11, color: AppTheme.accent, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(context.tr('to_pay'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                            Text('₹${grandTotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 110),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
        ),
        child: ElevatedButton(
          onPressed: () async {
            if (cart.isGuest) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Please sign in with your account to place an order'),
                  backgroundColor: AppTheme.secondary,
                  action: SnackBarAction(
                    label: 'Sign In',
                    textColor: AppTheme.primary,
                    onPressed: () => cart.goToProfile(),
                  ),
                ),
              );
              return;
            }

            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (_) => const Center(child: CircularProgressIndicator(color: AppTheme.accent)),
            );

            final orderItems = cart.items.map((i) => {
              'id': i.product.id,
              'name': i.product.name,
              'price': i.product.price,
              'quantity': i.quantity,
              'storeId': i.product.storeId.isNotEmpty ? i.product.storeId : 'store_1'
            }).toList();

            final order = await ApiService.placeOrder(
              orderItems,
              cart.currentUser!,
              _tip,
              _paymentMethod,
              couponCode: _appliedCouponCode,
              deliveryInstructions: _deliveryInstruction,
              useWallet: _useWallet,
            );
            if (!mounted) return;
            Navigator.pop(context); // pop loading

            if (order != null) {
              cart.clear();
              cart.refreshWallet();
              _removeCoupon();
              cart.notifyOrderPlaced(order);
              showDialog(
                context: context,
                builder: (BuildContext ctx) {
                  return AlertDialog(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    backgroundColor: Colors.white,
                    contentPadding: const EdgeInsets.all(24),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                          child: const Icon(Icons.check_circle_rounded, size: 54, color: AppTheme.accent),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Order Placed Successfully!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Order #${order.id} · ₹${order.grandTotal.toStringAsFixed(0)} (${order.paymentMethod})\nYour store is packing items for 8-min dispatch.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: Colors.grey.shade300),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: const Text('Close', style: TextStyle(color: Colors.black87)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  cart.goToOrders();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.strongSaffron,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: const Text('Track Live ➔', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            } else {
              final errMsg = ApiService.lastOrderError ?? 'Failed to place order. Please check stock & address.';
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errMsg), backgroundColor: Colors.red));
            }
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    grandTotal == 0 && walletUsed > 0
                        ? '₹${walletUsed.toStringAsFixed(0)} Wallet'
                        : '₹${grandTotal.toStringAsFixed(0)}${walletUsed > 0 ? ' (+₹${walletUsed.toStringAsFixed(0)} Wallet)' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  Text(
                    grandTotal == 0 && walletUsed > 0
                        ? 'PAID VIA KIRANA CASH'
                        : (_paymentMethod == 'COD'
                            ? (walletUsed > 0 ? 'REMAINING VIA COD' : 'PAY ON DELIVERY')
                            : (walletUsed > 0 ? 'REMAINING VIA UPI' : 'PAY VIA UPI')),
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(context.tr('place_order'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_ios, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final String title;
  final double amount;
  final bool isFree;
  final bool isDiscount;
  const _BillRow({required this.title, required this.amount, this.isFree = false, this.isDiscount = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: TextStyle(color: isDiscount ? const Color(0xFF0C831F) : AppTheme.textSecondary, fontWeight: FontWeight.w600)),
          isFree
              ? const Text('FREE', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0C831F)))
              : isDiscount
                  ? Text('-₹${amount.abs().toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0C831F)))
                  : Text('₹${amount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
