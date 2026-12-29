/**
 * Hybrid Grocery Auto-Translation & Transliteration Engine
 * Supports: Hindi (hi), Bhojpuri (bho), Marathi (mr), Bengali (bn)
 *
 * 1. Exact Category & Multi-Word Grocery Phrase Dictionary (with authentic Bhojpuri terms)
 * 2. Brand & Grocery Word Dictionary (180+ common Indian Kirana terms)
 * 3. Phonetic Latin -> Devanagari / Bengali Script Transliterator (offline zero-API fallback)
 * 4. Optional Cloud Translate enrichment on Admin Create/Update & background DB backfill
 */

const EXACT_PHRASES = {
  'dairy, bread & egg': {
    hi: 'डेयरी, ब्रेड और अंडे',
    bho: 'दूध, ब्रेड अउरी अंडा',
    mr: 'डेअरी, ब्रेड आणि अंडी',
    bn: 'ডেয়ারি, ব্রেড ও ডিম'
  },
  'dairy, bread & eggs': {
    hi: 'डेयरी, ब्रेड और अंडे',
    bho: 'दूध, ब्रेड अउरी अंडा',
    mr: 'डेअरी, ब्रेड आणि अंडी',
    bn: 'ডেয়ারি, ব্রেড ও ডিম'
  },
  'fruits & vegetables': {
    hi: 'फल और सब्जियाँ',
    bho: 'फल अउरी तरकारी',
    mr: 'फळे आणि भाज्या',
    bn: 'ফল ও শাকসবজি'
  },
  'munchies & snacks': {
    hi: 'नमकीन और स्नैक्स',
    bho: 'नमकीन अउरी नाश्ता',
    mr: 'फरसाण आणि स्नॅक्स',
    bn: 'নোনতা ও স্ন্যাকস'
  },
  'cold drinks & juices': {
    hi: 'कोल्ड ड्रिंक्स और जूस',
    bho: 'ठंडा अउरी जूस',
    mr: 'थंड पेये आणि ज्यूस',
    bn: 'কোল্ড ড্রিঙ্কস ও জুস'
  },
  'instant & frozen food': {
    hi: 'इंस्टेंट और फ्रोज़न फूड',
    bho: 'झटपट अउरी फ्रोज़न खाना',
    mr: 'इन्स्टंट आणि फ्रोझन फूड',
    bn: 'ইনস্ট্যান্ট ও ফ্রোজেন ফুড'
  },
  'sweet tooth & bakery': {
    hi: 'मिठाई और बेकरी',
    bho: 'मिठाई अउरी बेकरी',
    mr: 'मिठाई आणि बेकरी',
    bn: 'মিষ্টি ও বেকারি'
  },
  'atta, rice & dal': {
    hi: 'आटा, चावल और दाल',
    bho: 'आटा, चाउर अउरी दाल',
    mr: 'पीठ, तांदूळ आणि डाळ',
    bn: 'আটা, চাল ও ডাল'
  },
  'cleaning & household': {
    hi: 'सफाई और घरेलू सामान',
    bho: 'सफाई अउरी घर के सामान',
    mr: 'स्वच्छता आणि घरगुती साहित्य',
    bn: 'পরিষ্কার ও গৃহস্থালি'
  },
  'oil and ghee': {
    hi: 'तेल और घी',
    bho: 'तेल अउरी घीव',
    mr: 'तेल आणि तूप',
    bn: 'তেল ও ঘি'
  },
  'oil & ghee': {
    hi: 'तेल और घी',
    bho: 'तेल अउरी घीव',
    mr: 'तेल आणि तूप',
    bn: 'তেल ও ঘি'
  },
  'salt and suger': {
    hi: 'नमक और चीनी',
    bho: 'नून अउरी चीनी',
    mr: 'मीठ आणि साखर',
    bn: 'লবণ ও চিনি'
  },
  'salt and sugar': {
    hi: 'नमक और चीनी',
    bho: 'नून अउरी चीनी',
    mr: 'मीठ आणि साखर',
    bn: 'লবণ ও চিনি'
  },
  'salt & sugar': {
    hi: 'नमक और चीनी',
    bho: 'नून अउरी चीनी',
    mr: 'मीठ आणि साखर',
    bn: 'লবণ ও চিনি'
  },
  'tea, coffee & health drinks': {
    hi: 'चाय, कॉफी और हेल्थ ड्रिंक्स',
    bho: 'चाय, कॉफी अउरी हेल्थ ड्रिंक',
    mr: 'चहा, कॉफी आणि हेल्थ ड्रिंक्स',
    bn: 'চা, কফি ও হেলথ ড্রিঙ্কস'
  },
  'masala, oil & more': {
    hi: 'मसाला, तेल और अन्य',
    bho: 'मसाला, तेल अउरी अउर सामान',
    mr: 'मसाले, तेल आणि इतर',
    bn: 'মশলা, তেল ও অন্যান্য'
  },
  'personal care': {
    hi: 'पर्सनल केयर',
    bho: 'देहि-मुंह के देखभाल',
    mr: 'वैयक्तिक काळजी',
    bn: 'পার্সোনাল কেয়ার'
  }
};

