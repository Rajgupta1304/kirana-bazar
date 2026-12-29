import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../cart_provider.dart';
import '../app_localizations.dart';
import '../location_service.dart';
import '../search_engine.dart';
import '../widgets/app_image.dart';
import '../widgets/wallet_sheet.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Product> products = [];
  List<Category> categories = [];
  List<BannerItem> banners = [];
  List<StoreBranch> stores = [];
  bool isLoading = true;
  String searchQuery = '';
  int _lastTab = 0;
  int _lastHomeResetVersion = 0;
  String _lastSelectedCat = 'ALL';
  String _lastStoreId = 'store_1';
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  // Active Banner Auto-Slide Controller & Timer
  final PageController _bannerPageController = PageController();
  int _currentBannerIndex = 0;
  Timer? _bannerSliderTimer;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  void _setupBannerSlider() {
    _bannerSliderTimer?.cancel();
    if (banners.length <= 1) return;
    _bannerSliderTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_bannerPageController.hasClients || banners.isEmpty) return;
      final nextIndex = (_currentBannerIndex + 1) % banners.length;
      _bannerPageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cart = context.watch<CartProvider>();
    final currentTab = cart.selectedTabIndex;
    final currentCat = cart.selectedCategory;
    final currentStoreId = cart.selectedStoreId;

    final currentHomeResetVersion = cart.homeResetVersion;

    if (currentStoreId != _lastStoreId) {
      _lastStoreId = currentStoreId;
      Future.microtask(() {
        if (mounted) loadData();
      });
    }

    // When user taps Home tab (Blinkit-style reset) or switches category, reset search and scroll to top
    final homeResetTriggered = currentHomeResetVersion != _lastHomeResetVersion;
    if (homeResetTriggered) {
      _lastHomeResetVersion = currentHomeResetVersion;
      if (_searchController.text.isNotEmpty || searchQuery.isNotEmpty) {
        _searchController.clear();
        searchQuery = '';
      }
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      if (products.isEmpty && !isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && products.isEmpty && !isLoading) {
            loadData();
          }
        });
      }
    } else if (currentTab == 0 && (_lastTab != 0 || currentCat != _lastSelectedCat)) {
      if (_searchController.text.isNotEmpty) {
        _searchController.clear();
        searchQuery = '';
      }
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      if (products.isEmpty && !isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && products.isEmpty && !isLoading) {
            loadData();
          }
        });
      }
    }
    _lastTab = currentTab;
    _lastSelectedCat = currentCat;
  }

  Future<void> loadData() async {
    final cart = context.read<CartProvider>();
    final storeId = cart.selectedStoreId;

    // Fast Startup: Pre-populate from in-memory cache immediately if available
    final cachedProds = ApiService.cachedProducts;
    final cachedCats = ApiService.cachedCategories;
    final cachedBns = ApiService.cachedBanners;

    if (cachedProds.isNotEmpty && products.isEmpty) {
      products = cachedProds;
    }
    if (cachedCats.isNotEmpty && categories.isEmpty) {
      categories = cachedCats;
    }
    if (cachedBns != null && cachedBns.isNotEmpty && banners.isEmpty) {
      banners = cachedBns;
    }

    final hasContent = products.isNotEmpty || categories.isNotEmpty;
    if (!hasContent) {
      setState(() => isLoading = true);
    }

    try {
      final results = await Future.wait([
        ApiService.getProducts(storeId: storeId),
        ApiService.getCategories(),
        ApiService.getBanners(),
        ApiService.getStores(),
      ]);

      final prods = results[0] as List<Product>;
      final cats = results[1] as List<Category>;
      final bns = results[2] as List<BannerItem>;
      final strs = results[3] as List<StoreBranch>;

      if (mounted) {
        cart.setCategories(cats);
        setState(() {
          // Display actual live products from backend for this location/branch
          products = prods;
          categories = cats;
          banners = bns;
          stores = strs;
          isLoading = false;
        });
        _setupBannerSlider();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _bannerSliderTimer?.cancel();
    _bannerPageController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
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
                    Icon(Icons.location_on, color: AppTheme.strongSaffron, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'Select Delivery Location',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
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
                  color: isSelected ? AppTheme.saffronSoft : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppTheme.strongSaffron : Colors.grey.shade200,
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
                      color: isSelected ? AppTheme.strongSaffron.withOpacity(0.14) : Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      addr.toLowerCase().contains('office') || addr.toLowerCase().contains('park') || addr.toLowerCase().contains('work')
                          ? Icons.business
                          : Icons.home,
                      color: isSelected ? AppTheme.strongSaffron : Colors.grey.shade700,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    addr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? AppTheme.primaryDark : AppTheme.textPrimary,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle, color: AppTheme.strongSaffron, size: 22)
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
                icon: const Icon(Icons.add_location_alt_outlined, color: AppTheme.strongSaffron),
                label: const Text(
                  '+ Add or Edit Address',
                  style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryDark, fontSize: 14),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.strongSaffron, width: 1.5),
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
                  hintText: 'e.g. Flat 102, Sector 14, Main Market',
                  prefixIcon: const Icon(Icons.location_on_outlined, color: AppTheme.accent),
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
                    if (!cart.isGuest && cart.currentUser != null) {
                      await ApiService.updateUser(cart.currentUser!.id, address: text);
                    }
                    if (!mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Delivery address saved!'),
                        backgroundColor: AppTheme.accent,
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
  IconData _resolveCategoryIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('grocer') || lower.contains('atta') || lower.contains('dal') || lower.contains('rice')) {
      return Icons.storefront_outlined;
    }
    if (lower.contains('dairy') || lower.contains('milk') || lower.contains('bread') || lower.contains('butter')) {
      return Icons.breakfast_dining_outlined;
    }
    if (lower.contains('vegetable') || lower.contains('fruit')) {
      return Icons.eco_outlined;
    }
    if (lower.contains('snack') || lower.contains('munch') || lower.contains('biscuit') || lower.contains('chip')) {
      return Icons.cookie_outlined;
    }
    if (lower.contains('drink') || lower.contains('beverage') || lower.contains('juice') || lower.contains('soda')) {
      return Icons.local_drink_outlined;
    }
    if (lower.contains('instant') || lower.contains('noodle') || lower.contains('pasta')) {
      return Icons.ramen_dining_outlined;
    }
    if (lower.contains('tea') || lower.contains('coffee')) {
      return Icons.coffee_outlined;
    }
    if (lower.contains('oil') || lower.contains('ghee')) {
      return Icons.oil_barrel_outlined;
    }
    if (lower.contains('bakery') || lower.contains('cake') || lower.contains('chocolat')) {
      return Icons.cake_outlined;
    }
    if (lower.contains('dry fruit') || lower.contains('nut')) {
      return Icons.lunch_dining_outlined;
    }
    if (lower.contains('pharmacy') || lower.contains('wellness') || lower.contains('health')) {
      return Icons.medical_services_outlined;
    }
    if (lower.contains('beauty') || lower.contains('personal') || lower.contains('skin')) {
      return Icons.face_retouching_natural_outlined;
    }
    if (lower.contains('ice cream') || lower.contains('dessert')) {
      return Icons.icecream_outlined;
    }
    if (lower.contains('paan')) {
      return Icons.spa_outlined;
    }
    return Icons.shopping_bag_outlined;
  }

  void _openVoiceSearchModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _VoiceSearchBottomSheet(
        onSearchSelected: (term) {
          _searchController.text = term;
          setState(() => searchQuery = term);
          context.read<CartProvider>().setHomeSearchQuery(term);
        },
      ),
    );
  }

  Future<void> _openImageSearchModal(BuildContext context) async {
    final picker = ImagePicker();
    final labelCtrl = TextEditingController();
    Uint8List? pickedImageBytes;
    bool isScanning = false;
    String? scanMessage;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          void runVisualQuery(String rawLabel) {
            final finalQuery = rawLabel.trim();
            if (finalQuery.isEmpty) return;

            final cart = context.read<CartProvider>();
            Navigator.pop(ctx);
            setState(() {
              searchQuery = finalQuery;
              _searchController.text = finalQuery;
            });
            cart.setHomeSearchQuery(finalQuery);

            final bundle = GrocerySearchEngine.search(finalQuery, products);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  bundle.hasExactMatches
                      ? 'Found ${bundle.exactMatches.length} matching item(s) for "$finalQuery"'
                      : '"$finalQuery" is not available — showing similar products',
                ),
                backgroundColor: bundle.hasExactMatches ? AppTheme.accent : AppTheme.strongSaffron,
              ),
            );
          }

          Future<void> handleImagePick(ImageSource source) async {
            try {
              final XFile? file = await picker.pickImage(source: source, maxWidth: 1024, imageQuality: 85);
              if (file == null) return;

              final bytes = await file.readAsBytes();
              setModalState(() {
                pickedImageBytes = bytes;
                isScanning = true;
                scanMessage = 'Reading product packaging...';
              });

              String detectedName = '';

              // 1. Run real on-device Google ML Kit OCR to read brand/product name from the photo
              if (!kIsWeb && file.path.isNotEmpty) {
                TextRecognizer? recognizer;
                try {
                  recognizer = TextRecognizer(script: TextRecognitionScript.latin);
                  final inputImage = InputImage.fromFilePath(file.path);
                  final recognizedText = await recognizer.processImage(inputImage);
                  if (recognizedText.text.trim().isNotEmpty) {
                    detectedName = GrocerySearchEngine.extractProductNameFromOcr(
                      recognizedText.text,
                      products,
                    );
                  }
                } catch (_) {
                  // Fallback gracefully if OCR fails on a device
                } finally {
                  await recognizer?.close();
                }
              }

              // 2. Only fall back to filename if it is NOT a generic camera/picker/UUID filename
              if (detectedName.isEmpty) {
                detectedName = GrocerySearchEngine.cleanInput(file.name);
              }

              if (!ctx.mounted) return;

              if (detectedName.isNotEmpty) {
                setModalState(() => isScanning = false);
                runVisualQuery(detectedName);
              } else {
                setModalState(() {
                  isScanning = false;
                  scanMessage = 'Photo uploaded! No readable brand text detected — type the product name or tap a quick sample below.';
                });
              }
            } catch (_) {
              if (ctx.mounted) {
                setModalState(() {
                  isScanning = false;
                  scanMessage = 'Could not read image. Please type the product name below.';
                });
              }
            }
          }

          return Container(
            padding: EdgeInsets.only(
              top: 20,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: AppTheme.saffronSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt, color: AppTheme.strongSaffron, size: 24),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Visual Product Search',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Take a photo or upload packaging — we read the product label automatically!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                if (pickedImageBytes != null) ...[
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(pickedImageBytes!, width: 64, height: 64, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: isScanning
                            ? const Row(
                                children: [
                                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: AppTheme.strongSaffron)),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Scanning packaging text...',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                scanMessage ?? 'Type the item name below to search.',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryDark),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: labelCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: runVisualQuery,
                        decoration: const InputDecoration(
                          hintText: 'Product name (e.g. Maggi, Dudh, Atta...)',
                          prefixIcon: Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: isScanning ? null : () => runVisualQuery(labelCtrl.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.strongSaffron,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Find', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isScanning ? null : () => handleImagePick(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera, color: Colors.white, size: 18),
                        label: const Text('Take Photo', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.strongSaffron,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isScanning ? null : () => handleImagePick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library, color: AppTheme.strongSaffron, size: 18),
                        label: const Text('Upload Photo', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryDark)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.strongSaffron, width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'QUICK VISUAL SAMPLES:',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textSecondary, letterSpacing: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'Maggi 🍜',
                    'Milk 🥛',
                    'Atta 🌾',
                    'Oil 🛢️',
                    'Tea ☕',
                    'Chips 🍿',
                    'Biscuits 🍪',
                    'Rice 🍚',
                  ].map((sample) {
                    final cleanName = sample.split(' ').first;
                    return ActionChip(
                      backgroundColor: AppTheme.saffronSoft,
                      side: const BorderSide(color: AppTheme.saffronBorder),
                      label: Text(sample, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppTheme.textPrimary)),
                      onPressed: () => runVisualQuery(cleanName),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBannerCarousel() {
    if (banners.isEmpty) return const SizedBox.shrink();
    final bannerWidth = MediaQuery.of(context).size.width - 28;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(
        children: [
          SizedBox(
            height: 186,
            child: PageView.builder(
              controller: _bannerPageController,
              onPageChanged: (idx) => setState(() => _currentBannerIndex = idx),
              itemCount: banners.length,
              itemBuilder: (context, index) {
                final b = banners[index];
                final isCustomUploadedBanner =
                    b.image.contains('/api/banners/') || b.image.startsWith('data:image/');
                return GestureDetector(
                  onTap: () {
                    final targetVal = b.targetValue.trim();
                    if (targetVal.isEmpty) return;
                    if (b.targetType.toUpperCase() == 'CATEGORY') {
                      setState(() {
                        searchQuery = '';
                        _searchController.clear();
                      });
                      context.read<CartProvider>().setSelectedCategory(targetVal);
                    } else if (b.targetType.toUpperCase() == 'SEARCH') {
                      setState(() {
                        searchQuery = targetVal;
                        _searchController.text = targetVal;
                      });
                      context.read<CartProvider>().setHomeSearchQuery(targetVal);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.saffronBorder.withOpacity(0.5), width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.strongSaffron.withOpacity(0.14),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(
                            imageUrl: b.image,
                            fit: BoxFit.cover,
                            width: bannerWidth,
                            height: 186,
                            errorWidget: Container(
                              decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
                              child: const Icon(Icons.campaign, color: Colors.white, size: 44),
                            ),
                          ),
                          // Only draw dark text overlay on stock photos; keep uploaded custom ad banners 100% clean & unobstructed
                          if (!isCustomUploadedBanner) ...[
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.black.withOpacity(0.72),
                                    Colors.black.withOpacity(0.18),
                                    Colors.transparent,
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    b.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (b.subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      b.subtitle,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: AppTheme.strongSaffron,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Order Now',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        SizedBox(width: 4),
                                        Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 15),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (banners.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: banners.asMap().entries.map((entry) {
                final isSelected = entry.key == _currentBannerIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: isSelected ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.strongSaffron : AppTheme.saffronBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final selectedCategory = cart.selectedCategory;
    final displayCategories = cart.categories.isNotEmpty ? cart.categories : categories;

    var filteredProducts = products;
    List<Product> similarProducts = const [];
    final isSearching = searchQuery.trim().isNotEmpty;

    if (isSearching) {
      final bundle = GrocerySearchEngine.search(searchQuery, products);
      filteredProducts = bundle.exactMatches;
      similarProducts = bundle.similarProducts;
    } else if (selectedCategory != 'ALL') {
      filteredProducts = filteredProducts.where((p) {
        if (p.categoryId == selectedCategory) return true;
        final catObj = categories.cast<Category?>().firstWhere(
          (c) => c?.id == selectedCategory,
          orElse: () => null,
        );
        if (catObj != null) {
          final catName = catObj.name.toLowerCase();
          final prodCatName = p.categoryName.toLowerCase();
          return prodCatName == catName ||
                 prodCatName.contains(catName) ||
                 catName.contains(prodCatName);
        }
        return false;
      }).toList();
    }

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
                    blurRadius: 16,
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
                        Text(
                          context.tr('extra_charges'),
                          style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w500),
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
        child: isLoading 
            ? const Center(child: CircularProgressIndicator(color: AppTheme.strongSaffron))
            : RefreshIndicator(
                color: AppTheme.strongSaffron,
                onRefresh: loadData,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    // AllBlink-style Warm Cream Header with Pure White Search Bar
                    SliverToBoxAdapter(
                      child: Container(
                        color: AppTheme.background,
                        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Row: Pin + Deliver to / Address + Wallet + Profile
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
                                              Text(
                                                context.tr('deliver_to'),
                                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                                              ),
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'Home - ${cart.activeAddress}',
                                                      style: const TextStyle(
                                                        fontSize: 14.5,
                                                        fontWeight: FontWeight.w800,
                                                        color: AppTheme.textPrimary,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textPrimary, size: 19),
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
                                Row(
                                  children: [
                                    // 1-Tap Language Switcher Pill (EN / हिं / भो / मरा / বাং)
                                    GestureDetector(
                                      onTap: () => showLanguagePickerSheet(context),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(18),
                                          border: Border.all(color: AppTheme.saffronBorder),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.translate_rounded, size: 14, color: AppTheme.strongSaffron),
                                            const SizedBox(width: 3),
                                            Text(
                                              AppLocalizations.getOption(cart.languageCode).shortBadge,
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: AppTheme.primaryDark),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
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
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () => cart.goToProfile(),
                                      child: Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: AppTheme.saffronSoft,
                                          shape: BoxShape.circle,
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: cart.currentUser != null && cart.currentUser!.profileImage.isNotEmpty
                                            ? AppImage(
                                                imageUrl: cart.currentUser!.profileImage,
                                                width: 34,
                                                height: 34,
                                                fit: BoxFit.cover,
                                                errorWidget: const Icon(Icons.person_outline_rounded, color: AppTheme.textPrimary, size: 20),
                                              )
                                            : const Icon(Icons.person_outline_rounded, color: AppTheme.textPrimary, size: 20),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Clean AllBlink Search Bar (Pure White Card on Warm Cream Background)
                            Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.saffronBorder.withOpacity(0.75)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.035),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(left: 14, right: 8),
                                    child: Icon(Icons.search_rounded, color: AppTheme.strongSaffron, size: 22),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _searchController,
                                      onChanged: (val) {
                                        setState(() => searchQuery = val);
                                        cart.setHomeSearchQuery(val);
                                      },
                                      style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w600),
                                      decoration: InputDecoration(
                                        hintText: context.tr('search_hint'),
                                        hintStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 14, fontWeight: FontWeight.w500),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                      ),
                                    ),
                                  ),
                                  if (searchQuery.isNotEmpty)
                                    IconButton(
                                      icon: const Icon(Icons.close, color: AppTheme.textSecondary, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => searchQuery = '');
                                        cart.setHomeSearchQuery('');
                                      },
                                    ),
                                  IconButton(
                                    icon: const Icon(Icons.mic_none_rounded, color: AppTheme.textSecondary, size: 20),
                                    tooltip: 'Voice Search',
                                    onPressed: () => _openVoiceSearchModal(context),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.camera_alt_outlined, color: AppTheme.textSecondary, size: 19),
                                    tooltip: 'Photo / Visual Search',
                                    onPressed: () => _openImageSearchModal(context),
                                  ),
                                ],
                              ),
                            ),

                            // Category filter pills (shown when a category is active or searching)
                            if (selectedCategory != 'ALL' || searchQuery.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 36,
                                child: Builder(
                                  builder: (context) {
                                    final displayCategories = cart.categories.isNotEmpty ? cart.categories : categories;
                                    return ListView(
                                      scrollDirection: Axis.horizontal,
                                      children: [
                                        _HeaderCircleCategoryItem(
                                          icon: Icons.shopping_bag_outlined,
                                          label: context.tr('all'),
                                          isSelected: selectedCategory == 'ALL',
                                          onTap: () {
                                            _searchController.clear();
                                            setState(() => searchQuery = '');
                                            cart.setSelectedCategory('ALL');
                                          },
                                        ),
                                        ...displayCategories.map((cat) {
                                          return _HeaderCircleCategoryItem(
                                            icon: _resolveCategoryIcon(cat.name),
                                            label: cat.displayName(cart.languageCode),
                                            isSelected: selectedCategory == cat.id,
                                            onTap: () {
                                              _searchController.clear();
                                              setState(() => searchQuery = '');
                                              cart.setSelectedCategory(cat.id);
                                            },
                                          );
                                        }),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // AllBlink-style Promo Banner + Shop by Category Section + 4x2 Circular Grid
                    if (selectedCategory == 'ALL' && searchQuery.trim().isEmpty) ...[
                      SliverToBoxAdapter(
                        child: _buildBannerCarousel(),
                      ),

                      if (displayCategories.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  context.tr('shop_by_category'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.textPrimary,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => cart.goToCategories(),
                                  child: Row(
                                    children: [
                                      Text(
                                        context.tr('view_all'),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.strongSaffron,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      const Icon(Icons.arrow_forward_rounded, size: 15, color: AppTheme.strongSaffron),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // 4-Column Circular Category Grid with Enhanced Readability (2-line crisp labels)
                      if (displayCategories.isNotEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                          sliver: SliverGrid(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              childAspectRatio: 0.72,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 12,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final showMore = displayCategories.length > 7 && index == 7;
                                if (showMore) {
                                  return GestureDetector(
                                    onTap: () => cart.goToCategories(),
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: AppTheme.saffronBorder.withOpacity(0.75), width: 1.2),
                                            boxShadow: [
                                              BoxShadow(color: AppTheme.strongSaffron.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 3)),
                                            ],
                                          ),
                                          child: const Icon(Icons.grid_view_rounded, color: AppTheme.strongSaffron, size: 26),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          context.tr('all_categories'),
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, height: 1.18),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                final cat = displayCategories[index];
                                return GestureDetector(
                                  onTap: () => cart.setSelectedCategory(cat.id),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 64,
                                        height: 64,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: AppTheme.saffronBorder.withOpacity(0.75), width: 1.2),
                                          boxShadow: [
                                            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 3)),
                                          ],
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        padding: const EdgeInsets.all(5),
                                        child: ClipOval(
                                          child: cat.image.isNotEmpty
                                              ? AppImage(
                                                  imageUrl: cat.image,
                                                  width: 56,
                                                  height: 56,
                                                  fit: BoxFit.cover,
                                                  errorWidget: Icon(_resolveCategoryIcon(cat.name), color: AppTheme.strongSaffron, size: 28),
                                                )
                                              : Icon(_resolveCategoryIcon(cat.name), color: AppTheme.strongSaffron, size: 28),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        cat.displayName(cart.languageCode),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, height: 1.18),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              childCount: displayCategories.length > 7 ? 8 : displayCategories.length,
                            ),
                          ),
                        ),
                    ],

                    // Category Banner / Search Header
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      searchQuery.trim().isNotEmpty
                                          ? context.tr('search_results')
                                          : (selectedCategory != 'ALL'
                                              ? (categories.cast<Category?>().firstWhere((c) => c?.id == selectedCategory, orElse: () => null)?.displayName(cart.languageCode) ?? context.tr('categories'))
                                              : context.tr('best_deals')),
                                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.textPrimary, letterSpacing: -0.3),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (selectedCategory != 'ALL' || searchQuery.trim().isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        setState(() => searchQuery = '');
                                        cart.setSelectedCategory('ALL');
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.red.shade200),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('Clear Filter', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red)),
                                            SizedBox(width: 3),
                                            Icon(Icons.close, size: 12, color: Colors.red),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.saffronBorder),
                              ),
                              child: Text(
                                '${filteredProducts.length} ${context.tr('items_label')}',
                                style: const TextStyle(color: AppTheme.primaryDark, fontWeight: FontWeight.w800, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Product Grid or Unavailable Notice
                    if (filteredProducts.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.59,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _ProductCard(product: filteredProducts[index]),
                            childCount: filteredProducts.length,
                          ),
                        ),
                      )
                    else
                      SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.saffronBorder),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(color: AppTheme.saffronSoft, shape: BoxShape.circle),
                                child: const Icon(Icons.search_off_rounded, size: 34, color: AppTheme.strongSaffron),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isSearching
                                    ? '"${searchQuery.trim()}" ${context.tr('not_available')}'
                                    : context.tr('not_available'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isSearching
                                    ? 'We currently don\'t have "${searchQuery.trim()}" in stock. Check out similar products below!'
                                    : 'No items found in this category.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () {
                                  _searchController.clear();
                                  cart.resetHomeFilters();
                                  setState(() => searchQuery = '');
                                },
                                icon: const Icon(Icons.refresh, size: 15, color: AppTheme.strongSaffron),
                                label: Text(context.tr('show_all_products'), style: const TextStyle(color: AppTheme.primaryDark, fontWeight: FontWeight.w800)),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppTheme.strongSaffron),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Blinkit-style "Similar Products You May Like" Section when searching (brand or unavailable item)
                    if (isSearching && similarProducts.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.auto_awesome_rounded, size: 18, color: AppTheme.strongSaffron),
                                  const SizedBox(width: 6),
                                  Text(
                                    context.tr('similar_products'),
                                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                                  ),
                                ],
                              ),
                              Text(
                                '${similarProducts.length} ${context.tr('suggestions')}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.59,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 14,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _ProductCard(product: similarProducts[index]),
                            childCount: similarProducts.length,
                          ),
                        ),
                      ),
                    ],
                    SliverToBoxAdapter(child: SizedBox(height: cart.totalItems > 0 ? 120 : 60)),
                  ],
                ),
              ),
      ),
    );
  }
}

