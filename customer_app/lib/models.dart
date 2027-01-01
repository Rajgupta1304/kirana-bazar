class Product {
  final String id;
  final String name;
  final String categoryId;
  final String categoryName;
  final String unit;
  final double price;
  final double mrp;
  final String image;
  final int stock;
  final String storeId;
  final bool inStore;
  final bool isAnimation;
  final Map<String, String> translations;

  Product({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.unit,
    required this.price,
    required this.mrp,
    required this.image,
    required this.stock,
    required this.storeId,
    required this.inStore,
    this.isAnimation = false,
    this.translations = const {},
  });

  bool get isOutOfStock => stock <= 0;

  String displayName(String langCode) {
    if (langCode == 'en') return name;
    final fromServer = translations[langCode]?.trim() ?? '';
    if (fromServer.isNotEmpty) return fromServer;
    return DynamicTextTranslator.translateText(langCode, name);
  }

  String displayUnit(String langCode) {
    if (langCode == 'en') return unit;
    return DynamicTextTranslator.translateUnit(langCode, unit);
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final parsedPrice = _toDouble(json['price'] ?? json['sellingPrice']);
    final parsedMrp = _toDouble(json['mrp'] ?? json['price']);
    final finalPrice = parsedPrice > 0 ? parsedPrice : (parsedMrp > 0 ? parsedMrp : 30.0);
    final finalMrp = parsedMrp > 0 ? parsedMrp : finalPrice;
    final parsedStock = _toInt(json['stock']);

    String resolvedImage = '';
    if (json['image'] != null && json['image'].toString().trim().isNotEmpty && json['image'].toString() != 'null') {
      resolvedImage = json['image'].toString().trim();
    } else if (json['images'] is List && (json['images'] as List).isNotEmpty) {
      resolvedImage = (json['images'] as List).first.toString().trim();
    }
    if (resolvedImage.isEmpty) {
      resolvedImage = 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=400&q=80';
    }

    final parsedTranslations = <String, String>{};
    if (json['translations'] is Map) {
      (json['translations'] as Map).forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty) {
          parsedTranslations[k.toString()] = v.toString().trim();
        }
      });
    }

    return Product(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Grocery Item',
      categoryId: json['categoryId']?.toString() ?? 'cat_1',
      categoryName: json['categoryName']?.toString() ?? 'General',
      unit: json['unit']?.toString() ?? '1 unit',
      price: finalPrice,
      mrp: finalMrp,
      image: resolvedImage,
      stock: json['stock'] == null ? 15 : parsedStock,
      storeId: json['storeId']?.toString() ?? json['shopkeeperId']?.toString() ?? 'store_1',
      inStore: json['inStore'] == null ? true : (json['inStore'] == true || json['inStore'].toString() == 'true'),
      isAnimation: json['isAnimation'] == true || json['isAnimation']?.toString() == 'true',
      translations: parsedTranslations,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'unit': unit,
      'price': price,
      'mrp': mrp,
      'image': image,
      'stock': stock,
      'storeId': storeId,
      'inStore': inStore,
      'isAnimation': isAnimation,
      'translations': translations,
    };
  }
}

class Category {
  final String id;
  final String name;
  final String icon;
  final String image;
  final String section;
  final Map<String, String> translations;

  Category({
    required this.id,
    required this.name,
    required this.icon,
    this.image = '',
    this.section = 'Grocery & Kitchen',
    this.translations = const {},
  });

  String displayName(String langCode) {
    if (langCode == 'en') return name;
    final fromServer = translations[langCode]?.trim() ?? '';
    if (fromServer.isNotEmpty) return fromServer;
    return DynamicTextTranslator.translateText(langCode, name);
  }

  static final Map<String, String> _fallbackCategoryImages = {
    'cat_1': 'https://images.unsplash.com/photo-1550583724-b2692b85b150?auto=format&fit=crop&w=400&q=80',
    'cat_2': 'https://images.unsplash.com/photo-1610832958506-aa56368176cf?auto=format&fit=crop&w=400&q=80',
    'cat_3': 'https://images.unsplash.com/photo-1566478989037-eec170784d0b?auto=format&fit=crop&w=400&q=80',
    'cat_4': 'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?auto=format&fit=crop&w=400&q=80',
    'cat_5': 'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=400&q=80',
    'cat_6': 'https://images.unsplash.com/photo-1558961363-fa8fdf82db35?auto=format&fit=crop&w=400&q=80',
    'cat_7': 'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=400&q=80',
    'cat_8': 'https://images.unsplash.com/photo-1583947215259-38e31be8751f?auto=format&fit=crop&w=400&q=80',
  };