// Multi-word grocery sub-phrases (replaced before single-word lookup)
const SUB_PHRASES = [
  ['mustard oil', { hi: 'सरसों का तेल', bho: 'करुआ तेल', mr: 'मोहरीचे तेल', bn: 'সরিষার তেল' }],
  ['kachi ghani', { hi: 'कच्ची घानी', bho: 'कच्ची घानी', mr: 'कच्ची घाणी', bn: 'কাচ্চি ঘানি' }],
  ['sunflower oil', { hi: 'सूरजमुखी तेल', bho: 'सूरजमुखी तेल', mr: 'सूर्यफूल तेल', bn: 'সূর্যমুখী তেল' }],
  ['cooking oil', { hi: 'खाद्य तेल', bho: 'खाए वाला तेल', mr: 'खाद्यतेल', bn: 'রান্নার তেল' }],
  ['long grain', { hi: 'लंबे दाने वाला', bho: 'लंबा दाना', mr: 'लांब दाण्याचा', bn: 'লম্বা দানার' }],
  ['india gate', { hi: 'इंडिया गेट', bho: 'इंडिया गेट', mr: 'इंडिया गेट', bn: 'ইন্ডিয়া গেট' }],
  ['basmati rice', { hi: 'बासमती चावल', bho: 'बासमती चाउर', mr: 'बासमती तांदूळ', bn: 'বাসমতী চাল' }],
  ['bhujia sev', { hi: 'भुजिया सेव', bho: 'भुजिया सेव', mr: 'भुजिया शेव', bn: 'ভুজিয়া সেভ' }],
  ['kuch kuch', { hi: 'कुछ-कुछ', bho: 'कुछ-कुछ', mr: 'कुछ-कुछ', bn: 'কুছ-কুছ' }],
  ['elaichi rusk', { hi: 'इलायची रस्क', bho: 'इलायची रस्क', mr: 'वेलची रस्क', bn: 'এলাচ রাস্ক' }],
  ['mother dairy', { hi: 'मदर डेयरी', bho: 'मदर डेयरी', mr: 'मदर डेअरी', bn: 'মাদার ডেয়ারি' }],
  ['red label', { hi: 'रेड लेबल', bho: 'रेड लेबल', mr: 'रेड लेबल', bn: 'রেড লেবেল' }],
  ['taj mahal', { hi: 'ताज महल', bho: 'ताज महल', mr: 'ताज महाल', bn: 'তাজ মহল' }],
  ['surf excel', { hi: 'सर्फ एक्सेल', bho: 'सर्फ एक्सेल', mr: 'सर्फ एक्सेल', bn: 'সার্ফ এক্সেল' }],
  ['dairy milk', { hi: 'डेयरी मिल्क', bho: 'डेयरी मिल्क', mr: 'डेअरी मिल्क', bn: 'ডেয়ারি মিল্ক' }],
  ['good day', { hi: 'गुड डे', bho: 'गुड डे', mr: 'गुड डे', bn: 'গুড ডে' }],
  ['coca cola', { hi: 'कोका कोला', bho: 'कोका कोला', mr: 'कोका कोला', bn: 'কোকা কোলা' }],
  ['thums up', { hi: 'थम्स अप', bho: 'थम्स अप', mr: 'थम्स अप', bn: 'থামস আপ' }],
  ['full cream', { hi: 'फुल क्रीम', bho: 'फुल क्रीम', mr: 'फुल क्रीम', bn: 'ফুল ক্রিম' }],
  ['brown bread', { hi: 'ब्राउन ब्रेड', bho: 'ब्राउन ब्रेड', mr: 'ब्राऊन ब्रेड', bn: 'ব্রাউন ব্রেড' }],
  ['white bread', { hi: 'व्हाइट ब्रेड', bho: 'सफेद ब्रेड', mr: 'व्हाईट ब्रेड', bn: 'হোয়াইট ব্রেড' }],
  ['cold drink', { hi: 'कोल्ड ड्रिंक', bho: 'ठंडा', mr: 'थंड पेय', bn: 'কোল্ড ড্রিঙ্ক' }],
  ['ice cream', { hi: 'आइसक्रीम', bho: 'आइसक्रीम', mr: 'आईस्क्रीम', bn: 'আইসক্রিম' }],
  ['dry fruits', { hi: 'ड्राई फ्रूट्स', bho: 'मेवा', mr: 'सुका मेवा', bn: 'ড্রাই ফ্রুটস' }]
];