class _HeaderCircleCategoryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _HeaderCircleCategoryItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.strongSaffron : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.strongSaffron : AppTheme.border,
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.strongSaffron.withOpacity(0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : AppTheme.primaryDark,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                color: isSelected ? Colors.white : AppTheme.textPrimary,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrequentCard extends StatelessWidget {
  final String label;
  final String extraCount;
  final String img1;
  final String img2;
  final Color bgColor;
  final VoidCallback onTap;

  const _FrequentCard({
    required this.label,
    required this.extraCount,
    required this.img1,
    required this.img2,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 120,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withOpacity(0.04)),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row of 2 Thumbnails
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AppImage(
                          imageUrl: img1,
                          fit: BoxFit.cover,
                          errorWidget: const Icon(Icons.store, size: 20, color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AppImage(
                          imageUrl: img2,
                          fit: BoxFit.cover,
                          errorWidget: const Icon(Icons.store, size: 20, color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            // Count pill (e.g. +18 more)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                extraCount,
                style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: AppTheme.primaryDark),
              ),
            ),
            const SizedBox(height: 3),
            // Card Title
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Interactive3DViewer extends StatefulWidget {
  final Product product;
  const _Interactive3DViewer({required this.product});

  @override
  State<_Interactive3DViewer> createState() => _Interactive3DViewerState();
}

class _Interactive3DViewerState extends State<_Interactive3DViewer> with SingleTickerProviderStateMixin {
  double _rotX = 0.0;
  double _rotY = 0.0;
  bool _autoSpin = false;
  AnimationController? _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(vsync: this, duration: const Duration(seconds: 8))
      ..addListener(() {
        if (_autoSpin && mounted) {
          setState(() {
            _rotY = _spinController!.value * 2 * 3.1415926535;
          });
        }
      });
  }

  @override
  void dispose() {
    _spinController?.dispose();
    super.dispose();
  }

  void _toggleAutoSpin() {
    setState(() {
      _autoSpin = !_autoSpin;
      if (_autoSpin) {
        _spinController?.repeat();
      } else {
        _spinController?.stop();
      }
    });
  }

  void _resetRotation() {
    setState(() {
      _autoSpin = false;
      _spinController?.stop();
      _rotX = 0.0;
      _rotY = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onPanUpdate: (details) {
            if (_autoSpin) {
              setState(() => _autoSpin = false);
              _spinController?.stop();
            }
            setState(() {
              _rotY += details.delta.dx * 0.015;
              _rotX -= details.delta.dy * 0.015;
              if (_rotX > 0.6) _rotX = 0.6;
              if (_rotX < -0.6) _rotX = -0.6;
            });
          },
          child: Container(
            height: 240,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF7C3AED).withOpacity(0.12),
                  const Color(0xFF0F172A).withOpacity(0.02),
                  Colors.transparent,
                ],
                radius: 0.85,
              ),
            ),
            child: Transform(
              alignment: FractionalOffset.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0016)
                ..rotateX(_rotX)
                ..rotateY(_rotY),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withOpacity(0.35),
                      blurRadius: 28,
                      spreadRadius: 2,
                      offset: Offset(-_rotY * 12, 12 + _rotX * 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: AppImage(
                    imageUrl: widget.product.image,
                    width: 200,
                    height: 200,
                    fit: BoxFit.contain,
                    errorWidget: Container(
                      width: 200,
                      height: 200,
                      color: Colors.grey.shade100,
                      child: const Icon(Icons.image, size: 64, color: Colors.grey),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(Icons.touch_app_outlined, size: 13, color: Color(0xFF64748B)),
                  SizedBox(width: 4),
                  Text('Drag to rotate in 3D', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _toggleAutoSpin,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                backgroundColor: _autoSpin ? const Color(0xFFEDE9FE) : const Color(0xFFF1F5F9),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              icon: Icon(
                _autoSpin ? Icons.pause_circle : Icons.play_circle_outline,
                size: 15,
                color: _autoSpin ? const Color(0xFF7C3AED) : const Color(0xFF475569),
              ),
              label: Text(
                _autoSpin ? 'Spinning' : 'Auto-Spin',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _autoSpin ? const Color(0xFF7C3AED) : const Color(0xFF475569),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.restart_alt, size: 18, color: Color(0xFF64748B)),
              tooltip: 'Reset View',
              onPressed: _resetRotation,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }
}

void _showProductDetailsModal(BuildContext context, Product product) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (product.isAnimation)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.view_in_ar_rounded, size: 14, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        '3D Perspective View',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.blinkitGreen.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.bolt, size: 14, color: AppTheme.blinkitGreen),
                      SizedBox(width: 4),
                      Text(
                        '8 MINS DELIVERY',
                        style: TextStyle(color: AppTheme.blinkitGreen, fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
            ],
          ),
          const SizedBox(height: 12),
          if (product.isAnimation)
            _Interactive3DViewer(product: product)
          else
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AppImage(
                  imageUrl: product.image,
                  width: 220,
                  height: 220,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            product.displayUnit(ctx.watch<CartProvider>().languageCode),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            product.displayName(ctx.watch<CartProvider>().languageCode),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '₹${product.price.truncateToDouble() == product.price ? product.price.toInt() : product.price.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                  ),
                  if (product.mrp > product.price)
                    Text(
                      'MRP ₹${product.mrp.truncateToDouble() == product.mrp ? product.mrp.toInt() : product.mrp.toStringAsFixed(2)}',
                      style: TextStyle(
                        decoration: TextDecoration.lineThrough,
                        color: Colors.grey.shade500,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              _AddToCartButton(product: product),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  final Product product;
  const _ProductCard({required this.product});

  @override
  Widget build(BuildContext context) {
    final langCode = context.watch<CartProvider>().languageCode;
    final discountPct = product.mrp > product.price
        ? (((product.mrp - product.price) / product.mrp) * 100).round()
        : 0;
    final priceStr = '₹${product.price.truncateToDouble() == product.price ? product.price.toInt() : product.price.toStringAsFixed(2)}';

    return GestureDetector(
      onTap: () => _showProductDetailsModal(context, product),
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: product.isAnimation ? const Color(0xFF8B5CF6).withOpacity(0.35) : const Color(0xFFF1F5F9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // AllBlink-style Clean Padded Product Image on White Background
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                      child: AppImage(
                        imageUrl: product.image,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.contain,
                        borderRadius: BorderRadius.circular(10),
                        errorWidget: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.saffronSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.shopping_basket_outlined, size: 40, color: AppTheme.strongSaffron),
                        ),
                      ),
                    ),
                  ),
                  if (product.isAnimation)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)]),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('3D', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ],
              ),
            ),

            // Product Details + Clean "Out of stock" / Prominent Discount Pill + Saffron "Add +" Button
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.stock <= 0) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        context.tr('out_of_stock'),
                        style: const TextStyle(color: AppTheme.discountCoral, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  Text(
                    product.displayName(langCode),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      height: 1.22,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    product.displayUnit(langCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        priceStr,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5, color: AppTheme.textPrimary),
                      ),
                      if (product.mrp > product.price) ...[
                        const SizedBox(width: 6),
                        Text(
                          '₹${product.mrp.truncateToDouble() == product.mrp ? product.mrp.toInt() : product.mrp.toStringAsFixed(0)}',
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (discountPct > 0) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: AppTheme.cardMint,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Text(
                        '$discountPct% OFF',
                        style: const TextStyle(color: AppTheme.accent, fontSize: 12.5, fontWeight: FontWeight.w900, letterSpacing: 0.2),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: _AddToCartButton(product: product, fullWidth: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddToCartButton extends StatelessWidget {
  final Product product;
  final bool fullWidth;
  const _AddToCartButton({required this.product, this.fullWidth = false});

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final inCart = cart.items.where((i) => i.product.id == product.id).fold(0, (sum, i) => sum + i.quantity);
        if (inCart > 0) {
          return Container(
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.strongSaffron,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                GestureDetector(
                  onTap: () => cart.remove(product),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Icon(Icons.remove, size: 15, color: Colors.white),
                  ),
                ),
                Text('$inCart', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white)),
                GestureDetector(
                  onTap: () => cart.add(product),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Icon(Icons.add, size: 15, color: Colors.white),
                  ),
                ),
              ],
            ),
          );
        }
        if (product.stock <= 0) {
          return Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Text(
              context.tr('out_of_stock'),
              style: const TextStyle(color: AppTheme.discountCoral, fontWeight: FontWeight.w700, fontSize: 11.5),
            ),
          );
        }
        return SizedBox(
          height: 37,
          child: ElevatedButton(
            onPressed: () {
              if (cart.items.isNotEmpty && cart.items.first.product.storeId != product.storeId) {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    title: const Text('Clear cart and switch store?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    content: const Text('Your cart contains items from another store. Do you want to discard them and add items from this store?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.strongSaffron, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                        onPressed: () {
                          cart.clear();
                          cart.add(product);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Switch Store', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );
              } else {
                cart.add(product);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.strongSaffron,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: Text(context.tr('add_btn'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        );
      },
    );
  }
}

class _VoiceSearchBottomSheet extends StatefulWidget {
  final ValueChanged<String> onSearchSelected;

  const _VoiceSearchBottomSheet({required this.onSearchSelected});

  @override
  State<_VoiceSearchBottomSheet> createState() => _VoiceSearchBottomSheetState();
}

class _VoiceSearchBottomSheetState extends State<_VoiceSearchBottomSheet>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isAvailable = false;
  bool _isListening = false;
  String _recognizedWords = '';
  String _statusMessage = 'Initializing microphone...';
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  final List<String> _suggestions = const [
    'Milk',
    'Bread',
    'Eggs',
    'Atta',
    'Sugar',
    'Oil',
    'Maggi',
    'Tea',
    'Rice',
    'Butter',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'listening') {
            setState(() {
              _isListening = true;
              _statusMessage = 'Listening... Speak now';
            });
          } else if (status == 'notListening' || status == 'done') {
            setState(() {
              _isListening = false;
              if (_recognizedWords.isEmpty) {
                _statusMessage = 'Tap the microphone to speak';
              } else {
                _statusMessage = 'Tap to speak again';
              }
            });
          }
        },
        onError: (errorNotification) {
          if (!mounted) return;
          setState(() {
            _isListening = false;
            _statusMessage = 'Could not catch that. Tap microphone to try again.';
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isAvailable = available;
        if (available) {
          _statusMessage = 'Listening... Speak now';
        } else {
          _statusMessage = 'Microphone permission denied or voice recognition unavailable.';
        }
      });

      if (available) {
        _startListening();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAvailable = false;
        _isListening = false;
        _statusMessage = 'Voice search not supported on this platform/browser.';
      });
    }
  }

  Future<void> _startListening() async {
    if (!_isAvailable) {
      await _initSpeech();
      if (!_isAvailable) return;
    }

    setState(() {
      _recognizedWords = '';
      _isListening = true;
      _statusMessage = 'Listening... Speak now';
    });

    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _recognizedWords = result.recognizedWords;
          });
          if (result.finalResult && _recognizedWords.trim().isNotEmpty) {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted && _recognizedWords.trim().isNotEmpty) {
                widget.onSearchSelected(_recognizedWords.trim());
                Navigator.of(context).pop();
              }
            });
          }
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.search,
          cancelOnError: true,
          partialResults: true,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _statusMessage = 'Error listening: $e';
      });
    }
  }

  Future<void> _stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isListening = false;
      });
    }
  }

  void _submitSearch(String query) {
    if (query.trim().isEmpty) return;
    _stopListening();
    widget.onSearchSelected(query.trim());
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    try {
      if (_speech.isListening) {
        _speech.stop();
      }
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Voice Search',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Search for groceries by speaking in Hindi or English',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.grey),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Mic button with ripple pulse
            GestureDetector(
              onTap: () {
                if (_isListening) {
                  _stopListening();
                } else {
                  _startListening();
                }
              },
              child: AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_isListening)
                        Transform.scale(
                          scale: _pulseAnimation.value,
                          child: Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFEF4444).withOpacity(0.2),
                            ),
                          ),
                        ),
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFEF4444).withOpacity(_isListening ? 0.45 : 0.25),
                              blurRadius: _isListening ? 18 : 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.mic : Icons.mic_none,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Status / listening label
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _statusMessage,
                key: ValueKey<String>(_statusMessage),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _isListening ? const Color(0xFFEF4444) : Colors.grey.shade700,
                ),
              ),
            ),

            // Live recognized words
            if (_recognizedWords.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.record_voice_over, size: 20, color: AppTheme.strongSaffron),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _recognizedWords,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_forward, color: AppTheme.strongSaffron),
                      onPressed: () => _submitSearch(_recognizedWords),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => _submitSearch(_recognizedWords),
                  icon: const Icon(Icons.search, size: 18),
                  label: Text('Search for "$_recognizedWords"'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.strongSaffron,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Suggestions Chips
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Popular Searches',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestions.map((suggestion) {
                return ActionChip(
                  label: Text(suggestion),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: BorderSide(color: Colors.grey.shade300, width: 0.8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onPressed: () => _submitSearch(suggestion),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
