import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../widgets/app_image.dart';
import '../widgets/wallet_sheet.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Category> categories = [];
  bool isLoading = true;
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadCategories();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> loadCategories() async {
    setState(() => isLoading = true);
    try {
      final cats = await ApiService.getCategories();
      if (mounted) {
        setState(() {
          categories = cats;
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          categories = [];
          isLoading = false;
        });
      }
    }
  }

  void _showAddressSelectorSheet(BuildContext context, CartProvider cart) {
    final user = cart.currentUser;
    final savedAddresses = cart.savedAddresses;
    final currentAddress = cart.activeAddress;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          top: 20,
          left: 20,
          right: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.location_on, color: Color(0xFF0C8CE9), size: 24),
                    SizedBox(width: 8),
                    Text(
                      'Select Delivery Location',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black54),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'SAVED ADDRESSES',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 0.5),
            ),
            const SizedBox(height: 8),
            ...savedAddresses.map((addr) {
              final isSelected = addr == currentAddress;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEFF6FF) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF0C8CE9) : Colors.grey.shade200,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: ListTile(
                  onTap: () async {
                    cart.setDeliveryAddress(addr);
                    if (user != null) {
                      ApiService.updateUser(user.id, address: addr);
                    }
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Delivery address set to: $addr'),
                        backgroundColor: const Color(0xFF0C831F),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0C8CE9).withOpacity(0.15) : Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      addr.toLowerCase().contains('office') || addr.toLowerCase().contains('park') || addr.toLowerCase().contains('work')
                          ? Icons.business
                          : Icons.home,
                      color: isSelected ? const Color(0xFF0C8CE9) : Colors.grey.shade700,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    addr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? const Color(0xFF0C8CE9) : const Color(0xFF1E293B),
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle, color: Color(0xFF0C8CE9), size: 22)
                      : null,
                ),
              );
            }),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showAddNewAddressDialog(context, cart);
                },
                icon: const Icon(Icons.add_location_alt_outlined, color: Color(0xFF0C8CE9)),
                label: const Text(
                  '+ Add or Edit Address',
                  style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0C8CE9), fontSize: 14),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0C8CE9), width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddNewAddressDialog(BuildContext context, CartProvider cart) {
    final addrCtrl = TextEditingController(text: cart.activeAddress);
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            top: 24,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Enter Delivery Address', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addrCtrl,
                maxLines: 2,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'e.g. Flat 102, Metro Heights, Sector 104',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isSaving ? null : () async {
                    final text = addrCtrl.text.trim();
                    if (text.isEmpty) return;
                    setModalState(() => isSaving = true);
                    cart.setDeliveryAddress(text);
                    final user = cart.currentUser;
                    if (user != null) {
                      await ApiService.updateUser(user.id, address: text);
                    }
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Address updated successfully!'),
                        backgroundColor: Color(0xFF0C831F),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.strongSaffron,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: isSaving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save & Deliver Here', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    // Filter categories by search (matches both English and localized names)
    final filteredCategories = categories.where((cat) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase();
      return cat.name.toLowerCase().contains(q) ||
          cat.displayName(cart.languageCode).toLowerCase().contains(q) ||
          cat.translations.values.any((t) => t.toLowerCase().contains(q));
    }).toList();

    final groceryCategories = filteredCategories.where((c) => c.section == 'Grocery & Kitchen').toList();
    final snackCategories = filteredCategories.where((c) => c.section == 'Snacks & Drinks').toList();
    final otherCategories = filteredCategories.where((c) => c.section != 'Grocery & Kitchen' && c.section != 'Snacks & Drinks').toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      bottomSheet: cart.totalItems > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: AppTheme.heroGradient,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.strongSaffron.withOpacity(0.32),
                    blurRadius: 15,
                    offset: const Offset(0, -4),
                  )
                ],
              ),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${cart.totalItems} ITEM${cart.totalItems == 1 ? '' : 'S'} • ₹${cart.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13.5),
                        ),
                        const Text(
                          'Extra charges may apply at checkout',
                          style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => cart.goToCart(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Text(
                              context.tr('view_cart'),
                              style: const TextStyle(color: AppTheme.primaryDark, fontWeight: FontWeight.w900, fontSize: 13),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward, size: 14, color: AppTheme.strongSaffron),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppTheme.strongSaffron,
          onRefresh: loadCategories,
          child: CustomScrollView(
            slivers: [
              // AllBlink-style Warm Cream Categories Header with White Search Bar
              SliverToBoxAdapter(
                child: Container(
                  color: AppTheme.background,
                  padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _showAddressSelectorSheet(context, cart),
                              behavior: HitTestBehavior.opaque,
                              child: Row(
                                children: [
                                  const Icon(Icons.location_on_rounded, color: AppTheme.strongSaffron, size: 22),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Categories · 8 mins', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSecondary)),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                'Home - ${cart.activeAddress}',
                                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textPrimary, size: 18),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => showKiranaWalletSheet(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.cardMintSoft,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: const Color(0xFFBBF7D0)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.account_balance_wallet_outlined, size: 14, color: AppTheme.accent),
                                  const SizedBox(width: 4),
                                  Text(
                                    '₹${cart.walletBalance.toStringAsFixed(0)}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppTheme.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.saffronBorder.withOpacity(0.7)),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(() => searchQuery = val),
                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: context.tr('search_categories'),
                            hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
                            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.textSecondary, size: 20),
                            suffixIcon: searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, color: AppTheme.textSecondary, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => searchQuery = '');
                                    },
                                  )
                                : const Icon(Icons.mic_none_rounded, color: AppTheme.textSecondary, size: 20),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (isLoading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: AppTheme.blinkitGreen)),
                )
              else ...[
                // Section 1: Grocery & Kitchen
                if (groceryCategories.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                      child: Text(
                        context.tr('grocery_kitchen'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.78,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 14,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CategoryGridCard(category: groceryCategories[index]),
                        childCount: groceryCategories.length,
                      ),
                    ),
                  ),
                ],

                // Section 2: Snacks & Drinks
                if (snackCategories.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
                      child: Text(
                        context.tr('snacks_drinks'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.78,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 14,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CategoryGridCard(category: snackCategories[index]),
                        childCount: snackCategories.length,
                      ),
                    ),
                  ),
                ],

                // Other remaining categories
                if (otherCategories.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
                      child: Text(
                        context.tr('more_categories'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.78,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 14,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CategoryGridCard(category: otherCategories[index]),
                        childCount: otherCategories.length,
                      ),
                    ),
                  ),
                ],

                SliverToBoxAdapter(
                  child: SizedBox(height: cart.totalItems > 0 ? 120 : 60),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryGridCard extends StatelessWidget {
  final Category category;
  const _CategoryGridCard({required this.category});

  Color _getCardColor(String id) {
    final colors = [
      const Color(0xFFE8F8F5), // Light mint
      const Color(0xFFEFF6FF), // Soft sky blue
      const Color(0xFFFEFCE8), // Cream yellow
      const Color(0xFFFFF1F2), // Soft rose
      const Color(0xFFF5F3FF), // Light lavender
      const Color(0xFFFFF7ED), // Light peach
    ];
    return colors[id.hashCode.abs() % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final isSelected = cart.selectedCategory == category.id;
    final cardBg = _getCardColor(category.id);

    return GestureDetector(
      onTap: () {
        context.read<CartProvider>().selectCategoryAndGoHome(category.id);
      },
      child: Column(
        children: [
          // AllBlink-style White Circular Category Tile on Cream Background
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? AppTheme.strongSaffron : AppTheme.saffronBorder.withOpacity(0.75),
                width: isSelected ? 2.2 : 1.2,
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 3)),
              ],
            ),
            padding: const EdgeInsets.all(6),
            child: ClipOval(
              child: category.image.isNotEmpty
                  ? AppImage(
                      imageUrl: category.image,
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                      errorWidget: Center(child: Text(category.icon, style: const TextStyle(fontSize: 30))),
                    )
                  : Center(child: Text(category.icon, style: const TextStyle(fontSize: 30))),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Text(
              category.displayName(cart.languageCode),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                color: isSelected ? AppTheme.strongSaffron : AppTheme.textPrimary,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