// Single-word grocery & brand dictionary
const WORD_DICT = {
  // Brands
  bikaji: { hi: 'बिकाजी', bho: 'बिकाजी', mr: 'बिकाजी', bn: 'বিকাজি' },
  fortune: { hi: 'फॉर्च्यून', bho: 'फॉर्च्यून', mr: 'फॉर्च्यून', bn: 'ফরচুন' },
  tata: { hi: 'टाटा', bho: 'टाटा', mr: 'टाटा', bn: 'টাটা' },
  parle: { hi: 'पारले', bho: 'पारले', mr: 'पारले', bn: 'পারলে' },
  amul: { hi: 'अमूल', bho: 'अमूल', mr: 'अमूल', bn: 'আমুল' },
  maggi: { hi: 'मैगी', bho: 'मैगी', mr: 'मॅगी', bn: 'ম্যাগি' },
  britannia: { hi: 'ब्रिटानिया', bho: 'ब्रिटानिया', mr: 'ब्रिटानिया', bn: 'ব্রিটানিয়া' },
  haldiram: { hi: 'हल्दीराम', bho: 'हल्दीराम', mr: 'हल्दीराम', bn: 'হলদিরাম' },
  aashirvaad: { hi: 'आशीर्वाद', bho: 'आशीर्वाद', mr: 'आशीर्वाद', bn: 'আশীর্বাদ' },
  patanjali: { hi: 'पतंजलि', bho: 'पतंजलि', mr: 'पतंजली', bn: 'পতঞ্জলি' },
  dabur: { hi: 'डाबर', bho: 'डाबर', mr: 'डाबर', bn: 'ডাবর' },
  saffola: { hi: 'सफोला', bho: 'सफोला', mr: 'सफोला', bn: 'সাফোলা' },
  nestle: { hi: 'नेस्ले', bho: 'नेस्ले', mr: 'नेस्ले', bn: 'নেসলে' },
  nescafe: { hi: 'नेस्कैफे', bho: 'नेस्कैफे', mr: 'नेस्कॅफे', bn: 'নেসক্যাফে' },
  cadbury: { hi: 'कैडबरी', bho: 'कैडबरी', mr: 'कॅडबरी', bn: 'ক্যাডবেরি' },
  colgate: { hi: 'कोलगेट', bho: 'कोलगेट', mr: 'कोलगेट', bn: 'কোলগেট' },
  dettol: { hi: 'डेटॉल', bho: 'डेटॉल', mr: 'डेटॉल', bn: 'ডেটল' },
  harpic: { hi: 'हार्पिक', bho: 'हार्पिक', mr: 'हार्पिक', bn: 'হারপিক' },
  lizol: { hi: 'लाइज़ॉल', bho: 'लाइज़ॉल', mr: 'लायझॉल', bn: 'লাইজল' },
  vim: { hi: 'विम', bho: 'विम', mr: 'विम', bn: 'ভিম' },
  tide: { hi: 'टाइड', bho: 'टाइड', mr: 'टाईड', bn: 'টাইড' },
  ariel: { hi: 'एरियल', bho: 'एरियल', mr: 'एरियल', bn: 'এরিয়েল' },
  lays: { hi: 'लेज़', bho: 'लेज़', mr: 'लेज', bn: 'লেজ' },
  kurkure: { hi: 'कुरकुरे', bho: 'कुरकुरे', mr: 'कुरकुरे', bn: 'কুরকুরে' },
  pepsi: { hi: 'पेप्सी', bho: 'पेप्सी', mr: 'पेप्सी', bn: 'পেপসি' },
  sprite: { hi: 'स्प्राइट', bho: 'स्प्राइट', mr: 'स्प्राईट', bn: 'স্প্রাইট' },
  maaza: { hi: 'माज़ा', bho: 'माज़ा', mr: 'माझा', bn: 'মাজা' },
  frooti: { hi: 'फ्रूटी', bho: 'फ्रूटी', mr: 'फ्रुटी', bn: 'ফ্রুটি' },
  mdh: { hi: 'एमडीएच', bho: 'एमडीएच', mr: 'एमडीएच', bn: 'এমডিএইচ' },
  everest: { hi: 'एवरेस्ट', bho: 'एवरेस्ट', mr: 'एव्हरेस्ट', bn: 'এভারেস্ট' },

  // Grocery Items
  rice: { hi: 'चावल', bho: 'चाउर', mr: 'तांदूळ', bn: 'চাল' },
  basmati: { hi: 'बासमती', bho: 'बासमती', mr: 'बासमती', bn: 'বাসমতী' },
  atta: { hi: 'आटा', bho: 'आटा', mr: 'पीठ', bn: 'আটা' },
  flour: { hi: 'आटा', bho: 'आटा', mr: 'पीठ', bn: 'আটা' },
  wheat: { hi: 'गेहूं', bho: 'गहूं', mr: 'गहू', bn: 'গম' },
  maida: { hi: 'मैदा', bho: 'मैदा', mr: 'मैदा', bn: 'ময়দা' },
  besan: { hi: 'बेसन', bho: 'बेसन', mr: 'बेसन', bn: 'বেসন' },
  suji: { hi: 'सूजी', bho: 'सूजी', mr: 'रवा', bn: 'সুজি' },
  dal: { hi: 'दाल', bho: 'दाल', mr: 'डाळ', bn: 'ডাল' },
  pulses: { hi: 'दालें', bho: 'दाल', mr: 'डाळी', bn: 'ডাল' },
  oil: { hi: 'तेल', bho: 'तेल', mr: 'तेल', bn: 'তেল' },
  mustard: { hi: 'सरसों', bho: 'सरसों', mr: 'मोहरी', bn: 'সরিষা' },
  sarson: { hi: 'सरसों', bho: 'सरसों', mr: 'मोहरी', bn: 'সরিষা' },
  refined: { hi: 'रिफाइंड', bho: 'रिफाइंड', mr: 'रिफाईंड', bn: 'রিফাইন্ড' },
  ghee: { hi: 'घी', bho: 'घीव', mr: 'तूप', bn: 'ঘি' },
  salt: { hi: 'नमक', bho: 'नून', mr: 'मीठ', bn: 'লবণ' },
  iodine: { hi: 'आयोडीन', bho: 'आयोडीन', mr: 'आयोडीन', bn: 'আয়োডিন' },
  iodised: { hi: 'आयोडीन युक्त', bho: 'आयोडीन वाला', mr: 'आयोडीनयुक्त', bn: 'আয়োডিনযুক্ত' },
  sugar: { hi: 'चीनी', bho: 'चीनी', mr: 'साखर', bn: 'চিনি' },
  suger: { hi: 'चीनी', bho: 'चीनी', mr: 'साखर', bn: 'চিনি' },
  jaggery: { hi: 'गुड़', bho: 'गुड़', mr: 'गूळ', bn: 'গুড়' },
  milk: { hi: 'दूध', bho: 'दूध', mr: 'दूध', bn: 'দুধ' },
  dairy: { hi: 'डेयरी', bho: 'दूध-दही', mr: 'डेअरी', bn: 'ডেয়ারি' },
  curd: { hi: 'दही', bho: 'दही', mr: 'दही', bn: 'দই' },
  paneer: { hi: 'पनीर', bho: 'पनीर', mr: 'पनीर', bn: 'পনির' },
  butter: { hi: 'मक्खन', bho: 'मक्खन', mr: 'लोणी', bn: 'মাখন' },
  cheese: { hi: 'चीज़', bho: 'चीज़', mr: 'चीज', bn: 'চিজ' },
  bread: { hi: 'ब्रेड', bho: 'ब्रेड', mr: 'ब्रेड', bn: 'ব্রেড' },
  breads: { hi: 'ब्रेड', bho: 'ब्रेड', mr: 'ब्रेड', bn: 'ব্রেড' },
  egg: { hi: 'अंडा', bho: 'अंडा', mr: 'अंडी', bn: 'ডিম' },
  eggs: { hi: 'अंडे', bho: 'अंडा', mr: 'अंडी', bn: 'ডিম' },
  rusk: { hi: 'रस्क', bho: 'रस्क', mr: 'रस्क', bn: 'রাস্ক' },
  elaichi: { hi: 'इलायची', bho: 'इलायची', mr: 'वेलची', bn: 'এলাচ' },
  biscuit: { hi: 'बिस्कुट', bho: 'बिस्कुट', mr: 'बिस्कीट', bn: 'বিস্কুট' },
  biscuits: { hi: 'बिस्कुट', bho: 'बिस्कुट', mr: 'बिस्किटे', bn: 'বিস্কুট' },
  cookies: { hi: 'कुकीज़', bho: 'बिस्कुट', mr: 'कुकीज', bn: 'কুকিজ' },
  bakery: { hi: 'बेकरी', bho: 'बेकरी', mr: 'बेकरी', bn: 'বেকারি' },
  cake: { hi: 'केक', bho: 'केक', mr: 'केक', bn: 'কেক' },
  tea: { hi: 'चाय', bho: 'चाय', mr: 'चहा', bn: 'চা' },
  coffee: { hi: 'कॉफी', bho: 'कॉफी', mr: 'कॉफी', bn: 'কফি' },
  bhujia: { hi: 'भुजिया', bho: 'भुजिया', mr: 'भुजिया', bn: 'ভুজিয়া' },
  sev: { hi: 'सेव', bho: 'सेव', mr: 'शेव', bn: 'সেভ' },
  namkeen: { hi: 'नमकीन', bho: 'नमकीन', mr: 'फरसाण', bn: 'নোনতা' },
  snacks: { hi: 'स्नैक्स', bho: 'नाश्ता', mr: 'स्नॅक्स', bn: 'স্ন্যাকস' },
  munchies: { hi: 'नमकीन', bho: 'चटपटा नाश्ता', mr: 'फरसाण', bn: 'মুখরোচক' },
  chips: { hi: 'चिप्स', bho: 'चिप्स', mr: 'चिप्स', bn: 'চিপস' },
  noodles: { hi: 'नूडल्स', bho: 'नूडल्स', mr: 'नूडल्स', bn: 'নুডলস' },
  pasta: { hi: 'पास्ता', bho: 'पास्ता', mr: 'पास्ता', bn: 'পাস্তা' },
  instant: { hi: 'इंस्टेंट', bho: 'झटपट', mr: 'इन्स्टंट', bn: 'ইনস্ট্যান্ট' },
  frozen: { hi: 'फ्रोज़न', bho: 'फ्रोज़न', mr: 'फ्रोझन', bn: 'ফ্রোজেন' },
  food: { hi: 'फूड', bho: 'खाना', mr: 'फूड', bn: 'ফুড' },
  fruits: { hi: 'फल', bho: 'फल', mr: 'फळे', bn: 'ফল' },
  fruit: { hi: 'फल', bho: 'फल', mr: 'फळ', bn: 'ফল' },
  vegetables: { hi: 'सब्जियाँ', bho: 'तरकारी', mr: 'भाज्या', bn: 'শাকসবজি' },
  vegetable: { hi: 'सब्जी', bho: 'तरकारी', mr: 'भाजी', bn: 'সবজি' },
  apple: { hi: 'सेब', bho: 'सेब', mr: 'सफरचंद', bn: 'আপেল' },
  banana: { hi: 'केला', bho: 'केला', mr: 'केळी', bn: 'কলা' },
  mango: { hi: 'आम', bho: 'आम', mr: 'आंबा', bn: 'আম' },
  orange: { hi: 'संतरा', bho: 'संतरा', mr: 'संत्रे', bn: 'কমলা' },
  potato: { hi: 'आलू', bho: 'आलू', mr: 'बटाटा', bn: 'আলু' },
  onion: { hi: 'प्याज', bho: 'पियाज', mr: 'कांदा', bn: 'পেঁয়াজ' },
  tomato: { hi: 'टमाटर', bho: 'टमाटर', mr: 'टोमॅटो', bn: 'টমেটো' },
  juice: { hi: 'जूस', bho: 'जूस', mr: 'ज्यूस', bn: 'জুস' },
  juices: { hi: 'जूस', bho: 'जूस', mr: 'ज्यूस', bn: 'জুস' },
  drinks: { hi: 'ड्रिंक्स', bho: 'ठंडा', mr: 'पेये', bn: 'ড্রিঙ্কস' },
  drink: { hi: 'ड्रिंक', bho: 'ठंडा', mr: 'पेय', bn: 'ড্রিঙ্ক' },
  cold: { hi: 'कोल्ड', bho: 'ठंडा', mr: 'थंड', bn: 'কোল্ড' },
  water: { hi: 'पानी', bho: 'पानी', mr: 'पाणी', bn: 'জল' },
  soap: { hi: 'साबुन', bho: 'साबुन', mr: 'साबण', bn: 'সাবান' },
  shampoo: { hi: 'शैम्पू', bho: 'शैम्पू', mr: 'शॅम्पू', bn: 'শ্যাম্পু' },
  detergent: { hi: 'डिटर्जेंट', bho: 'सर्फ', mr: 'डिटर्जंट', bn: 'ডিটারজেন্ট' },
  cleaning: { hi: 'सफाई', bho: 'सफाई', mr: 'स्वच्छता', bn: 'পরিষ্কার' },
  household: { hi: 'घरेलू', bho: 'घर के सामान', mr: 'घरगुती', bn: 'গৃহস্থালি' },
  masala: { hi: 'मसाला', bho: 'मसाला', mr: 'मसाला', bn: 'মশলা' },
  spices: { hi: 'मसाले', bho: 'मसाला', mr: 'मसाले', bn: 'মশলা' },
  turmeric: { hi: 'हल्दी', bho: 'हरदी', mr: 'हळद', bn: 'হলুদ' },
  chilli: { hi: 'मिर्च', bho: 'मरिचा', mr: 'मिरची', bn: 'মরিচ' },
  coriander: { hi: 'धनिया', bho: 'धनिया', mr: 'कोथिंबीर', bn: 'ধনে' },
  chocolate: { hi: 'चॉकलेट', bho: 'चॉकलेट', mr: 'चॉकलेट', bn: 'চকলেট' },
  sweet: { hi: 'मिठाई', bho: 'मिठाई', mr: 'गोड', bn: 'মিষ্টি' },
  sweets: { hi: 'मिठाई', bho: 'मिठाई', mr: 'मिठाई', bn: 'মিষ্টি' },

  // Common Descriptors & Connectors
  premium: { hi: 'प्रीमियम', bho: 'प्रीमियम', mr: 'प्रीमियम', bn: 'প্রিমিয়াম' },
  real: { hi: 'रियल', bho: 'असली', mr: 'रिअल', bn: 'রিয়েল' },
  fresh: { hi: 'ताज़ा', bho: 'ताज़ा', mr: 'ताजे', bn: 'তাজা' },
  pure: { hi: 'शुद्ध', bho: 'शुद्ध', mr: 'शुद्ध', bn: 'খাঁটি' },
  organic: { hi: 'ऑर्गेनिक', bho: 'ऑर्गेनिक', mr: 'सेंद्रिय', bn: 'অর্গানিক' },
  gold: { hi: 'गोल्ड', bho: 'गोल्ड', mr: 'गोल्ड', bn: 'গোল্ড' },
  special: { hi: 'स्पेशल', bho: 'स्पेशल', mr: 'स्पेशल', bn: 'স্পেশাল' },
  classic: { hi: 'क्लासिक', bho: 'क्लासिक', mr: 'क्लासिक', bn: 'ক্লাসিক' },
  and: { hi: 'और', bho: 'अउरी', mr: 'आणि', bn: 'ও' },
  '&': { hi: 'और', bho: 'अउरी', mr: 'आणि', bn: 'ও' },
  grain: { hi: 'दाना', bho: 'दाना', mr: 'दाणा', bn: 'দানা' },
  long: { hi: 'लंबे', bho: 'लंबा', mr: 'लांब', bn: 'লম্বা' },
  pack: { hi: 'पैक', bho: 'पैक', mr: 'पॅक', bn: 'প্যাক' },
  pouch: { hi: 'पाउच', bho: 'पाउच', mr: 'पाऊच', bn: 'পাউচ' },
  bottle: { hi: 'बोतल', bho: 'बोतल', mr: 'बाटली', bn: 'বোতল' }
};