  static String _inferSection(String rawName, String? explicitSection) {
    if (explicitSection != null &&
        explicitSection.trim().isNotEmpty &&
        explicitSection.trim() != 'Grocery & Kitchen') {
      return explicitSection.trim();
    }
    final lower = rawName.toLowerCase();
    if (lower.contains('snack') ||
        lower.contains('munch') ||
        lower.contains('drink') ||
        lower.contains('juice') ||
        lower.contains('soda') ||
        lower.contains('beverage') ||
        lower.contains('sweet') ||
        lower.contains('chocolat') ||
        lower.contains('ice cream') ||
        lower.contains('tea') ||
        lower.contains('coffee') ||
        lower.contains('chip') ||
        lower.contains('namkeen') ||
        lower.contains('instant') ||
        lower.contains('frozen') ||
        lower.contains('noodle')) {
      return 'Snacks & Drinks';
    }
    if (lower.contains('clean') ||
        lower.contains('household') ||
        lower.contains('personal') ||
        lower.contains('beauty') ||
        lower.contains('care') ||
        lower.contains('soap') ||
        lower.contains('detergent') ||
        lower.contains('pharma') ||
        lower.contains('health') ||
        lower.contains('home') ||
        lower.contains('kitchenware')) {
      return 'Household & Essentials';
    }
    return 'Grocery & Kitchen';
  }

  factory Category.fromJson(Map<String, dynamic> json) {
    final catId = json['id']?.toString() ?? '';
    final catName = json['name']?.toString() ?? '';
    var img = json['image']?.toString() ?? '';
    if (img.isEmpty || img == 'null') {
      img = _fallbackCategoryImages[catId] ??
          'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=400&q=80';
    }

    final parsedTranslations = <String, String>{};
    if (json['translations'] is Map) {
      (json['translations'] as Map).forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty) {
          parsedTranslations[k.toString()] = v.toString().trim();
        }
      });
    }

    return Category(
      id: catId,
      name: catName,
      icon: json['icon']?.toString() ?? '🛍️',
      image: img,
      section: _inferSection(catName, json['section']?.toString()),
      translations: parsedTranslations,
    );
  }
}

/// Fast client-side fallback translator for units (e.g. "1kg" -> "1 किलो")
/// and locally cached product/category names before fresh server sync.
class DynamicTextTranslator {
  static const Map<String, Map<String, String>> _exactMap = {
    'dairy, bread & egg': {'hi': 'डेयरी, ब्रेड और अंडे', 'bho': 'दूध, ब्रेड अउरी अंडा', 'mr': 'डेअरी, ब्रेड आणि अंडी', 'bn': 'ডেয়ারি, ব্রেড ও ডিম'},
    'fruits & vegetables': {'hi': 'फल और सब्जियाँ', 'bho': 'फल अउरी तरकारी', 'mr': 'फळे आणि भाज्या', 'bn': 'ফল ও শাকসবজি'},
    'munchies & snacks': {'hi': 'नमकीन और स्नैक्स', 'bho': 'नमकीन अउरी नाश्ता', 'mr': 'फरसाण आणि स्नॅक्स', 'bn': 'নোনতা ও স্ন্যাকস'},
    'cold drinks & juices': {'hi': 'कोल्ड ड्रिंक्स और जूस', 'bho': 'ठंडा अउरी जूस', 'mr': 'थंड पेये आणि ज्यूस', 'bn': 'কোল্ড ড্রিঙ্কস ও জুস'},
    'instant & frozen food': {'hi': 'इंस्टेंट और फ्रोज़न फूड', 'bho': 'झटपट अउरी फ्रोज़न खाना', 'mr': 'इन्स्टंट आणि फ्रोझन फूड', 'bn': 'ইনস্ট্যান্ট ও ফ্রোজেন ফুড'},
    'sweet tooth & bakery': {'hi': 'मिठाई और बेकरी', 'bho': 'मिठाई अउरी बेकरी', 'mr': 'मिठाई आणि बेकरी', 'bn': 'মিষ্টি ও বেকারি'},
    'atta, rice & dal': {'hi': 'आटा, चावल और दाल', 'bho': 'आटा, चाउर अउरी दाल', 'mr': 'पीठ, तांदूळ आणि डाळ', 'bn': 'আটা, চাল ও ডাল'},
    'cleaning & household': {'hi': 'सफाई और घरेलू सामान', 'bho': 'सफाई अउरी घर के सामान', 'mr': 'स्वच्छता आणि घरगुती साहित्य', 'bn': 'পরিষ্কার ও গৃহস্থালি'},
    'oil and ghee': {'hi': 'तेल और घी', 'bho': 'तेल अउरी घीव', 'mr': 'तेल आणि तूप', 'bn': 'তেল ও ঘি'},
    'salt and suger': {'hi': 'नमक और चीनी', 'bho': 'नून अउरी चीनी', 'mr': 'मीठ आणि साखर', 'bn': 'লবণ ও চিনি'},
    'salt and sugar': {'hi': 'नमक और चीनी', 'bho': 'नून अउरी चीनी', 'mr': 'मीठ आणि साखर', 'bn': 'লবণ ও চিনি'},
  };

