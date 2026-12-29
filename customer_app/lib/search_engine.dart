import 'models.dart';

class SearchResultBundle {
  final String query;
  final List<Product> exactMatches;
  final List<Product> similarProducts;

  const SearchResultBundle({
    required this.query,
    required this.exactMatches,
    required this.similarProducts,
  });

  bool get hasExactMatches => exactMatches.isNotEmpty;
}

/// Blinkit-grade bilingual (English + Hinglish + Hindi Devanagari) typo-tolerant search engine
/// with relevance ranking and automatic Similar Products recommendations.
class GrocerySearchEngine {
  static const List<List<String>> _synonymGroups = [
    ['milk', 'dudh', 'doodh', 'duudh', 'दूध', 'amul', 'mother dairy', 'dairy', 'toned', 'full cream'],
    ['curd', 'dahi', 'दही', 'yogurt', 'lassi', 'chaas', 'buttermilk', 'dairy'],
    ['paneer', 'पनीर', 'cheese', 'butter', 'makkhan', 'makhan', 'मक्खन', 'dairy'],
    ['egg', 'eggs', 'anda', 'ande', 'अंडा', 'अंडे', 'poultry', 'dairy'],
    ['bread', 'ब्रेड', 'pav', 'bun', 'bakery', 'toast', 'rusk', 'biscuit', 'biskut', 'बिस्कुट', 'parle', 'britannia', 'cookies', 'cake'],
    ['rice', 'chawal', 'chaval', 'चावल', 'basmati', 'india gate', 'daawat', 'sona masoori', 'poha', 'grain', 'atta'],
    ['atta', 'aata', 'आटा', 'flour', 'wheat', 'chakki', 'aashirvaad', 'fortune', 'maida', 'besan', 'suji', 'sooji', 'rava'],
    ['dal', 'daal', 'दाल', 'lentil', 'pulses', 'toor', 'arhar', 'moong', 'masoor', 'chana', 'urad', 'rajma', 'chole'],
    ['oil', 'tel', 'tail', 'तेल', 'mustard', 'sarson', 'sarso', 'kachi ghani', 'sunflower', 'refined', 'fortune', 'ghee', 'घी'],
    ['sugar', 'suger', 'cheeni', 'chini', 'shakar', 'चीनी', 'शक्कर', 'jaggery', 'gud', 'gur'],
    ['salt', 'namak', 'नमक', 'tata', 'iodine', 'iodised', 'sendha'],
    ['tea', 'chai', 'chay', 'चाय', 'patti', 'tata tea', 'red label', 'taj mahal', 'coffee', 'कॉफी', 'nescafe', 'bru'],
    ['maggi', 'maggie', 'मैगी', 'noodle', 'noodles', 'yippee', 'ramen', 'pasta', 'macaroni', 'vermicelli', 'sewai', 'instant', 'frozen'],
    ['namkeen', 'नमकीन', 'bhujia', 'bhujiya', 'bikaji', 'haldiram', 'sev', 'kuch kuch', 'mixture', 'chips', 'lays', 'kurkure', 'munchies', 'snacks'],
    ['cold drink', 'colddrink', 'thanda', 'soda', 'coca cola', 'coke', 'pepsi', 'sprite', 'thums up', 'fanta', 'limca', 'maaza', 'frooti', 'juice', 'beverages', 'drinks'],
    ['vegetable', 'vegetables', 'sabzi', 'sabji', 'सब्जी', 'potato', 'aloo', 'alu', 'आलू', 'onion', 'pyaz', 'pyaj', 'प्याज', 'tomato', 'tamatar', 'टमाटर', 'ginger', 'adrak', 'garlic', 'lahsun', 'mirch', 'chilli', 'gobhi', 'bhindi', 'palak'],
    ['fruit', 'fruits', 'phal', 'fal', 'फल', 'apple', 'seb', 'सेब', 'banana', 'kela', 'केला', 'mango', 'aam', 'orange', 'santra', 'grapes', 'angoor', 'papaya', 'pomegranate', 'anar'],
    ['masala', 'मसाला', 'spice', 'spices', 'haldi', 'turmeric', 'mirch', 'dhaniya', 'coriander', 'jeera', 'cumin', 'garam masala', 'mdh', 'everest'],
    ['soap', 'sabun', 'साबुन', 'detergent', 'surf', 'tide', 'ariel', 'rin', 'vim', 'harpic', 'lizol', 'dettol', 'cleaning', 'household', 'shampoo', 'toothpaste', 'colgate'],
    ['chocolate', 'चॉकलेट', 'cadbury', 'dairy milk', 'kitkat', 'sweet', 'mithai', 'candy', 'ice cream'],
  ];