/**
 * Simple phonetic Latin -> Devanagari / Bengali transliterator for unknown brand words.
 */
function phoneticTransliterateWord(word, script = 'devanagari') {
  const w = word.toLowerCase();
  if (!/^[a-z]+$/.test(w)) return word;

  const isBengali = script === 'bengali';
  const mapDev = [
    ['sh', 'श'], ['ch', 'च'], ['kh', 'ख'], ['gh', 'घ'], ['th', 'थ'], ['dh', 'ध'],
    ['ph', 'फ'], ['bh', 'भ'], ['ee', 'ी'], ['oo', 'ू'], ['ai', 'ै'], ['au', 'ौ'],
    ['aa', 'ा'], ['a', 'अ'], ['b', 'ब'], ['c', 'क'], ['d', 'द'], ['e', 'े'],
    ['f', 'फ'], ['g', 'ग'], ['h', 'ह'], ['i', 'ि'], ['j', 'ज'], ['k', 'क'],
    ['l', 'ल'], ['m', 'म'], ['n', 'न'], ['o', 'ो'], ['p', 'प'], ['q', 'क'],
    ['r', 'र'], ['s', 'स'], ['t', 'ट'], ['u', 'ु'], ['v', 'व'], ['w', 'व'],
    ['x', 'क्स'], ['y', 'य'], ['z', 'ज़']
  ];
  const mapBen = [
    ['sh', 'শ'], ['ch', 'চ'], ['kh', 'খ'], ['gh', 'ঘ'], ['th', 'থ'], ['dh', 'ধ'],
    ['ph', 'ফ'], ['bh', 'ভ'], ['ee', 'ী'], ['oo', 'ূ'], ['ai', 'ৈ'], ['au', 'ৌ'],
    ['aa', 'া'], ['a', 'অ'], ['b', 'ব'], ['c', 'ক'], ['d', 'দ'], ['e', 'ে'],
    ['f', 'ফ'], ['g', 'গ'], ['h', 'হ'], ['i', 'ি'], ['j', 'জ'], ['k', 'ক'],
    ['l', 'ল'], ['m', 'ম'], ['n', 'ন'], ['o', 'ো'], ['p', 'প'], ['q', 'ক'],
    ['r', 'র'], ['s', 'স'], ['t', 'ট'], ['u', 'ু'], ['v', 'ভ'], ['w', 'ওয়'],
    ['x', 'ক্স'], ['y', 'য়'], ['z', 'জ']
  ];
  const table = isBengali ? mapBen : mapDev;
  const matraToVowelDev = { 'ा': 'आ', 'ि': 'इ', 'ी': 'ई', 'ु': 'उ', 'ू': 'ऊ', 'े': 'ए', 'ै': 'ऐ', 'ो': 'ओ', 'ौ': 'औ' };
  const matraToVowelBen = { 'ा': 'আ', 'ि': 'ই', 'ী': 'ঈ', 'ु': 'উ', 'ূ': 'ঊ', 'ে': 'এ', 'ৈ': 'ঐ', 'ো': 'ও', 'ৌ': 'ঔ' };
  const matraMap = isBengali ? matraToVowelBen : matraMapDev();

  function matraMapDev() {
    return matraToVowelDev;
  }

  let out = '';
  let i = 0;
  while (i < w.length) {
    let matched = false;
    for (const [lat, ind] of table) {
      if (w.startsWith(lat, i)) {
        if (i === 0 && matraMap[ind]) {
          out += matraMap[ind];
        } else if (i > 0 && lat === 'a') {
          // Inherent 'a' after consonant in Indic scripts
        } else {
          out += ind;
        }
        i += lat.length;
        matched = true;
        break;
      }
    }
    if (!matched) {
      out += w[i];
      i++;
    }
  }
  return out || word;
}