  static const Map<String, Map<String, String>> _wordMap = {
    'bikaji': {'hi': 'बिकाजी', 'bho': 'बिकाजी', 'mr': 'बिकाजी', 'bn': 'বিকাজি'},
    'fortune': {'hi': 'फॉर्च्यून', 'bho': 'फॉर्च्यून', 'mr': 'फॉर्च्यून', 'bn': 'ফরচুন'},
    'tata': {'hi': 'टाटा', 'bho': 'टाटा', 'mr': 'टाटा', 'bn': 'টাটা'},
    'parle': {'hi': 'पारले', 'bho': 'पारले', 'mr': 'पारले', 'bn': 'পারলে'},
    'amul': {'hi': 'अमूल', 'bho': 'अमूल', 'mr': 'अमूल', 'bn': 'আমুল'},
    'rice': {'hi': 'चावल', 'bho': 'चाउर', 'mr': 'तांदूळ', 'bn': 'চাল'},
    'basmati': {'hi': 'बासमती', 'bho': 'बासमती', 'mr': 'बासमती', 'bn': 'বাসমতী'},
    'oil': {'hi': 'तेल', 'bho': 'तेल', 'mr': 'तेल', 'bn': 'তেল'},
    'mustard': {'hi': 'सरसों', 'bho': 'करुआ', 'mr': 'मोहरी', 'bn': 'সরিষা'},
    'salt': {'hi': 'नमक', 'bho': 'नून', 'mr': 'मीठ', 'bn': 'লবণ'},
    'sugar': {'hi': 'चीनी', 'bho': 'चीनी', 'mr': 'साखर', 'bn': 'চিনি'},
    'suger': {'hi': 'चीनी', 'bho': 'चीनी', 'mr': 'साखर', 'bn': 'চিনি'},
    'milk': {'hi': 'दूध', 'bho': 'दूध', 'mr': 'दूध', 'bn': 'দুধ'},
    'atta': {'hi': 'आटा', 'bho': 'आटा', 'mr': 'पीठ', 'bn': 'আটা'},
    'dal': {'hi': 'दाल', 'bho': 'दाल', 'mr': 'डाळ', 'bn': 'ডাল'},
    'ghee': {'hi': 'घी', 'bho': 'घीव', 'mr': 'तूप', 'bn': 'ঘি'},
    'bhujia': {'hi': 'भुजिया', 'bho': 'भुजिया', 'mr': 'भुजिया', 'bn': 'ভুজিয়া'},
    'sev': {'hi': 'सेव', 'bho': 'सेव', 'mr': 'शेव', 'bn': 'সেভ'},
    'rusk': {'hi': 'रस्क', 'bho': 'रस्क', 'mr': 'रस्क', 'bn': 'রাস্ক'},
    'elaichi': {'hi': 'इलायची', 'bho': 'इलायची', 'mr': 'वेलची', 'bn': 'এলাচ'},
    'premium': {'hi': 'प्रीमियम', 'bho': 'प्रीमियम', 'mr': 'प्रीमियम', 'bn': 'প্রিমিয়াম'},
    'real': {'hi': 'रियल', 'bho': 'असली', 'mr': 'रिअल', 'bn': 'রিয়েল'},
    'iodine': {'hi': 'आयोडीन', 'bho': 'आयोडीन', 'mr': 'आयोडीन', 'bn': 'আয়োডিন'},
  };

  static String translateText(String langCode, String raw) {
    if (langCode == 'en' || raw.trim().isEmpty) return raw;
    final norm = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final exact = _exactMap[norm]?[langCode];
    if (exact != null) return exact;

    return raw.splitMapJoin(
      RegExp(r'[a-zA-Z]+'),
      onMatch: (m) {
        final w = m.group(0)!;
        return _wordMap[w.toLowerCase()]?[langCode] ?? w;
      },
      onNonMatch: (n) => n,
    );
  }