  /// Returns true if a filename looks like an auto-generated camera/picker/UUID name
  /// (e.g. "scaled_1675c886-f68d-415d-bae8-3bd4482c0a15515872.jpg" or "IMG_20261226.jpg").
  static bool isGenericFileName(String raw) {
    final lower = raw.toLowerCase().trim();
    if (lower.isEmpty) return true;
    if (lower.startsWith('scaled_') ||
        lower.startsWith('img_') ||
        lower.startsWith('pxl_') ||
        lower.startsWith('cap') ||
        lower.startsWith('dcim') ||
        lower.startsWith('screenshot') ||
        lower.startsWith('image_picker') ||
        lower.startsWith('wa0') ||
        lower.startsWith('photo_') ||
        lower.startsWith('image_')) {
      return true;
    }
    // Contains UUID or long hex/digit runs (e.g. 1675c886-f68d-415d or 10+ digits)
    if (RegExp(r'[0-9a-f]{6,}').hasMatch(lower) || RegExp(r'\d{6,}').hasMatch(lower)) {
      return true;
    }
    return false;
  }

  /// Clean a user-entered query or genuine product filename into a readable string.
  static String cleanInput(String raw) {
    if (isGenericFileName(raw)) return '';
    return raw
        .replaceAll(RegExp(r'\.[a-zA-Z0-9]{2,5}$'), '')
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static const List<String> _knownBrandsAndItems = [
    'maggi', 'yippee', 'top ramen', 'knorr', 'ching',
    'bikaji', 'haldiram', 'balaji', 'lays', 'kurkure', 'bingo', 'doritos', 'pringles',
    'fortune', 'saffola', 'dhara', 'sundrop', 'emami', 'patanjali', 'dabur',
    'aashirvaad', 'pillsbury', 'shakti bhog', 'rajdhani', 'india gate', 'daawat', 'kohinoor',
    'amul', 'mother dairy', 'nestle', 'britannia', 'parle', 'sunfeast', 'cadbury', 'dairy milk',
    'kitkat', 'oreo', 'bourbon', 'good day', 'marie', 'monaco', 'krackjack', 'hide and seek', 'rusk',
    'tata salt', 'tata tea', 'red label', 'taj mahal', 'wagh bakri', 'nescafe', 'bru', 'lipton',
    'coca cola', 'coke', 'pepsi', 'sprite', 'thums up', 'fanta', 'limca', 'maaza', 'frooti', 'slice', 'tropicana', 'real juice',
    'kissan', 'heinz', 'mdh', 'everest', 'catch', 'badshah',
    'colgate', 'pepsodent', 'sensodyne', 'dettol', 'lifebuoy', 'lux', 'dove', 'pears', 'santoor',
    'surf excel', 'tide', 'ariel', 'rin', 'wheel', 'vim', 'harpic', 'lizol', 'colin', 'comfort',
    'bhujia', 'kuch kuch', 'namkeen', 'sev', 'chips', 'biscuit', 'biscuits', 'noodles', 'pasta',
    'mustard oil', 'cooking oil', 'sunflower oil', 'ghee', 'butter', 'paneer', 'cheese', 'curd', 'dahi',
    'milk', 'bread', 'eggs', 'basmati', 'rice', 'atta', 'flour', 'besan', 'suji', 'poha', 'dal',
    'sugar', 'salt', 'tea', 'coffee', 'honey', 'ketchup', 'sauce', 'masala', 'soap', 'shampoo', 'detergent',
    'tomato', 'potato', 'onion', 'apple', 'banana', 'orange', 'mango', 'grapes',
  ];

  static const Set<String> _ocrNoiseWords = {
    'net', 'wt', 'weight', 'mrp', 'rs', 'inr', 'incl', 'all', 'taxes', 'fssai', 'lic',
    'best', 'before', 'exp', 'mfg', 'pkd', 'date', 'batch', 'ingredients', 'nutrition',
    'nutritional', 'energy', 'protein', 'carbohydrate', 'carbohydrates', 'sugar', 'fat',
    'saturated', 'trans', 'sodium', 'serving', 'size', 'pack', 'packed', 'india', 'indian',
    'limited', 'ltd', 'pvt', 'private', 'company', 'made', 'with', 'from', 'for', 'the',
    'and', 'free', 'new', 'extra', 'offer', 'save', 'off', 'gram', 'grams', 'ltr', 'litre',
    'veg', 'vegetarian', 'contains', 'store', 'cool', 'dry', 'place', 'keep', 'away',
    'sunlight', 'consumer', 'care', 'toll', 'email', 'website', 'www', 'com', 'original',
    'classic', 'authentic', 'taste', 'tasty', 'fresh', 'pure', 'natural', 'quality',
    'minute', 'minutes', 'masala', 'spicy', 'rich', 'premium', 'special', 'product',
    'food', 'foods', 'brand', 'since', 'trademark', 'registered', 'barcode',
  };

  /// Extracts the best searchable product/brand name from ML Kit OCR text read off packaging.
  static String extractProductNameFromOcr(String ocrText, List<Product> catalog) {
    final cleanedOcr = ocrText
        .replaceAll(RegExp(r'[^a-zA-Z\u0900-\u097F\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleanedOcr.isEmpty) return '';

    final lowerOcr = cleanedOcr.toLowerCase();
    final ocrWords = lowerOcr.split(' ').where((w) => w.length >= 3).toList();
    if (ocrWords.isEmpty) return '';

    // 1. Check against known Indian grocery brands & product names (longest phrases first)
    final sortedKnown = List<String>.from(_knownBrandsAndItems)
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final term in sortedKnown) {
      if (RegExp('\\b${RegExp.escape(term)}\\b').hasMatch(lowerOcr)) {
        // Title-case nicely (e.g. "maggi" -> "Maggi", "bikaji" -> "Bikaji")
        return term.split(' ').map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
      }
    }

    // 2. Fuzzy match against known brands (handles minor OCR typos like "MAGG1" or "BIKAJ1")
    for (final word in ocrWords) {
      if (word.length < 4) continue;
      for (final term in sortedKnown) {
        if (term.contains(' ') || term.length < 4) continue;
        if (_editDistance(word, term) <= 1) {
          return '${term[0].toUpperCase()}${term.substring(1)}';
        }
      }
    }

    // 3. Match against actual store catalog product names
    Product? bestProd;
    int bestHits = 0;
    for (final prod in catalog) {
      final pWords = prod.name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 3 && !_ocrNoiseWords.contains(w))
          .toList();
      int hits = 0;
      for (final pw in pWords) {
        if (ocrWords.any((ow) => ow == pw || (ow.length >= 4 && pw.length >= 4 && _editDistance(ow, pw) <= 1))) {
          hits++;
        }
      }
      if (hits > bestHits) {
        bestHits = hits;
        bestProd = prod;
      }
    }
    if (bestProd != null && bestHits >= 1) {
      return bestProd.name;
    }

    // 4. Fallback: pick first 1-2 clean non-boilerplate words from packaging
    final meaningful = ocrWords.where((w) => w.length >= 4 && !_ocrNoiseWords.contains(w)).take(2).toList();
    if (meaningful.isNotEmpty) {
      return meaningful.map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
    }
    return '';
  }

  /// Collapses repeated characters (e.g. "ddudh" -> "dudh", "maggii" -> "magi").
  static String _collapseRepeats(String s) {
    if (s.length <= 2) return s;
    final buf = StringBuffer();
    String? prev;
    for (int i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch != prev) {
        buf.write(ch);
        prev = ch;
      }
    }
    return buf.toString();
  }

