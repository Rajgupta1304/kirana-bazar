import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../location_service.dart';
import '../widgets/app_image.dart';
import '../widgets/wallet_sheet.dart';
import '../widgets/blinkit_category_tile.dart';
import '../widgets/blinkit_cart_pill.dart';
import 'category_products_screen.dart';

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
    bool isDetecting = false;
    String? gpsStatus;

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
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: isDetecting
                      ? null
                      : () async {
                          setModalState(() {
                            isDetecting = true;
                            gpsStatus = null;
                          });
                          final result = await LocationService.fetchCurrentAddress();
                          if (result.needsLocationSettings) {
                            await LocationService.openLocationSettings();
                          } else if (result.needsAppSettings) {
                            await LocationService.openAppSettings();
                          }
                          setModalState(() {
                            isDetecting = false;
                            if (result.success) {
                              addrCtrl.text = result.address;
                              gpsStatus = 'Current GPS location detected!';
                            } else {
                              gpsStatus = result.error ?? 'Could not detect location.';
                            }
                          });
                        },
                  icon: isDetecting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent))
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(isDetecting ? 'Detecting GPS...' : 'Use Current Location (GPS)'),
                ),
              ),
              if (gpsStatus != null) ...[
                const SizedBox(height: 6),
                Text(
                  gpsStatus!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: gpsStatus!.contains('detected') ? AppTheme.accent : AppTheme.discountCoral,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: addrCtrl,
                maxLines: 2,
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
                    if (!ctx.mounted) return;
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
    final householdCategories = filteredCategories
        .where((c) => c.section != 'Grocery & Kitchen' && c.section != 'Snacks & Drinks')
        .toList();

    void openCategoryBrowser(Category cat) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CategoryProductsScreen(
            initialCategoryId: cat.id,
            preloadedCategories: categories,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SafeArea(
            top: false,
            child: RefreshIndicator(
              color: AppTheme.strongSaffron,
              onRefresh: loadCategories,
              child: CustomScrollView(
                slivers: [
                  // Blinkit Signature Golden-Amber Header with "8 minutes", Address, Wallet, Profile & White Search Bar
                  SliverToBoxAdapter(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFFFDF70),
                            Color(0xFFFFEFA8),
                            Color(0xFFFFFBEB),
                            Colors.white,
                          ],
                          stops: [0.0, 0.55, 0.85, 1.0],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _showAddressSelectorSheet(context, cart),
                                  behavior: HitTestBehavior.opaque,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr('brand_in'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                          letterSpacing: -0.1,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        context.tr('in_8_mins'),
                                        style: const TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                          color: AppTheme.textPrimary,
                                          letterSpacing: -0.7,
                                          height: 1.08,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          const Text(
                                            'HOME',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w900,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          Flexible(
                                            child: Text(
                                              ' - ${cart.activeAddress}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF374151),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.textPrimary, size: 20),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Language Badge
                              GestureDetector(
                                onTap: () => showLanguagePickerSheet(context),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.translate_rounded, size: 13, color: AppTheme.strongSaffron),
                                      const SizedBox(width: 3),
                                      Text(
                                        AppLocalizations.getOption(cart.languageCode).shortBadge,
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: AppTheme.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              // Blinkit-style Wallet Pill
                              GestureDetector(
                                onTap: () => showKiranaWalletSheet(context),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.account_balance_wallet_rounded, size: 15, color: Color(0xFFB45309)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '₹${cart.walletBalance.toStringAsFixed(0)}',
                                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: AppTheme.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              // Blinkit-style Circular White Profile Icon
                              GestureDetector(
                                onTap: () => cart.goToProfile(),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: cart.currentUser != null && cart.currentUser!.profileImage.isNotEmpty
                                      ? AppImage(
                                          imageUrl: cart.currentUser!.profileImage,
                                          width: 36,
                                          height: 36,
                                          fit: BoxFit.cover,
                                          errorWidget: const Icon(Icons.person_rounded, color: AppTheme.textPrimary, size: 20),
                                        )
                                      : const Icon(Icons.person_rounded, color: AppTheme.textPrimary, size: 20),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Blinkit Crisp White Rounded Search Bar
                          Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE5E7EB)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) => setState(() => searchQuery = val),
                              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                hintText: context.tr('search_categories'),
                                hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 14, fontWeight: FontWeight.w500),
                                prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.textPrimary, size: 22),
                                suffixIcon: searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close, color: AppTheme.textSecondary, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => searchQuery = '');
                                        },
                                      )
                                    : const Icon(Icons.mic_none_rounded, color: AppTheme.textPrimary, size: 21),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (isLoading)
                    const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator(color: AppTheme.strongSaffron)),
                    )
                  else ...[
                    // Section 1: Grocery & Kitchen (4-Column Blinkit Rounded-Square Grid)
                    if (groceryCategories.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                          child: Text(
                            context.tr('grocery_kitchen'),
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            childAspectRatio: 0.64,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final cat = groceryCategories[index];
                              return BlinkitCategoryTile(
                                category: cat,
                                isSelected: cart.selectedCategory == cat.id,
                                onTap: () => openCategoryBrowser(cat),
                              );
                            },
                            childCount: groceryCategories.length,
                          ),
                        ),
                      ),
                    ],

                    // Section 2: Snacks & Drinks (4-Column Blinkit Rounded-Square Grid)
                    if (snackCategories.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                          child: Text(
                            context.tr('snacks_drinks'),
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            childAspectRatio: 0.64,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final cat = snackCategories[index];
                              return BlinkitCategoryTile(
                                category: cat,
                                isSelected: cart.selectedCategory == cat.id,
                                onTap: () => openCategoryBrowser(cat),
                              );
                            },
                            childCount: snackCategories.length,
                          ),
                        ),
                      ),
                    ],

                    // Section 3: Household & Essentials (4-Column Blinkit Rounded-Square Grid)
                    if (householdCategories.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                          child: Text(
                            context.tr('household_essentials'),
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            childAspectRatio: 0.64,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final cat = householdCategories[index];
                              return BlinkitCategoryTile(
                                category: cat,
                                isSelected: cart.selectedCategory == cat.id,
                                onTap: () => openCategoryBrowser(cat),
                              );
                            },
                            childCount: householdCategories.length,
                          ),
                        ),
                      ),
                    ],

                    SliverToBoxAdapter(
                      child: SizedBox(height: cart.totalItems > 0 ? 110 : 48),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Blinkit Floating Green "View cart" Capsule Pill
          if (cart.totalItems > 0)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: BlinkitFloatingCartPill(),
            ),
        ],
      ),
    );
  }
}