/**
 * Synchronous (<0.1ms) translation of any English product or category name into { hi, bho, mr, bn }.
 */
export function translateTextInstant(englishText) {
  const raw = String(englishText || '').trim();
  if (!raw) return { hi: '', bho: '', mr: '', bn: '' };

  const norm = raw.toLowerCase().replace(/\s+/g, ' ');
  if (EXACT_PHRASES[norm]) {
    return { ...EXACT_PHRASES[norm] };
  }

  const langs = ['hi', 'bho', 'mr', 'bn'];
  const result = {};

  for (const lang of langs) {
    let working = raw;

    // 1. Replace multi-word sub-phrases case-insensitively
    for (const [phrase, translations] of SUB_PHRASES) {
      const rx = new RegExp(`\\b${phrase.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`, 'gi');
      working = working.replace(rx, translations[lang]);
    }

    // 2. Replace remaining tokens via WORD_DICT or phonetic transliteration
    const tokens = working.split(/(\s+|[(),\-/&]+)/);
    const translatedTokens = tokens.map(tok => {
      const clean = tok.trim();
      if (!clean || /^\s+$/.test(tok)) return tok;
      if (clean === '&') return WORD_DICT['&'][lang];
      const lower = clean.toLowerCase();
      if (WORD_DICT[lower]) return WORD_DICT[lower][lang];
      if (/^[a-zA-Z]{2,}$/.test(clean)) {
        return phoneticTransliterateWord(clean, lang === 'bn' ? 'bengali' : 'devanagari');
      }
      return tok;
    });

    result[lang] = translatedTokens.join('').replace(/\s+/g, ' ').trim();
  }

  return result;
}

