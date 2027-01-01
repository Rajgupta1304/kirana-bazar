import Counter from '../models/Counter.js';
import Order from '../models/Order.js';
import Store from '../models/Store.js';
import Product from '../models/Product.js';
import { isMongoConnected } from '../db/connect.js';
import { generateQrSvg } from './qrSvg.js';

const round2 = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100;
const round3 = (n) => Math.round((Number(n) + Number.EPSILON) * 1000) / 1000;

// Indian Grocery HSN & GST Slab Knowledge Base (matching real Blinkit Tax Invoice codes)
const HSN_RULES = [
  { keywords: ['shampoo', 'conditioner', 'hair oil', 'hair'], hsn: '33051090', gst: 18 },
  { keywords: ['detergent', 'washing powder', 'surf', 'ariel', 'tide', 'fena', 'rin', 'cleaner', 'phenyl', 'harpic', 'lizol', 'dishwash', 'vim'], hsn: '34029011', gst: 18 },
  { keywords: ['soap', 'handwash', 'body wash', 'dettol', 'lifebuoy', 'lux', 'dove'], hsn: '34011190', gst: 18 },
  { keywords: ['toothpaste', 'colgate', 'pepsodent', 'brush'], hsn: '33061020', gst: 18 },
  { keywords: ['agarbatti', 'incense', 'dhoop', 'mangaldeep', 'pooja'], hsn: '33074100', gst: 5 },
  { keywords: ['atta', 'flour', 'maida', 'besan', 'suji', 'sooji', 'chakki'], hsn: '11010000', gst: 5 },
  { keywords: ['rice', 'basmati', 'chawal', 'biryani rice', 'india gate', 'daawat'], hsn: '10063020', gst: 5 },
  { keywords: ['dal', 'daal', 'toor', 'arhar', 'moong', 'masoor', 'chana', 'rajma', 'chole', 'pulses'], hsn: '07134000', gst: 5 },
  { keywords: ['mustard oil', 'kachi ghani', 'sarson'], hsn: '15149120', gst: 5 },
  { keywords: ['soyabean oil', 'soya', 'refined', 'sunflower', 'groundnut oil', 'cooking oil', 'oil'], hsn: '15079010', gst: 5 },
  { keywords: ['ghee', 'butter', 'cheese', 'paneer'], hsn: '04059020', gst: 12 },
  { keywords: ['milk', 'curd', 'dahi', 'taaza', 'toned', 'amul gold', 'lassi', 'chaas'], hsn: '04012000', gst: 5 },
  { keywords: ['egg', 'eggs', 'anda'], hsn: '04072100', gst: 0 },
  { keywords: ['bread', 'bun', 'pav', 'kulcha', 'harvest gold'], hsn: '19059020', gst: 5 },
  { keywords: ['biscuit', 'cookie', 'good day', 'parle', 'marie', 'oreo', 'bourbon', 'rusk', 'patanjali doodh'], hsn: '19053100', gst: 5 },
  { keywords: ['poha', 'corn flakes', 'cornflakes', 'oats', 'muesli', 'kellogg', 'cereal'], hsn: '19042000', gst: 5 },
  { keywords: ['maggi', 'noodle', 'pasta', 'macaroni', 'yippee', 'vermicelli'], hsn: '19023010', gst: 12 },
  { keywords: ['sugar', 'cheeni', 'suger', 'jaggery', 'gur'], hsn: '17011490', gst: 5 },
  { keywords: ['salt', 'namak', 'iodized', 'iodine'], hsn: '25010010', gst: 0 },
  { keywords: ['tea', 'chai', 'tata tea', 'red label', 'taj mahal'], hsn: '09021010', gst: 5 },
  { keywords: ['coffee', 'nescafe', 'bru'], hsn: '09012110', gst: 5 },
  { keywords: ['masala', 'turmeric', 'haldi', 'chilli', 'mirch', 'coriander', 'dhaniya', 'jeera', 'cumin', 'everest', 'mdh', 'spice'], hsn: '09109100', gst: 5 },
  { keywords: ['candy', 'pulse', 'chocolate', 'dairy milk', 'kitkat', 'five star', 'sweet', 'gulab jamun', 'rasgulla', 'mithai'], hsn: '17049020', gst: 5 },
  { keywords: ['coca-cola', 'coca cola', 'coke', 'pepsi', 'sprite', 'thums up', 'fanta', 'limca', 'soda', 'soft drink', 'cold drink'], hsn: '22021010', gst: 18 },
  { keywords: ['juice', 'real', 'tropicana', 'maaza', 'slice', 'frooti'], hsn: '20098990', gst: 12 },
  { keywords: ['chips', 'lays', "lay's", 'doritos', 'kurkure', 'bhujia', 'namkeen', 'bikaji', 'haldiram', 'kuch kuch', 'sev', 'mixture', 'snack'], hsn: '21069099', gst: 12 },
  { keywords: ['tomato', 'potato', 'onion', 'broccoli', 'vegetable', 'fruit', 'apple', 'banana', 'mango', 'fresh'], hsn: '07020000', gst: 0 },
];