  static String translateUnit(String langCode, String rawUnit) {
    if (langCode == 'en' || rawUnit.trim().isEmpty) return rawUnit;
    var u = rawUnit;
    final Map<String, Map<String, String>> unitTokens = {
      'kg': {'hi': ' किलो', 'bho': ' किलो', 'mr': ' किलो', 'bn': ' কেজি'},
      'gm': {'hi': ' ग्राम', 'bho': ' ग्राम', 'mr': ' ग्रॅम', 'bn': ' গ্রাম'},
      'g': {'hi': ' ग्राम', 'bho': ' ग्राम', 'mr': ' ग्रॅम', 'bn': ' গ্রাম'},
      'ml': {'hi': ' मिली', 'bho': ' मिली', 'mr': ' मिली', 'bn': ' মিলি'},
      'ltr': {'hi': ' लीटर', 'bho': ' लीटर', 'mr': ' लिटर', 'bn': ' লিটার'},
      'l': {'hi': ' लीटर', 'bho': ' लीटर', 'mr': ' लिटर', 'bn': ' লিটার'},
      'pack': {'hi': ' पैक', 'bho': ' पैक', 'mr': ' पॅक', 'bn': ' প্যাক'},
      'pcs': {'hi': ' पीस', 'bho': ' पीस', 'mr': ' नग', 'bn': ' পিস'},
      'pc': {'hi': ' पीस', 'bho': ' पीस', 'mr': ' नग', 'bn': ' পিস'},
      'unit': {'hi': ' यूनिट', 'bho': ' यूनिट', 'mr': ' युनिट', 'bn': ' ইউনিট'},
    };

    for (final entry in unitTokens.entries) {
      final rx = RegExp('(\\d)\\s*${entry.key}\\b', caseSensitive: false);
      if (rx.hasMatch(u)) {
        final rep = entry.value[langCode] ?? entry.key;
        u = u.replaceAllMapped(rx, (m) => '${m.group(1)}$rep');
        break;
      }
    }
    return u.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

class BannerItem {
  final String id;
  final String title;
  final String subtitle;
  final String image;
  final String targetType;
  final String targetValue;
  final int displayOrder;
  final bool active;

  BannerItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.image,
    this.targetType = 'category',
    this.targetValue = '',
    this.displayOrder = 0,
    this.active = true,
  });

  factory BannerItem.fromJson(Map<String, dynamic> json) {
    String rawImage = '';
    if (json['image'] != null && json['image'].toString().trim().isNotEmpty && json['image'].toString() != 'null') {
      rawImage = json['image'].toString().trim();
    }
    return BannerItem(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      image: rawImage,
      targetType: (json['targetType']?.toString() ?? 'category').toLowerCase(),
      targetValue: json['targetValue']?.toString() ?? '',
      displayOrder: _toInt(json['displayOrder']),
      active: json['active'] == null ? true : (json['active'] == true || json['active'].toString() == 'true'),
    );
  }
}

class StoreBranch {
  final String id;
  final String name;
  final String address;
  final String city;
  final String phone;

  StoreBranch({
    required this.id,
    required this.name,
    this.address = '',
    this.city = 'Delhi NCR',
    this.phone = '',
  });

  factory StoreBranch.fromJson(Map<String, dynamic> json) {
    return StoreBranch(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Kirana Mart',
      address: json['address']?.toString() ?? '',
      city: json['city']?.toString() ?? 'Delhi NCR',
      phone: json['phone']?.toString() ?? '',
    );
  }
}

class Order {
  final String id;
  final double totalAmount;
  final double deliveryFee;
  final double tip;
  final String couponCode;
  final double discountAmount;
  final double walletUsed;
  final String paymentMethod;
  final String paymentStatus;
  final String deliveryInstructions;
  final double grandTotal;
  final String status;
  final List<dynamic> items;
  final String customerName;
  final String address;
  final String createdAt;
  final String storeId;
  final String storeName;
  final String deliveryOtp;
  final String deliveredAt;
  final int etaMinutes;
  final String driverName;
  final String driverPhone;
  final double riderLat;
  final double riderLng;
  final String invoiceNumber;
  final bool handoverWithInvoice;