  /// Levenshtein edit distance for typo-tolerant matching.
  static int _editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > 2) return 3;

    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  static bool _fuzzyTokenMatch(String queryTok, String targetWord) {
    if (targetWord.contains(queryTok) || queryTok.contains(targetWord)) return true;
    final cq = _collapseRepeats(queryTok);
    final ct = _collapseRepeats(targetWord);
    if (cq.length >= 3 && (ct.contains(cq) || cq.contains(ct))) return true;
    if (cq.length >= 4 && ct.length >= 4) {
      final maxDist = cq.length >= 6 ? 2 : 1;
      if (_editDistance(cq, ct) <= maxDist) return true;
    }
    return false;
  }

  /// Expands a query token into direct synonyms (same concept) and broader category concepts.
  static Set<String> _expandSynonyms(String token) {
    final expanded = <String>{token};
    final collapsed = _collapseRepeats(token);
    expanded.add(collapsed);

    for (final group in _synonymGroups) {
      final matchesGroup = group.any((term) {
        final ct = _collapseRepeats(term);
        if (term == token || ct == collapsed) return true;
        if (collapsed.length >= 4 && ct.length >= 4 && _editDistance(collapsed, ct) <= 1) return true;
        return false;
      });
      if (matchesGroup) {
        expanded.addAll(group);
      }
    }
    return expanded;
  }

  static SearchResultBundle search(String rawQuery, List<Product> allProducts) {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return SearchResultBundle(query: '', exactMatches: allProducts, similarProducts: const []);
    }

    final lowerQuery = query.toLowerCase();
    final tokens = lowerQuery
        .split(RegExp(r'[\s,\-/]+'))
        .where((t) => t.length >= 2)
        .toList();

    if (tokens.isEmpty) {
      return SearchResultBundle(query: query, exactMatches: allProducts, similarProducts: const []);
    }

    // Build expanded synonym map per token
    final expandedAll = <String>{};
    for (final tok in tokens) {
      expandedAll.addAll(_expandSynonyms(tok));
    }

    final scoredExact = <MapEntry<Product, int>>[];
    final scoredSimilar = <MapEntry<Product, int>>[];

    for (final p in allProducts) {
      final translatedBlob = p.translations.values.join(' ').toLowerCase();
      final nameLower = '${p.name.toLowerCase()} $translatedBlob';
      final catLower = p.categoryName.toLowerCase();
      final unitLower = p.unit.toLowerCase();
      final nameWords = nameLower.split(RegExp(r'[\s,\-/()]+')).where((w) => w.length >= 2).toList();
      final catWords = catLower.split(RegExp(r'[\s,&\-/()]+')).where((w) => w.length >= 2).toList();

      int directScore = 0;
      int synonymScore = 0;

      // 1. Exact phrase / substring match on product name
      if (nameLower == lowerQuery) {
        directScore += 200;
      } else if (nameLower.startsWith(lowerQuery)) {
        directScore += 140;
      } else if (nameLower.contains(lowerQuery)) {
        directScore += 110;
      }

      // 2. Token-by-token direct & fuzzy match on product name
      int matchedDirectTokens = 0;
      for (final tok in tokens) {
        if (nameLower.contains(tok)) {
          directScore += 60;
          matchedDirectTokens++;
        } else if (nameWords.any((w) => _fuzzyTokenMatch(tok, w))) {
          directScore += 42;
          matchedDirectTokens++;
        } else if (unitLower.contains(tok)) {
          directScore += 20;
        }
      }
      if (matchedDirectTokens == tokens.length && tokens.length > 1) {
        directScore += 50;
      }

      // 3. Hinglish / Hindi / English synonym match (e.g. "dudh" / "ddudh" -> "Milk")
      for (final syn in expandedAll) {
        if (tokens.contains(syn)) continue;
        if (nameLower.contains(syn)) {
          synonymScore += 55;
        } else if (catLower.contains(syn) || catWords.any((w) => _fuzzyTokenMatch(syn, w))) {
          synonymScore += 28;
        }
      }

      // Check if user searched a Hinglish word whose primary concept is in product name (e.g. dudh -> Amul Milk)
      // vs a brand/item not in stock (e.g. "maggi" matching "Munchies & Snacks" category only -> should be Similar, NOT exact!)
      if (directScore > 0) {
        scoredExact.add(MapEntry(p, directScore + synonymScore));
      } else if (synonymScore >= 55) {
        // Synonym matched directly in product NAME (e.g., "ddudh" -> "Amul Taaza Milk")
        scoredExact.add(MapEntry(p, synonymScore));
      } else if (synonymScore > 0) {
        // Matched in category / related items -> Similar Products
        scoredSimilar.add(MapEntry(p, synonymScore));
      }
    }

    scoredExact.sort((a, b) => b.value.compareTo(a.value));
    final exactProducts = scoredExact.map((e) => e.key).toList();
    final exactIds = exactProducts.map((p) => p.id).toSet();

    // Add same-category products as Similar Products whenever exact/brand matches exist
    final similarIds = scoredSimilar.map((e) => e.key.id).toSet();
    if (exactProducts.isNotEmpty) {
      final matchedCatIds = exactProducts.map((p) => p.categoryId).where((id) => id.isNotEmpty).toSet();
      final matchedCatNames = exactProducts.map((p) => p.categoryName.toLowerCase()).where((n) => n.isNotEmpty).toSet();

      for (final p in allProducts) {
        if (exactIds.contains(p.id) || similarIds.contains(p.id)) continue;
        if (matchedCatIds.contains(p.categoryId) || matchedCatNames.contains(p.categoryName.toLowerCase())) {
          scoredSimilar.add(MapEntry(p, 40));
          similarIds.add(p.id);
        }
      }
    }

    // If still no similar products (e.g., searched an unavailable item whose category wasn't matched),
    // recommend top in-stock popular items so user always sees helpful suggestions
    if (scoredSimilar.isEmpty) {
      for (final p in allProducts) {
        if (exactIds.contains(p.id)) continue;
        if (p.stock > 0) {
          scoredSimilar.add(MapEntry(p, 10));
          if (scoredSimilar.length >= 6) break;
        }
      }
    }

    scoredSimilar.sort((a, b) => b.value.compareTo(a.value));
    final similarProducts = scoredSimilar
        .map((e) => e.key)
        .where((p) => !exactIds.contains(p.id))
        .take(8)
        .toList();

    return SearchResultBundle(
      query: query,
      exactMatches: exactProducts,
      similarProducts: similarProducts,
    );
  }
}
