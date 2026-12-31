import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../api_service.dart';
import '../cart_provider.dart';
import '../models.dart';
import '../theme.dart';
import '../app_localizations.dart';
import '../widgets/app_image.dart';
import '../widgets/blinkit_cart_pill.dart';

/// Real Blinkit-style Split-Sidebar Category Browser:
/// Left vertical rail switches categories in 1 tap; Right pane shows Sort chips + 2-column product grid.
class CategoryProductsScreen extends StatefulWidget {
  final String initialCategoryId;
  final List<Category>? preloadedCategories;
  final List<Product>? preloadedProducts;

  const CategoryProductsScreen({
    super.key,
    required this.initialCategoryId,
    this.preloadedCategories,
    this.preloadedProducts,
  });

  @override
  State<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  late String _activeCatId;
  List<Category> _categories = [];
  List<Product> _products = [];
  bool _loading = false;
  String _sortBy = 'relevance'; // relevance | low_high | high_low | discount

  @override
  void initState() {
    super.initState();
    _activeCatId = widget.initialCategoryId;
    _categories = widget.preloadedCategories ?? ApiService.cachedCategories;
    _products = widget.preloadedProducts ?? ApiService.cachedProducts;
    if (_categories.isEmpty || _products.isEmpty) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    final storeId = context.read<CartProvider>().selectedStoreId;
    try {
      final results = await Future.wait([
        ApiService.getCategories(),
        ApiService.getProducts(storeId: storeId),
      ]);
      if (mounted) {
        setState(() {
          _categories = results[0] as List<Category>;
          _products = results[1] as List<Product>;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Product> _getFilteredAndSortedProducts() {
    final activeCat = _categories.cast<Category?>().firstWhere(
      (c) => c?.id == _activeCatId,
      orElse: () => null,
    );

    List<Product> list = _products.where((p) {
      if (_activeCatId == 'ALL') return true;
      if (p.categoryId == _activeCatId) return true;
      if (activeCat != null) {
        final cn = activeCat.name.toLowerCase();
        final pn = p.categoryName.toLowerCase();
        return pn == cn || pn.contains(cn) || cn.contains(pn);
      }
      return false;
    }).toList();

    switch (_sortBy) {
      case 'low_high':
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'high_low':
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'discount':
        double disc(Product p) => p.mrp > p.price ? ((p.mrp - p.price) / p.mrp) : 0;
        list.sort((a, b) => disc(b).compareTo(disc(a)));
        break;
      default:
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final langCode = cart.languageCode;
    final activeCat = _categories.cast<Category?>().firstWhere(
      (c) => c?.id == _activeCatId,
      orElse: () => null,
    );
    final filtered = _getFilteredAndSortedProducts();

    return Scaffold(
      backgroundColor: Colors.white,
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
            Text(
              activeCat?.displayName(langCode) ?? context.tr('categories'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
            ),
            Text(
              '${filtered.length} ${context.tr('items_label')} • 8 mins',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const Divider(height: 1, color: Color(0xFFEEEEEE)),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: AppTheme.strongSaffron))
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Blinkit Vertical Category Rail
                          Container(
                            width: 82,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              border: Border(right: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
                            ),
                            child: ListView.builder(
                              padding: const EdgeInsets.only(top: 8, bottom: 100),
                              itemCount: _categories.length,
                              itemBuilder: (ctx, idx) {
                                final cat = _categories[idx];
                                final selected = cat.id == _activeCatId;
                                return GestureDetector(
                                  onTap: () => setState(() => _activeCatId = cat.id),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                    decoration: BoxDecoration(
                                      color: selected ? const Color(0xFFFFF7ED) : Colors.white,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            children: [
                                              Container(
                                                width: 48,
                                                height: 48,
                                                decoration: BoxDecoration(
                                                  color: selected ? Colors.white : const Color(0xFFEAF6F8),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: selected ? AppTheme.strongSaffron : Colors.transparent,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                padding: const EdgeInsets.all(4),
                                                child: ClipRRect(
                                                  borderRadius: BorderRadius.circular(8),
                                                  child: cat.image.isNotEmpty
                                                      ? AppImage(
                                                          imageUrl: cat.image,
                                                          width: 44,
                                                          height: 44,
                                                          fit: BoxFit.cover,
                                                          errorWidget: Center(child: Text(cat.icon, style: const TextStyle(fontSize: 20))),
                                                        )
                                                      : Center(child: Text(cat.icon, style: const TextStyle(fontSize: 20))),
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                cat.displayName(langCode),
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                                                  color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
                                                  height: 1.15,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 180),
                                          width: 4,
                                          height: selected ? 44 : 0,
                                          decoration: const BoxDecoration(
                                            color: AppTheme.strongSaffron,
                                            borderRadius: BorderRadius.horizontal(left: Radius.circular(4)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          // Right Blinkit Product Grid + Sort Filter Strip
                          Expanded(
                            child: Container(
                              color: const Color(0xFFF7F8FA),
                              child: Column(
                                children: [
                                  // Sort Chips Bar
                                  Container(
                                    height: 44,
                                    color: Colors.white,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                      children: [
                                        _buildSortChip('relevance', 'Relevance'),
                                        _buildSortChip('low_high', 'Price: Low → High'),
                                        _buildSortChip('high_low', 'Price: High → Low'),
                                        _buildSortChip('discount', 'Top Offers %'),
                                      ],
                                    ),
                                  ),
                                  const Divider(height: 1, color: Color(0xFFEEEEEE)),
                                  Expanded(
                                    child: filtered.isEmpty
                                        ? Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Text(
                                                context.tr('not_available'),
                                                style: const TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                          )
                                        : GridView.builder(
                                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 100),
                                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: 2,
                                              childAspectRatio: 0.56,
                                              crossAxisSpacing: 8,
                                              mainAxisSpacing: 8,
                                            ),
                                            itemCount: filtered.length,
                                            itemBuilder: (ctx, i) => _BlinkitCompactProductCard(product: filtered[i]),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),

          // Floating Blinkit Cart Capsule
          if (cart.totalItems > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: BlinkitFloatingCartPill(
                onTap: () {
                  Navigator.pop(context);
                  cart.goToCart();
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSortChip(String key, String label) {
    final selected = _sortBy == key;
    return GestureDetector(
      onTap: () => setState(() => _sortBy = key),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? AppTheme.saffronSoft : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppTheme.strongSaffron : const Color(0xFFE2E8F0),
            width: selected ? 1.4 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppTheme.primaryDark : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _BlinkitCompactProductCard extends StatelessWidget {
  final Product product;
  const _BlinkitCompactProductCard({required this.product});

  void _showQuickDetails(BuildContext context) {
    final langCode = context.read<CartProvider>().languageCode;
    final priceStr = '₹${product.price.truncateToDouble() == product.price ? product.price.toInt() : product.price.toStringAsFixed(0)}';
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.bolt_rounded, size: 14, color: Color(0xFF0C831F)),
                      SizedBox(width: 4),
                      Text('8 MINS DELIVERY', style: TextStyle(color: Color(0xFF0C831F), fontWeight: FontWeight.w900, fontSize: 11)),
                    ],
                  ),
                ),
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AppImage(imageUrl: product.image, width: 200, height: 200, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 14),
            Text(product.displayUnit(langCode), style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(product.displayName(langCode), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(priceStr, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.textPrimary)),
                    if (product.mrp > product.price) ...[
                      const SizedBox(width: 8),
                      Text(
                        'MRP ₹${product.mrp.toInt()}',
                        style: const TextStyle(decoration: TextDecoration.lineThrough, color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
                ElevatedButton(
                  onPressed: product.stock <= 0
                      ? null
                      : () {
                          context.read<CartProvider>().add(product);
                          Navigator.pop(ctx);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0C831F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    product.stock <= 0 ? ctx.tr('out_of_stock') : 'ADD TO CART',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final langCode = cart.languageCode;
    final inCart = cart.items.where((i) => i.product.id == product.id).fold(0, (s, i) => s + i.quantity);
    final discountPct = product.mrp > product.price
        ? (((product.mrp - product.price) / product.mrp) * 100).round()
        : 0;
    final priceStr = '₹${product.price.truncateToDouble() == product.price ? product.price.toInt() : product.price.toStringAsFixed(0)}';

    return GestureDetector(
      onTap: () => _showQuickDetails(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: AppImage(
                      imageUrl: product.image,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                if (discountPct > 0)
                  Positioned(
                    top: 0,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: const BoxDecoration(
                        color: Color(0xFF2563EB),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(5)),
                      ),
                      child: Text(
                        '$discountPct%\nOFF',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900, height: 1.05),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // 8 MINS timer tag (Blinkit signature)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 10, color: AppTheme.textPrimary),
                SizedBox(width: 2),
                Text('8 MINS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            product.displayName(langCode),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.18),
          ),
          const SizedBox(height: 2),
          Text(
            product.displayUnit(langCode),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(priceStr, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppTheme.textPrimary)),
                    if (product.mrp > product.price)
                      Text(
                        '₹${product.mrp.toInt()}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.textSecondary,
                          decoration: TextDecoration.lineThrough,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (product.stock <= 0)
                Text(
                  context.tr('out_of_stock'),
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.discountCoral),
                )
              else if (inCart > 0)
                Container(
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C831F),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => cart.remove(product),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Icon(Icons.remove, size: 13, color: Colors.white),
                        ),
                      ),
                      Text('$inCart', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                      GestureDetector(
                        onTap: () {
                          if (inCart >= product.stock) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Max available stock (${product.stock}) reached'), duration: const Duration(seconds: 1)),
                            );
                            return;
                          }
                          cart.add(product);
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Icon(Icons.add, size: 13, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                )
              else
                GestureDetector(
                  onTap: () => cart.add(product),
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7FFF9),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: const Color(0xFF0C831F), width: 1.2),
                    ),
                    child: const Text(
                      'ADD',
                      style: TextStyle(color: Color(0xFF0C831F), fontWeight: FontWeight.w900, fontSize: 11.5),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
