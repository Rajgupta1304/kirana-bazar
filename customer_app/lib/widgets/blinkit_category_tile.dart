import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../cart_provider.dart';
import '../theme.dart';
import 'app_image.dart';

/// Blinkit-style Rounded-Square Category Tile (4-column grid card matching Blinkit app).
class BlinkitCategoryTile extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;
  final bool isSelected;

  const BlinkitCategoryTile({
    super.key,
    required this.category,
    required this.onTap,
    this.isSelected = false,
  });

  static const List<Color> _pastelTints = [
    Color(0xFFE8F6F8), // Blinkit soft ice-aqua
    Color(0xFFEAF5FF), // Soft sky tint
    Color(0xFFEDF7EE), // Soft fresh mint
    Color(0xFFFFF4E6), // Soft warm peach
    Color(0xFFF3F0FF), // Soft lavender
    Color(0xFFFEF6E7), // Soft buttercream
  ];

  Color _resolveTint() {
    return _pastelTints[category.id.hashCode.abs() % _pastelTints.length];
  }

  @override
  Widget build(BuildContext context) {
    final langCode = context.watch<CartProvider>().languageCode;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _resolveTint(),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.strongSaffron
                      : Colors.black.withOpacity(0.04),
                  width: isSelected ? 2.0 : 1.0,
                ),
              ),
              padding: const EdgeInsets.all(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: category.image.isNotEmpty
                    ? AppImage(
                        imageUrl: category.image,
                        width: 84,
                        height: 84,
                        fit: BoxFit.cover,
                        errorWidget: Center(
                          child: Text(category.icon, style: const TextStyle(fontSize: 30)),
                        ),
                      )
                    : Center(
                        child: Text(category.icon, style: const TextStyle(fontSize: 30)),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              category.displayName(langCode),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                color: isSelected ? AppTheme.strongSaffron : AppTheme.textPrimary,
                height: 1.16,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Blinkit-style Rounded-Square "All Categories" / "View All" Tile for the 8th slot on Home.
class BlinkitMoreCategoriesTile extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const BlinkitMoreCategoriesTile({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1E0),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.saffronBorder),
              ),
              child: const Center(
                child: Icon(
                  Icons.grid_view_rounded,
                  color: AppTheme.strongSaffron,
                  size: 30,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                height: 1.16,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