  Order({
    required this.id,
    this.totalAmount = 0.0,
    this.deliveryFee = 0.0,
    this.tip = 0.0,
    this.couponCode = '',
    this.discountAmount = 0.0,
    this.walletUsed = 0.0,
    this.paymentMethod = 'COD',
    this.paymentStatus = 'PENDING',
    this.deliveryInstructions = '',
    required this.grandTotal,
    required this.status,
    required this.items,
    this.customerName = '',
    this.address = '',
    this.createdAt = '',
    this.storeId = '',
    this.storeName = 'Kirana Store Hub',
    this.deliveryOtp = '',
    this.deliveredAt = '',
    this.etaMinutes = 10,
    this.driverName = '',
    this.driverPhone = '',
    this.riderLat = 0.0,
    this.riderLng = 0.0,
    this.invoiceNumber = '',
    this.handoverWithInvoice = false,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['orderStatus']?.toString() ?? json['status']?.toString() ?? 'PLACED';
    final custDetails = json['customerDetails'] is Map ? json['customerDetails'] as Map : null;
    final riderLoc = json['riderLocation'] is Map ? json['riderLocation'] as Map : null;

    final name = custDetails != null && custDetails['name'] != null
        ? custDetails['name'].toString()
        : (json['customerName']?.toString() ?? '');

    final addr = custDetails != null && custDetails['address'] != null
        ? custDetails['address'].toString()
        : (json['address']?.toString() ?? '');

    final parsedItems = (json['items'] as List<dynamic>?) ?? [];
    double parsedTotalAmount = _toDouble(json['totalAmount']);
    if (parsedTotalAmount <= 0 && parsedItems.isNotEmpty) {
      parsedTotalAmount = parsedItems.fold(0.0, (sum, item) {
        if (item is Map) {
          final qty = _toDouble(item['quantity'] ?? 1);
          final price = _toDouble(item['unitPrice'] ?? item['price'] ?? 0);
          return sum + (qty * price);
        }
        return sum;
      });
    }
    final parsedGrandTotal = _toDouble(json['grandTotal'] ?? json['totalAmount']);
    final parsedDeliveryFee = json['deliveryFee'] != null
        ? _toDouble(json['deliveryFee'])
        : (parsedTotalAmount > 0 && parsedTotalAmount < 500 ? 15.0 : 0.0);

    return Order(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      totalAmount: parsedTotalAmount,
      deliveryFee: parsedDeliveryFee,
      tip: _toDouble(json['tip']),
      couponCode: json['couponCode']?.toString() ?? '',
      discountAmount: _toDouble(json['discountAmount']),
      walletUsed: _toDouble(json['walletUsed']),
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentStatus: json['paymentStatus']?.toString() ?? 'PENDING',
      deliveryInstructions: json['deliveryInstructions']?.toString() ?? '',
      grandTotal: parsedGrandTotal,
      status: rawStatus,
      items: parsedItems,
      customerName: name,
      address: addr,
      createdAt: json['createdAt']?.toString() ?? '',
      storeId: json['storeId']?.toString() ?? '',
      storeName: json['storeName']?.toString() ?? 'Kirana Store Hub',
      deliveryOtp: json['deliveryOtp']?.toString() ?? '',
      deliveredAt: json['deliveredAt']?.toString() ?? '',
      etaMinutes: _toInt(json['etaMinutes'] ?? 10),
      driverName: json['driverName']?.toString() ?? json['deliveryPartnerName']?.toString() ?? 'Assigning soon',
      driverPhone: json['driverPhone']?.toString() ?? json['deliveryPartnerPhone']?.toString() ?? '',
      riderLat: _toDouble(riderLoc != null ? riderLoc['lat'] : json['riderLat']),
      riderLng: _toDouble(riderLoc != null ? riderLoc['lng'] : json['riderLng']),
      invoiceNumber: json['invoiceNumber']?.toString() ?? '',
      handoverWithInvoice: json['handoverWithInvoice'] == true || json['handoverWithInvoice']?.toString() == 'true',
    );
  }
}

class User {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final String role;
  final String profileImage;
  final double walletBalance;

  User({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    required this.address,
    this.role = 'Customer',
    this.profileImage = '',
    this.walletBalance = 0.0,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    String parsedAddress = '';
    if (json['address'] is String) {
      parsedAddress = json['address'];
    } else if (json['address'] is Map) {
      final addrMap = json['address'] as Map;
      parsedAddress = [
        addrMap['line1'],
        addrMap['area'],
        addrMap['city'],
        addrMap['pincode']
      ].where((s) => s != null && s.toString().trim().isNotEmpty).join(', ');
    }

    return User(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Customer',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      address: parsedAddress.trim(),
      role: json['role']?.toString() ?? 'Customer',
      profileImage: json['profileImage']?.toString() ?? json['avatar']?.toString() ?? '',
      walletBalance: _toDouble(json['walletBalance']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'role': role,
      'profileImage': profileImage,
      'walletBalance': walletBalance,
    };
  }
}

double _toDouble(dynamic v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0.0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}