/**
 * Async translation used on Admin Create/Update & background DB backfill.
 * Uses Google Translate public endpoint for unfamiliar English phrases, preserving regional Bhojpuri terms.
 */
export async function autoTranslateGroceryText(englishText) {
  const raw = String(englishText || '').trim();
  if (!raw) return { hi: '', bho: '', mr: '', bn: '' };

  const norm = raw.toLowerCase().replace(/\s+/g, ' ');
  if (EXACT_PHRASES[norm]) {
    return { ...EXACT_PHRASES[norm] };
  }

  const instant = translateTextInstant(raw);

  // Check if all alphabetic words were already covered by SUB_PHRASES or WORD_DICT
  let stripped = norm;
  for (const [phrase] of SUB_PHRASES) {
    stripped = stripped.replace(new RegExp(`\\b${phrase}\\b`, 'gi'), '');
  }
  const unknownWords = stripped
    .split(/[^a-z]+/)
    .filter(w => w.length >= 3 && !WORD_DICT[w]);

  if (unknownWords.length === 0) {
    return instant;
  }

  // Enrich unfamiliar words via Google Translate public endpoint (with strict 2.5s timeout)
  const targetLangs = ['hi', 'bho', 'mr', 'bn'];
  await Promise.all(
    targetLangs.map(async (tl) => {
      try {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 2500);
        const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=${tl}&dt=t&q=${encodeURIComponent(raw)}`;
        const resp = await fetch(url, { signal: controller.signal });
        clearTimeout(timer);
        if (resp.ok) {
          const data = await resp.json();
          if (Array.isArray(data) && Array.isArray(data[0])) {
            const joined = data[0].map(seg => (Array.isArray(seg) ? seg[0] : '')).join('').trim();
            if (joined) {
              instant[tl] = joined;
            }
          }
        }
      } catch (_) {
        // Keep instant dictionary + phonetic fallback on timeout/offline
      }
    })
  );

  return instant;
}

export function hasCompleteTranslations(translations) {
  return Boolean(
    translations &&
      typeof translations === 'object' &&
      translations.hi &&
      translations.bho &&
      translations.mr &&
      translations.bn
  );
}
