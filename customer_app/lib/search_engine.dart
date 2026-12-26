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

  /// Clean a raw filename or voice transcript into a human-readable product query.
  static String cleanInput(String raw) {
    return raw
        .replaceAll(RegExp(r'\.[a-zA-Z0-9]{2,5}$'), '')
        .replaceAll(RegExp(r'^(img|pxl|cap|dcim|photo|image|screenshot|scaled_image_picker)[_\-\d\s]*', caseSensitive: false), '')
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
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
      final nameLower = p.name.toLowerCase();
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