export function generateDeterministicUpc(seedStr = '') {
  let hash = 2166136261;
  const s = String(seedStr || 'kirana');
  for (let i = 0; i < s.length; i++) {
    hash ^= s.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  const nineDigits = String(Math.abs(hash) % 1000000000).padStart(9, '0');
  const twelve = '890' + nineDigits; // Indian GS1 prefix 890
  let oddSum = 0;
  let evenSum = 0;
  for (let i = 0; i < 12; i++) {
    const d = Number(twelve[i]);
    if (i % 2 === 0) oddSum += d;
    else evenSum += d;
  }
  const checkDigit = (10 - ((oddSum + evenSum * 3) % 10)) % 10;
  return twelve + String(checkDigit);
}

export function resolveProductTaxMeta(itemOrProd = {}, masterProd = null) {
  const explicitHsn = String(itemOrProd?.hsnCode || masterProd?.hsnCode || '').trim();
  const explicitUpc = String(itemOrProd?.upc || itemOrProd?.barcode || masterProd?.upc || masterProd?.barcode || '').trim();
  const rawGst = itemOrProd?.gstRate ?? masterProd?.gstRate;
  const hasExplicitGst = rawGst !== null && rawGst !== undefined && rawGst !== '' && Number.isFinite(Number(rawGst));

  const haystack = `${itemOrProd?.name || masterProd?.name || ''} ${itemOrProd?.categoryName || masterProd?.categoryName || ''}`.toLowerCase();
  let matched = null;
  for (const rule of HSN_RULES) {
    if (rule.keywords.some((kw) => haystack.includes(kw))) {
      matched = rule;
      break;
    }
  }

  const hsnCode = explicitHsn || (matched ? matched.hsn : '21069099');
  const gstRate = hasExplicitGst ? Math.max(0, Number(rawGst)) : (matched ? matched.gst : 5);
  const upc = explicitUpc || generateDeterministicUpc(itemOrProd?.productId || itemOrProd?.id || masterProd?.id || itemOrProd?.name);

  return { hsnCode, gstRate, upc };
}

let memoryInvoiceSeq = 6590;
export async function generateNextInvoiceNumber(storeId = 'store_1') {
  const branchDigits = String(storeId || '1').replace(/\D/g, '').slice(-3).padStart(3, '0') || '001';
  const fyCode = '27';
  if (isMongoConnected) {
    try {
      const counter = await Counter.findOneAndUpdate(
        { _id: 'invoice_seq' },
        { $inc: { seq: 1 } },
        { new: true, upsert: true, setDefaultsOnInsert: true }
      );
      let seq = counter?.seq || 1;
      if (seq < 6591) {
        const bumped = await Counter.findOneAndUpdate(
          { _id: 'invoice_seq' },
          { $set: { seq: 6591 } },
          { new: true }
        );
        seq = bumped?.seq || 6591;
      }
      return `KB522${branchDigits}T${fyCode}${String(seq).padStart(6, '0')}`;
    } catch (_) {}
  }
  memoryInvoiceSeq += 1;
  return `KB522${branchDigits}T${fyCode}${String(memoryInvoiceSeq).padStart(6, '0')}`;
}

export async function ensureOrderInvoice(orderDocOrObj, generatedBy = 'Shopkeeper') {
  if (!orderDocOrObj) return null;
  const orderId = orderDocOrObj.id;
  if (orderDocOrObj.invoiceNumber && String(orderDocOrObj.invoiceNumber).trim()) {
    return orderDocOrObj;
  }
  const invNo = await generateNextInvoiceNumber(orderDocOrObj.storeId);
  const now = new Date();
  if (isMongoConnected && orderId) {
    const updated = await Order.findOneAndUpdate(
      { id: orderId, $or: [{ invoiceNumber: { $exists: false } }, { invoiceNumber: '' }, { invoiceNumber: null }] },
      {
        $set: {
          invoiceNumber: invNo,
          invoiceGeneratedAt: now,
          invoiceGeneratedBy: generatedBy
        }
      },
      { new: true }
    );
    if (updated) return updated.toObject ? updated.toObject() : updated;
    const refetched = await Order.findOne({ id: orderId }).lean();
    if (refetched) return refetched;
  }
  orderDocOrObj.invoiceNumber = invNo;
  orderDocOrObj.invoiceGeneratedAt = now;
  orderDocOrObj.invoiceGeneratedBy = generatedBy;
  return orderDocOrObj;
}

const ONES = [
  '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
  'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
  'Seventeen', 'Eighteen', 'Nineteen'
];
const TENS = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

function twoDigitWords(n) {
  if (n === 0) return '';
  if (n < 20) return ONES[n];
  const t = Math.floor(n / 10);
  const o = n % 10;
  return o ? `${TENS[t]}-${ONES[o]}` : TENS[t];
}

function integerToIndianWords(num) {
  let n = Math.floor(Math.abs(Number(num) || 0));
  if (n === 0) return 'Zero';
  const parts = [];
  const crore = Math.floor(n / 10000000);
  n %= 10000000;
  const lakh = Math.floor(n / 100000);
  n %= 100000;
  const thousand = Math.floor(n / 1000);
  n %= 1000;
  const hundred = Math.floor(n / 100);
  const rest = n % 100;

  if (crore > 0) parts.push(`${integerToIndianWords(crore)} Crore`);
  if (lakh > 0) parts.push(`${twoDigitWords(lakh)} Lakh`);
  if (thousand > 0) parts.push(`${twoDigitWords(thousand)} Thousand`);
  if (hundred > 0) parts.push(`${ONES[hundred]} Hundred`);
  if (rest > 0) {
    if (parts.length > 0) parts.push(`And ${twoDigitWords(rest)}`);
    else parts.push(twoDigitWords(rest));
  }
  return parts.join(' ');
}

export function amountToIndianWords(amount) {
  const safe = Math.max(0, round2(amount));
  const rupees = Math.floor(safe);
  const paisa = Math.round((safe - rupees) * 100);
  const rupeeWords = integerToIndianWords(rupees);
  const paisaWords = paisa > 0 ? integerToIndianWords(paisa) : 'Zero';
  return `${rupeeWords} Rupees And ${paisaWords} Paisa Only`;
}

function extractPincodeAndState(addressStr = '', fallbackState = 'Haryana', fallbackPin = '122001') {
  const raw = String(addressStr || '');
  const pinMatch = raw.match(/\b([1-9][0-9]{5})\b/);
  const pincode = pinMatch ? pinMatch[1] : fallbackPin;

  const STATE_HINTS = [
    { rx: /\b(bihar|gopalganj|mirganj|siwan|patna|muzaffarpur|bhojpuri|chapra|^84\d{4}|^80\d{4})\b/i, state: 'Bihar' },
    { rx: /\b(uttar pradesh|noida|lucknow|varanasi|kanpur|gorakhpur|ghaziabad|^20\d{4}|^22\d{4}|^27\d{4})\b/i, state: 'Uttar Pradesh' },
    { rx: /\b(delhi|new delhi|^11\d{4})\b/i, state: 'Delhi' },
    { rx: /\b(haryana|gurugram|gurgaon|faridabad|^12\d{4})\b/i, state: 'Haryana' },
    { rx: /\b(maharashtra|mumbai|pune|nagpur|^40\d{4}|^41\d{4})\b/i, state: 'Maharashtra' },
    { rx: /\b(west bengal|kolkata|howrah|^70\d{4})\b/i, state: 'West Bengal' },
    { rx: /\b(karnataka|bengaluru|bangalore|^56\d{4})\b/i, state: 'Karnataka' },
    { rx: /\b(rajasthan|jaipur|^30\d{4})\b/i, state: 'Rajasthan' },
  ];

  let detectedState = fallbackState;
  const combined = `${raw} ${pincode}`;
  for (const s of STATE_HINTS) {
    if (s.rx.test(combined)) {
      detectedState = s.state;
      break;
    }
  }
  return { pincode, state: detectedState };
}

function formatInvoiceDate(dateVal) {
  const d = dateVal ? new Date(dateVal) : new Date();
  const valid = isNaN(d.getTime()) ? new Date() : d;
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const ist = new Date(valid.toLocaleString('en-US', { timeZone: 'Asia/Kolkata' }));
  const dd = String(ist.getDate()).padStart(2, '0');
  const mmm = months[ist.getMonth()] || 'Jan';
  const yyyy = ist.getFullYear();
  return `${dd}-${mmm}-${yyyy}`;
}

export async function buildInvoicePayload(orderInput, { preloadedStoresMap = null, preloadedProductsMap = null, autoEnsureInvoice = true } = {}) {
  let order = orderInput?.toObject ? orderInput.toObject() : { ...orderInput };
  if (autoEnsureInvoice && (!order.invoiceNumber || !String(order.invoiceNumber).trim())) {
    order = await ensureOrderInvoice(order, 'System');
  }

  let store = preloadedStoresMap ? preloadedStoresMap.get(order.storeId) : null;
  if (!store && isMongoConnected && order.storeId) {
    store = await Store.findOne({ id: order.storeId }).lean();
  }

  const rawItems = Array.isArray(order.items) ? order.items : [];
  let productsMap = preloadedProductsMap;
  if (!productsMap) {
    productsMap = new Map();
    if (isMongoConnected && rawItems.length > 0) {
      const pIds = rawItems.map((i) => i.productId || i.id).filter(Boolean);
      const prods = await Product.find({ id: { $in: pIds } }).lean();
      prods.forEach((p) => productsMap.set(p.id, p));
    }
  }

  const storePinAndState = extractPincodeAndState(store?.address || '', store?.state || 'Haryana', store?.pincode || '122001');
  const buyerPinAndState = extractPincodeAndState(order.address || '', storePinAndState.state, storePinAndState.pincode);

  const seller = {
    legalName: (store?.legalName || 'KIRANA BAZAR COMMERCE PRIVATE LIMITED').toUpperCase(),
    branchTitle: `${(store?.legalName || 'KIRANA BAZAR COMMERCE PRIVATE LIMITED').toUpperCase()} - ${store?.name || 'Main Store Hub'}`,
    storeName: store?.name || 'Kirana Bazar Store Hub',
    address: store?.address || 'Main Market, Sector 14, Gurugram - 122001',
    gstin: store?.gstin || '06AAFCK9846E1ZF',
    fssai: store?.fssai || '10826005001354',
    cin: store?.cin || 'U74140HR2024PTC055568',
    pan: store?.pan || 'AAFCK9846E',
    state: store?.state || storePinAndState.state,
    pincode: store?.pincode || storePinAndState.pincode
  };

  const buyer = {
    name: order.customerName || 'Customer',
    phone: order.customerPhone || '',
    address: order.address || 'Local Delivery Address',
    pincode: buyerPinAndState.pincode,
    state: buyerPinAndState.state,
    placeOfSupply: buyerPinAndState.state
  };

  const couponDiscount = Math.max(0, Number(order.discountAmount) || 0);
  const deliveryFee = Math.max(0, Number(order.deliveryFee) || 0);
  const tip = Math.max(0, Number(order.tip) || 0);
  const walletUsed = Math.max(0, Number(order.walletUsed) || 0);

  const rawItemsGross = rawItems.reduce((sum, it) => {
    const qty = Math.max(1, Number(it.quantity) || 1);
    const price = Math.max(0, Number(it.unitPrice ?? it.price ?? 0));
    return sum + price * qty;
  }, 0);

  let remainingCoupon = couponDiscount;
  let remainingDelivery = deliveryFee;

  const lineItems = [];
  const annexureByRate = new Map();

  let totalQty = 0;
  let totalTaxable = 0;
  let totalCgst = 0;
  let totalSgst = 0;
  let totalInvoiceAmount = 0;

  rawItems.forEach((it, idx) => {
    const isLast = idx === rawItems.length - 1;
    const pId = it.productId || it.id || '';
    const masterProd = productsMap.get(pId) || null;
    const { hsnCode, gstRate, upc } = resolveProductTaxMeta(it, masterProd);

    const qty = Math.max(1, Number(it.quantity) || 1);
    const unitSelling = Math.max(0, Number(it.unitPrice ?? it.price ?? 0));
    const rawMrp = Number(it.mrp || masterProd?.mrp || unitSelling);
    const unitMrp = Math.max(rawMrp, unitSelling);
    const lineSellingGross = round2(unitSelling * qty);

    let couponShare = 0;
    if (couponDiscount > 0 && rawItemsGross > 0) {
      couponShare = isLast ? round2(remainingCoupon) : round2((couponDiscount * lineSellingGross) / rawItemsGross);
      remainingCoupon = round2(Math.max(0, remainingCoupon - couponShare));
    }

    const lineNetTotal = round2(Math.max(0, lineSellingGross - couponShare));
    // Per-unit discount so (MRP - Discount) * Qty == Total (matching Blinkit PDF format)
    const unitDiscount = round2(Math.max(0, unitMrp - lineNetTotal / qty));

    const cgstPct = round2(gstRate / 2);
    const sgstPct = round2(gstRate / 2);
    const taxableValue = gstRate > 0 ? round2(lineNetTotal / (1 + gstRate / 100)) : lineNetTotal;
    const cgstAmt = gstRate > 0 ? round2((lineNetTotal - taxableValue) / 2) : 0;
    const sgstAmt = gstRate > 0 ? round2(lineNetTotal - taxableValue - cgstAmt) : 0;

    // Ancillary Delivery & other charges sub-row (matching Blinkit PDF composite supply row)
    let ancillaryRow = null;
    if (deliveryFee > 0) {
      const delivShare = isLast
        ? round2(remainingDelivery)
        : (rawItemsGross > 0 ? round2((deliveryFee * lineSellingGross) / rawItemsGross) : 0);
      remainingDelivery = round2(Math.max(0, remainingDelivery - delivShare));

      if (delivShare > 0) {
        const ancTaxable = gstRate > 0 ? round2(delivShare / (1 + gstRate / 100)) : delivShare;
        const ancCgst = gstRate > 0 ? round2((delivShare - ancTaxable) / 2) : 0;
        const ancSgst = gstRate > 0 ? round2(delivShare - ancTaxable - ancCgst) : 0;

        ancillaryRow = {
          description: 'Delivery and other charges',
          taxableValue: ancTaxable,
          cgstPct,
          cgstAmt: ancCgst,
          sgstPct,
          sgstAmt: ancSgst,
          cessPct: 0,
          additionalCess: 0,
          total: delivShare
        };

        totalTaxable = round2(totalTaxable + ancTaxable);
        totalCgst = round2(totalCgst + ancCgst);
        totalSgst = round2(totalSgst + ancSgst);
        totalInvoiceAmount = round2(totalInvoiceAmount + delivShare);

        // Exact precision for Annexure summary
        const exactTaxable = gstRate > 0 ? delivShare / (1 + gstRate / 100) : delivShare;
        const exactHalfTax = gstRate > 0 ? (delivShare - exactTaxable) / 2 : 0;
        const prev = annexureByRate.get(gstRate) || { taxRate: gstRate, cessRate: 0, taxableValue: 0, cgst: 0, sgst: 0, cess: 0 };
        prev.taxableValue = round3(prev.taxableValue + exactTaxable);
        prev.cgst = round3(prev.cgst + exactHalfTax);
        prev.sgst = round3(prev.sgst + exactHalfTax);
        annexureByRate.set(gstRate, prev);
      }
    }

    totalQty += qty;
    totalTaxable = round2(totalTaxable + taxableValue);
    totalCgst = round2(totalCgst + cgstAmt);
    totalSgst = round2(totalSgst + sgstAmt);
    totalInvoiceAmount = round2(totalInvoiceAmount + lineNetTotal);

    const unitLabel = (it.unit || masterProd?.unit || '').trim();
    const cleanName = (it.name || masterProd?.name || 'Grocery Item').trim();
    const fullDescription = `${cleanName}${unitLabel ? ` (${unitLabel})` : ''} (HSN-${hsnCode})`;

    lineItems.push({
      srNo: idx + 1,
      productId: pId,
      upc,
      upcLines: [upc.slice(0, 4), upc.slice(4, 8), upc.slice(8, 12), upc.slice(12)].filter(Boolean),
      name: cleanName,
      unit: unitLabel,
      hsnCode,
      gstRate,
      description: fullDescription,
      mrp: unitMrp,
      discount: unitDiscount,
      qty,
      taxableValue,
      cgstPct,
      cgstAmt,
      sgstPct,
      sgstAmt,
      cessPct: 0,
      additionalCess: 0,
      total: lineNetTotal,
      ancillary: ancillaryRow
    });
  });

  const annexureRows = Array.from(annexureByRate.values()).sort((a, b) => a.taxRate - b.taxRate);
  const annexureTotal = annexureRows.reduce(
    (acc, r) => ({
      taxableValue: round3(acc.taxableValue + r.taxableValue),
      cgst: round3(acc.cgst + r.cgst),
      sgst: round3(acc.sgst + r.sgst),
      cess: 0
    }),
    { taxableValue: 0, cgst: 0, sgst: 0, cess: 0 }
  );

  const invoiceNumber = order.invoiceNumber || `KB522001T27${String(order.id || '1001').replace(/\D/g, '').padStart(6, '0')}`;
  const invoiceDate = formatInvoiceDate(order.invoiceGeneratedAt || order.deliveredAt || order.createdAt);
  const netPayableAfterWallet = Math.max(0, round2(Number(order.grandTotal ?? (totalInvoiceAmount + tip - walletUsed))));
  const totalCustomerOrderValue = round2(totalInvoiceAmount + tip);

  const qrText = `INV:${invoiceNumber}|ORD:${order.id}|GSTIN:${seller.gstin}|DATE:${invoiceDate}|AMT:INR ${totalInvoiceAmount.toFixed(2)}|BUYER:${buyer.name}`;
  const qrSvg = generateQrSvg(qrText, 108);

  return {
    invoiceNumber,
    invoiceDate,
    orderId: order.id,
    orderStatus: (order.orderStatus || order.status || 'PLACED').toUpperCase(),
    createdAt: order.createdAt,
    deliveredAt: order.deliveredAt,
    handoverWithInvoice: Boolean(order.handoverWithInvoice),
    seller,
    buyer,
    lineItems,
    totals: {
      totalQty,
      totalTaxable,
      totalCgst,
      totalSgst,
      totalGst: round2(totalCgst + totalSgst),
      totalCess: 0,
      deliveryFee,
      couponCode: order.couponCode || '',
      couponDiscount,
      tip,
      invoiceTotal: totalInvoiceAmount,
      totalCustomerOrderValue,
      walletUsed,
      netPayableAfterWallet,
      paymentMethod: order.paymentMethod || 'COD',
      paymentStatus: order.paymentStatus || 'PENDING',
      amountInWords: amountToIndianWords(totalInvoiceAmount)
    },
    annexure: {
      natureOfCharge: 'Delivery & handling charge',
      rows: annexureRows,
      total: annexureTotal
    },
    qrText,
    qrSvg
  };
}

function esc(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export function renderBlinkitInvoiceHtml(payload, { autoPrint = false } = {}) {
  const { seller, buyer, lineItems, totals, annexure } = payload;

  const rowsHtml = lineItems
    .map((item) => {
      const mainRow = `
      <tr>
        <td class="c">${item.srNo}</td>
        <td class="upc">${item.upcLines.map(esc).join('<br/>')}</td>
        <td class="desc">${esc(item.description)}</td>
        <td class="r">${item.mrp.toFixed(2)}</td>
        <td class="r">${item.discount.toFixed(2)}</td>
        <td class="c">${item.qty}</td>
        <td class="r">${item.taxableValue.toFixed(2)}</td>
        <td class="r">${item.cgstPct.toFixed(2)}</td>
        <td class="r">${item.cgstAmt.toFixed(2)}</td>
        <td class="r">${item.sgstPct.toFixed(2)}</td>
        <td class="r">${item.sgstAmt.toFixed(2)}</td>
        <td class="r">0.00</td>
        <td class="r">0.00</td>
        <td class="r b">${item.total.toFixed(2)}</td>
      </tr>`;

      if (!item.ancillary) return mainRow;
      const a = item.ancillary;
      const ancRow = `
      <tr class="anc-row">
        <td class="c"></td>
        <td></td>
        <td class="desc">${esc(a.description)}</td>
        <td class="c">-</td>
        <td class="c">-</td>
        <td class="c">-</td>
        <td class="r">${a.taxableValue.toFixed(2)}</td>
        <td class="r">${a.cgstPct.toFixed(2)}</td>
        <td class="r">${a.cgstAmt.toFixed(2)}</td>
        <td class="r">${a.sgstPct.toFixed(2)}</td>
        <td class="r">${a.sgstAmt.toFixed(2)}</td>
        <td class="r">0</td>
        <td class="r">0.00</td>
        <td class="r">${a.total.toFixed(2)}</td>
      </tr>`;
      return mainRow + ancRow;
    })
    .join('');

  const annexureRowsHtml = annexure.rows.length > 0
    ? annexure.rows
        .map(
          (r, i) => `
        <tr>
          ${i === 0 ? `<td class="c" rowspan="${annexure.rows.length}">1</td><td class="c" rowspan="${annexure.rows.length}">${esc(annexure.natureOfCharge)}</td>` : ''}
          <td class="c">${r.taxRate.toFixed(2)}</td>
          <td class="c">0.00</td>
          <td class="c">${r.taxableValue.toFixed(3)}</td>
          <td class="c">${r.cgst.toFixed(3)}</td>
          <td class="c">${r.sgst.toFixed(3)}</td>
          <td class="c">0.000</td>
        </tr>`
        )
        .join('')
    : `
      <tr>
        <td class="c">1</td>
        <td class="c">${esc(annexure.natureOfCharge)} (FREE)</td>
        <td class="c">0.00</td>
        <td class="c">0.00</td>
        <td class="c">0.000</td>
        <td class="c">0.000</td>
        <td class="c">0.000</td>
        <td class="c">0.000</td>
      </tr>`;

  const settlementHtml = (totals.walletUsed > 0 || totals.tip > 0 || totals.paymentMethod)
    ? `<div class="settlement-bar">
        <span><strong>Payment Mode:</strong> ${esc(totals.paymentMethod)} (${esc(totals.paymentStatus)})</span>
        ${totals.couponDiscount > 0 ? `<span><strong>Coupon (${esc(totals.couponCode)}):</strong> -₹${totals.couponDiscount.toFixed(2)}</span>` : ''}
        ${totals.walletUsed > 0 ? `<span><strong>Kirana Cash Wallet Paid:</strong> ₹${totals.walletUsed.toFixed(2)}</span>` : ''}
        ${totals.tip > 0 ? `<span><strong>Rider Tip:</strong> ₹${totals.tip.toFixed(2)}</span>` : ''}
        <span><strong>${totals.paymentMethod === 'COD' && totals.orderStatus !== 'DELIVERED' ? 'COD Amount to Collect' : 'Net Paid / Payable'}:</strong> ₹${totals.netPayableAfterWallet.toFixed(2)}</span>
      </div>`
    : '';

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Tax Invoice - ${esc(payload.invoiceNumber)} (${esc(payload.orderId)})</title>
  <style>
    * { box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif;
      color: #111;
      background: #f3f4f6;
      margin: 0;
      padding: 16px;
      font-size: 11px;
      line-height: 1.35;
    }
    .toolbar {
      max-width: 900px;
      margin: 0 auto 12px auto;
      background: #111827;
      color: #fff;
      padding: 10px 16px;
      border-radius: 10px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
    }
    .toolbar-btn {
      background: #16a34a;
      color: #fff;
      border: none;
      padding: 8px 16px;
      border-radius: 7px;
      font-weight: 800;
      font-size: 12px;
      cursor: pointer;
    }
    .toolbar-btn.secondary {
      background: #374151;
    }
    .page {
      max-width: 900px;
      margin: 0 auto;
      background: #fff;
      padding: 22px;
      box-shadow: 0 6px 24px rgba(0,0,0,0.08);
    }
    .outer-box {
      border: 1.3px solid #111;
    }
    .header-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 14px 18px;
      border-bottom: 1.2px solid #111;
    }
    .brand-logo {
      font-size: 30px;
      font-weight: 900;
      letter-spacing: -1px;
      line-height: 1;
    }
    .brand-logo .k { color: #111827; }
    .brand-logo .g { color: #16a34a; }
    .tax-title {
      font-size: 23px;
      font-weight: 800;
      color: #111;
    }
    .two-col {
      display: flex;
      width: 100%;
      border-bottom: 1.2px solid #111;
    }
    .col-left {
      width: 65%;
      border-right: 1.2px solid #111;
    }
    .col-right {
      width: 35%;
    }
    .pad { padding: 8px 10px; }
    .seller-meta {
      border-top: 1px solid #111;
      padding: 6px 10px;
    }
    .kv-table {
      width: 100%;
      border-collapse: collapse;
    }
    .kv-table td {
      padding: 2px 0;
      vertical-align: top;
      font-size: 11px;
    }
    .kv-table td.k {
      font-weight: 700;
      width: 135px;
    }
    .kv-table td.sep {
      width: 12px;
      text-align: center;
    }
    .qr-box {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: 10px;
      text-align: center;
      height: 100%;
    }
    .inv-no {
      margin-top: 6px;
      font-size: 10.5px;
      font-weight: 600;
    }
    .strip-row {
      padding: 5px 10px;
      border-bottom: 1.2px solid #111;
      font-weight: 700;
      font-size: 11px;
    }
    table.items-tbl {
      width: 100%;
      border-collapse: collapse;
      table-layout: fixed;
    }
    table.items-tbl th, table.items-tbl td {
      border-right: 1px solid #111;
      border-bottom: 1px solid #111;
      padding: 5px 4px;
      vertical-align: top;
      font-size: 10px;
      word-wrap: break-word;
    }
    table.items-tbl th:last-child, table.items-tbl td:last-child {
      border-right: none;
    }
    table.items-tbl th {
      font-weight: 800;
      background: #fafafa;
      text-align: center;
    }
    .c { text-align: center; }
    .r { text-align: right; }
    .b { font-weight: 800; }
    .upc { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 9.2px; text-align: center; line-height: 1.2; }
    .desc { line-height: 1.28; }
    .anc-row td { color: #222; background: #fcfcfc; }
    .total-row td {
      font-weight: 800;
      background: #f9fafb;
      padding: 6px 4px;
    }
    .words-row {
      display: flex;
      padding: 8px 10px;
      border-bottom: 1.2px solid #111;
      gap: 18px;
      align-items: baseline;
    }
    .sig-box {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: flex-end;
      height: 100%;
      padding: 12px 10px 8px 10px;
    }
    .sig-script {
      font-family: "Brush Script MT", "Segoe Script", cursive;
      font-size: 24px;
      color: #1e293b;
      transform: rotate(-8deg);
      margin-bottom: 6px;
    }
    .terms {
      padding: 8px 10px;
      font-size: 10px;
      line-height: 1.4;
    }
    .terms ol {
      margin: 4px 0 0 16px;
      padding: 0;
    }
    .terms li { margin-bottom: 3px; }
    .settlement-bar {
      margin-top: 10px;
      padding: 8px 12px;
      border: 1px dashed #374151;
      background: #f8fafc;
      display: flex;
      flex-wrap: wrap;
      gap: 14px;
      justify-content: space-between;
      font-size: 10.5px;
    }
    .annexure-title {
      margin: 14px 0 6px 0;
      font-weight: 800;
      font-size: 11px;
    }
    table.annex-tbl {
      width: 100%;
      border-collapse: collapse;
      border: 1.2px solid #111;
    }
    table.annex-tbl th, table.annex-tbl td {
      border: 1px solid #111;
      padding: 5px 6px;
      font-size: 10px;
    }
    table.annex-tbl th {
      background: #fafafa;
      font-weight: 800;
    }
    @media print {
      body { background: #fff; padding: 0; }
      .toolbar { display: none !important; }
      .page { box-shadow: none; padding: 0; max-width: 100%; }
      @page { size: A4 portrait; margin: 10mm; }
    }
  </style>
</head>
<body>
  <div class="toolbar">
    <div>
      <strong>Tax Invoice #${esc(payload.invoiceNumber)}</strong>
      <span style="opacity:0.8;margin-left:8px;">Order #${esc(payload.orderId)} • ₹${totals.invoiceTotal.toFixed(2)}</span>
    </div>
    <div style="display:flex;gap:8px;">
      <button class="toolbar-btn" onclick="window.print()">🖨️ Print / Download PDF</button>
      <button class="toolbar-btn secondary" onclick="window.close()">Close</button>
    </div>
  </div>

  <div class="page">
    <div class="outer-box">
      <!-- Brand + Tax Invoice Header -->
      <div class="header-row">
        <div class="brand-logo"><span class="k">kirana</span><span class="g">bazar</span></div>
        <div class="tax-title">Tax Invoice</div>
      </div>

      <!-- Seller & QR Code Section -->
      <div class="two-col">
        <div class="col-left">
          <div class="pad">
            <div style="font-weight:800;margin-bottom:3px;">Sold By / Seller</div>
            <div style="font-weight:800;font-size:11.5px;margin-bottom:2px;">${esc(seller.legalName)}</div>
            <div>${esc(seller.branchTitle)}</div>
            <div>${esc(seller.address)}</div>
            <table class="kv-table" style="margin-top:4px;">
              <tr><td class="k">GSTIN</td><td class="sep">:</td><td>${esc(seller.gstin)}</td></tr>
            </table>
          </div>
          <div class="seller-meta">
            <table class="kv-table">
              <tr><td class="k">FSSAI License Number</td><td class="sep">:</td><td>${esc(seller.fssai)}</td></tr>
              <tr><td class="k">CIN</td><td class="sep">:</td><td>${esc(seller.cin)}</td></tr>
              <tr><td class="k">PAN</td><td class="sep">:</td><td>${esc(seller.pan)}</td></tr>
            </table>
          </div>
        </div>
        <div class="col-right">
          <div class="qr-box">
            ${payload.qrSvg}
            <div class="inv-no">Invoice Number : <strong>${esc(payload.invoiceNumber)}</strong></div>
          </div>
        </div>
      </div>

      <!-- Buyer & Order Metadata Section -->
      <div class="two-col">
        <div class="col-left pad">
          <div style="font-weight:800;margin-bottom:3px;">Invoice To</div>
          <table class="kv-table">
            <tr><td class="k" style="width:90px;">Name</td><td class="sep">:</td><td><strong>${esc(buyer.name)}</strong>${buyer.phone ? ` (${esc(buyer.phone)})` : ''}</td></tr>
            <tr><td class="k" style="width:90px;">Address</td><td class="sep">:</td><td>${esc(buyer.address)}</td></tr>
            <tr><td class="k" style="width:90px;">Pin code</td><td class="sep">:</td><td>${esc(buyer.pincode)}</td></tr>
            <tr><td class="k" style="width:90px;">State</td><td class="sep">:</td><td>${esc(buyer.state)}</td></tr>
          </table>
        </div>
        <div class="col-right pad">
          <table class="kv-table">
            <tr><td class="k" style="width:92px;">Order Id</td><td class="sep">:</td><td><strong>${esc(payload.orderId)}</strong></td></tr>
            <tr><td class="k" style="width:92px;">Invoice Date</td><td class="sep">:</td><td>${esc(payload.invoiceDate)}</td></tr>
            <tr><td class="k" style="width:92px;">Place of Supply</td><td class="sep">:</td><td>${esc(buyer.placeOfSupply)}</td></tr>
            <tr><td class="k" style="width:92px;">Payment Mode</td><td class="sep">:</td><td>${esc(totals.paymentMethod)}</td></tr>
          </table>
        </div>
      </div>

      <!-- Line Items Tax Table (Exact 14 Blinkit Columns) -->
      <table class="items-tbl">
        <colgroup>
          <col style="width:4%" />
          <col style="width:6.5%" />
          <col style="width:20.5%" />
          <col style="width:7%" />
          <col style="width:7%" />
          <col style="width:4.5%" />
          <col style="width:8.5%" />
          <col style="width:6%" />
          <col style="width:7%" />
          <col style="width:6%" />
          <col style="width:7%" />
          <col style="width:5%" />
          <col style="width:4%" />
          <col style="width:7%" />
        </colgroup>
        <thead>
          <tr>
            <th>Sr. no</th>
            <th>UPC</th>
            <th>Item Description</th>
            <th>MRP</th>
            <th>Discount</th>
            <th>Qty.</th>
            <th>Taxable Value</th>
            <th>CGST (%)</th>
            <th>CGST (INR)</th>
            <th>SGST (%)</th>
            <th>SGST (INR)</th>
            <th>Cess (%)</th>
            <th>Addl. Cess</th>
            <th>Total</th>
          </tr>
        </thead>
        <tbody>
          ${rowsHtml}
          <tr class="total-row">
            <td colspan="5">Total</td>
            <td class="c">${totals.totalQty}</td>
            <td class="r">${totals.totalTaxable.toFixed(2)}</td>
            <td></td>
            <td class="r">${totals.totalCgst.toFixed(2)}</td>
            <td></td>
            <td class="r">${totals.totalSgst.toFixed(2)}</td>
            <td></td>
            <td class="r">0.00</td>
            <td class="r">${totals.invoiceTotal.toFixed(2)}</td>
          </tr>
        </tbody>
      </table>

      <!-- Amount in Words -->
      <div class="words-row">
        <div style="font-weight:800;min-width:95px;">Amount in Words:</div>
        <div style="font-weight:600;">${esc(totals.amountInWords)}</div>
      </div>

      <!-- Company Footer & Authorised Signatory -->
      <div class="two-col">
        <div class="col-left pad">
          <div style="font-weight:800;margin-bottom:8px;">${esc(seller.legalName)} (${esc(seller.storeName)})</div>
          <table class="kv-table">
            <tr>
              <td class="k" style="width:70px;">GSTIN</td>
              <td style="width:140px;">${esc(seller.gstin)}</td>
              <td class="k" style="width:140px;">FSSAI License Number</td>
              <td>${esc(seller.fssai)}</td>
            </tr>
            <tr>
              <td class="k">CIN</td>
              <td>${esc(seller.cin)}</td>
              <td class="k">PAN</td>
              <td>${esc(seller.pan)}</td>
            </tr>
          </table>
        </div>
        <div class="col-right">
          <div class="sig-box">
            <div class="sig-script">KiranaBazar</div>
            <div style="font-size:10px;font-weight:700;">Authorised Signatory</div>
          </div>
        </div>
      </div>

      <!-- Reverse Charge -->
      <div class="strip-row">Whether the tax is payable on reverse charge - No</div>

      <!-- Terms & Conditions -->
      <div class="terms">
        <div style="font-weight:800;">Terms &amp; Conditions:</div>
        <ol>
          <li>If you have any issues or queries in respect of your order, please contact customer support through the Kirana Bazar app or store helpdesk.</li>
          <li>In case you need more information about seller's FSSAI status, please visit https://foscos.fssai.gov.in/ and use the FBO search option with the FSSAI License / Registration number.</li>
          <li>Please note that we never ask for bank account details such as CVV, account number, UPI Pin, etc. across our support channels. For your safety please do not share these details with anyone.</li>
          <li>MRP displayed on the platform is as printed on the product package. Actual payable amount reflects applicable store offers, discounts, and GST rates.</li>
          <li>Delivery &amp; other charges are ancillary to the principal supply of items/goods, wherever applicable.</li>
        </ol>
      </div>
    </div>

    ${settlementHtml}

    <!-- Annexure Table -->
    <div class="annexure-title">Annexure</div>
    <table class="annex-tbl">
      <thead>
        <tr>
          <th>S.No.</th>
          <th>Nature of charge</th>
          <th>Tax Rate (%)</th>
          <th>Cess Rate (%)</th>
          <th>Taxable Value</th>
          <th>CGST</th>
          <th>SGST</th>
          <th>Cess</th>
        </tr>
      </thead>
      <tbody>
        ${annexureRowsHtml}
        <tr style="font-weight:800;background:#f9fafb;">
          <td colspan="4" class="r">Total</td>
          <td class="c">${annexure.total.taxableValue.toFixed(3)}</td>
          <td class="c">${annexure.total.cgst.toFixed(3)}</td>
          <td class="c">${annexure.total.sgst.toFixed(3)}</td>
          <td class="c">0.000</td>
        </tr>
      </tbody>
    </table>
  </div>
  ${autoPrint ? '<script>window.addEventListener("load", () => setTimeout(() => window.print(), 250));</script>' : ''}
</body>
</html>`;
}
