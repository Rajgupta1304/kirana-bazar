import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../api_service.dart';
import '../cart_provider.dart';
import '../theme.dart';

void showKiranaWalletSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _KiranaWalletSheet(),
  );
}

class _KiranaWalletSheet extends StatefulWidget {
  const _KiranaWalletSheet();

  @override
  State<_KiranaWalletSheet> createState() => _KiranaWalletSheetState();
}

class _KiranaWalletSheetState extends State<_KiranaWalletSheet> {
  double _balance = 0;
  List<Map<String, dynamic>> _transactions = [];
  bool _loading = true;
  bool _toppingUp = false;
  final TextEditingController _amountCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWallet() async {
    final cart = context.read<CartProvider>();
    if (cart.isGuest) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final res = await ApiService.getWallet();
    if (!mounted) return;
    final bal = double.tryParse((res['walletBalance'] ?? 0).toString()) ?? 0.0;
    final txns = (res['transactions'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    cart.setWalletBalance(bal);
    setState(() {
      _balance = bal;
      _transactions = txns;
      _loading = false;
    });
  }

  Future<void> _topUp(double amount) async {
    final cart = context.read<CartProvider>();
    if (cart.isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to add Kirana Cash'), backgroundColor: Colors.orange),
      );
      return;
    }
    if (amount < 10 || amount > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an amount between ₹10 and ₹10,000'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    setState(() => _toppingUp = true);
    final res = await ApiService.topUpWallet(amount);
    if (!mounted) return;
    setState(() => _toppingUp = false);

    if (res['success'] == true) {
      final bal = double.tryParse((res['walletBalance'] ?? 0).toString()) ?? _balance;
      final txns = (res['transactions'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      cart.setWalletBalance(bal);
      _amountCtrl.clear();
      setState(() {
        _balance = bal;
        _transactions = txns;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('₹${amount.toStringAsFixed(0)} added to Kirana Cash!'),
          backgroundColor: AppTheme.accent,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['error'] ?? 'Failed to add money').toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final displayBal = _loading ? cart.walletBalance : _balance;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.account_balance_wallet_rounded, color: AppTheme.accent, size: 24),
                  SizedBox(width: 8),
                  Text('Kirana Cash Wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary)),
                ],
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 12),

          // AllBlink-style Mint Green Balance Card with Saffron Add Money CTA
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppTheme.walletMintGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Available Balance', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      '₹${displayBal.toStringAsFixed(0)}',
                      style: const TextStyle(color: AppTheme.textPrimary, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    if (!_toppingUp) _topUp(250);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.strongSaffron,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text('+ Add ₹250', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (cart.isGuest)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppTheme.cardYellow, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.primary)),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: AppTheme.secondary, size: 18),
                  SizedBox(width: 8),
                  Expanded(child: Text('Sign in to add money and use Kirana Cash at checkout.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ],
              ),
            )
          else ...[
            const Text('QUICK ADD MONEY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textSecondary, letterSpacing: 0.5)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [100.0, 250.0, 500.0, 1000.0].map((amt) {
                return ActionChip(
                  label: Text('+₹${amt.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.accent)),
                  backgroundColor: AppTheme.cardMint,
                  side: const BorderSide(color: Color(0xFFA7F3D0)),
                  onPressed: _toppingUp ? null : () => _topUp(amt),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Custom amount (₹10 - ₹10,000)',
                      prefixText: '₹ ',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _toppingUp
                      ? null
                      : () {
                          final v = double.tryParse(_amountCtrl.text.trim()) ?? 0;
                          _topUp(v);
                        },
                  child: Text(_toppingUp ? '...' : 'Add'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('RECENT TRANSACTIONS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.textSecondary, letterSpacing: 0.5)),
            const SizedBox(height: 8),
            Flexible(
              child: _loading
                  ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: AppTheme.accent)))
                  : _transactions.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(child: Text('No wallet transactions yet.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12))),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: _transactions.length,
                          separatorBuilder: (_, __) => const Divider(height: 12),
                          itemBuilder: (_, i) {
                            final t = _transactions[i];
                            final isCredit = (t['type'] ?? '').toString().toUpperCase() == 'CREDIT';
                            final amt = double.tryParse((t['amount'] ?? 0).toString()) ?? 0;
                            final desc = (t['description'] ?? (isCredit ? 'Wallet Credit' : 'Order Payment')).toString();
                            return Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: isCredit ? AppTheme.cardMint : const Color(0xFFFEF2F2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                                    size: 16,
                                    color: isCredit ? AppTheme.accent : AppTheme.discountCoral,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(desc, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                                ),
                                Text(
                                  '${isCredit ? '+' : '-'}₹${amt.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: isCredit ? AppTheme.accent : AppTheme.discountCoral,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
            ),
          ],
        ],
      ),
    );
  }
}
