import React, { useState, useEffect } from 'react';
import { Ticket, Plus, Trash2, CheckCircle2, XCircle, Percent, IndianRupee } from 'lucide-react';
import { apiClient } from '../../api/client';

export default function CouponManager() {
  const [coupons, setCoupons] = useState([]);
  const [loading, setLoading] = useState(true);
  const [form, setForm] = useState({
    code: '',
    title: '',
    description: '',
    discountType: 'FLAT',
    discountValue: 50,
    maxDiscount: 0,
    minOrderAmount: 199
  });
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  const loadCoupons = async () => {
    setLoading(true);
    try {
      const data = await apiClient.getAllCoupons();
      if (Array.isArray(data)) setCoupons(data);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadCoupons();
  }, []);

  const handleCreate = async (e) => {
    e.preventDefault();
    setError('');
    if (!form.code.trim() || !form.title.trim()) return;
    setSaving(true);
    try {
      const res = await apiClient.createCoupon({
        ...form,
        code: form.code.trim().toUpperCase(),
        discountValue: Number(form.discountValue),
        maxDiscount: Number(form.maxDiscount) || 0,
        minOrderAmount: Number(form.minOrderAmount) || 0
      });
      if (res?.error) {
        setError(res.error);
      } else {
        setForm({
          code: '',
          title: '',
          description: '',
          discountType: 'FLAT',
          discountValue: 50,
          maxDiscount: 0,
          minOrderAmount: 199
        });
        await loadCoupons();
      }
    } finally {
      setSaving(false);
    }
  };

  const handleToggle = async (coupon) => {
    await apiClient.updateCoupon(coupon.id, { isActive: !coupon.isActive });
    await loadCoupons();
  };

  const handleDelete = async (coupon) => {
    if (!window.confirm(`Delete coupon ${coupon.code}?`)) return;
    await apiClient.deleteCoupon(coupon.id);
    await loadCoupons();
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="flex items-center gap-2">
          <h1 className="text-2xl font-black text-gray-900 tracking-tight">Coupons & Promo Codes</h1>
          <span className="px-2.5 py-1 bg-amber-100 text-amber-800 rounded-lg text-xs font-black flex items-center gap-1 border border-amber-200">
            <Ticket className="w-3.5 h-3.5" /> Blinkit-Style Promos
          </span>
        </div>
        <p className="text-xs text-gray-500">Create flat or percentage promo codes redeemable directly in the Customer App checkout</p>
      </div>

      {/* Create Coupon Form */}
      <form onSubmit={handleCreate} className="bg-white rounded-2xl p-5 border border-gray-100 shadow-sm space-y-4 max-w-3xl">
        <h3 className="font-extrabold text-sm text-gray-900 flex items-center gap-2">
          <Plus className="w-4 h-4 text-green-700" /> Create New Promo Code
        </h3>
        {error && <div className="p-2.5 rounded-xl bg-red-50 border border-red-200 text-red-700 text-xs font-bold">{error}</div>}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 text-xs">
          <div>
            <label className="font-bold text-gray-700 block mb-1">Coupon Code *</label>
            <input
              type="text"
              required
              placeholder="e.g. SAVE50"
              value={form.code}
              onChange={(e) => setForm({ ...form, code: e.target.value.toUpperCase().replace(/\s+/g, '') })}
              className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-black uppercase tracking-wider outline-none focus:border-green-600"
            />
          </div>
          <div>
            <label className="font-bold text-gray-700 block mb-1">Title *</label>
            <input
              type="text"
              required
              placeholder="e.g. Flat ₹50 OFF"
              value={form.title}
              onChange={(e) => setForm({ ...form, title: e.target.value })}
              className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-medium outline-none focus:border-green-600"
            />
          </div>
          <div>
            <label className="font-bold text-gray-700 block mb-1">Discount Type</label>
            <select
              value={form.discountType}
              onChange={(e) => setForm({ ...form, discountType: e.target.value })}
              className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-bold outline-none focus:border-green-600"
            >
              <option value="FLAT">Flat Amount (₹)</option>
              <option value="PERCENT">Percentage (%)</option>
            </select>
          </div>
          <div>
            <label className="font-bold text-gray-700 block mb-1">
              {form.discountType === 'PERCENT' ? 'Discount (%)' : 'Discount (₹)'} *
            </label>
            <input
              type="number"
              min="1"
              required
              value={form.discountValue}
              onChange={(e) => setForm({ ...form, discountValue: e.target.value })}
              className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-bold outline-none focus:border-green-600"
            />
          </div>
          <div>
            <label className="font-bold text-gray-700 block mb-1">Min Order Amount (₹)</label>
            <input
              type="number"
              min="0"
              value={form.minOrderAmount}
              onChange={(e) => setForm({ ...form, minOrderAmount: e.target.value })}
              className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-bold outline-none focus:border-green-600"
            />
          </div>
          {form.discountType === 'PERCENT' && (
            <div>
              <label className="font-bold text-gray-700 block mb-1">Max Discount Cap (₹)</label>
              <input
                type="number"
                min="0"
                value={form.maxDiscount}
                onChange={(e) => setForm({ ...form, maxDiscount: e.target.value })}
                className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl font-bold outline-none focus:border-green-600"
              />
            </div>
          )}
        </div>
        <div className="flex flex-wrap gap-2 items-center">
          <input
            type="text"
            placeholder="Short description shown to customer (optional)"
            value={form.description}
            onChange={(e) => setForm({ ...form, description: e.target.value })}
            className="flex-1 min-w-[220px] p-2.5 bg-gray-50 border border-gray-200 rounded-xl text-xs outline-none focus:border-green-600"
          />
          <button
            type="submit"
            disabled={saving}
            className="px-5 py-2.5 bg-green-700 hover:bg-green-800 disabled:opacity-60 text-white text-xs font-extrabold rounded-xl shadow flex items-center gap-1.5"
          >
            <Plus className="w-4 h-4" /> {saving ? 'Creating...' : 'Create Coupon'}
          </button>
        </div>
      </form>

      {/* Coupons Grid */}
      {loading ? (
        <div className="text-xs text-gray-500 font-semibold">Loading coupons...</div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {coupons.map((c) => (
            <div key={c.id} className="bg-white rounded-2xl p-4 border border-gray-100 shadow-sm flex flex-col justify-between gap-3">
              <div className="flex items-start justify-between gap-2">
                <div>
                  <div className="flex items-center gap-2">
                    <span className="px-2.5 py-1 rounded-lg bg-amber-50 border border-amber-300 text-amber-900 font-black text-xs tracking-wider">
                      {c.code}
                    </span>
                    <span className={`px-2 py-0.5 rounded-full text-[10px] font-extrabold ${c.isActive ? 'bg-green-100 text-green-700' : 'bg-gray-100 text-gray-500'}`}>
                      {c.isActive ? 'ACTIVE' : 'PAUSED'}
                    </span>
                  </div>
                  <h4 className="font-extrabold text-sm text-gray-900 mt-2">{c.title}</h4>
                  {c.description && <p className="text-xs text-gray-500 mt-0.5">{c.description}</p>}
                </div>
                <div className="w-9 h-9 rounded-xl bg-green-50 text-green-700 flex items-center justify-center shrink-0">
                  {c.discountType === 'PERCENT' ? <Percent className="w-4 h-4" /> : <IndianRupee className="w-4 h-4" />}
                </div>
              </div>

              <div className="flex items-center justify-between text-[11px] text-gray-500 border-t pt-2.5">
                <div className="space-x-2 font-semibold">
                  <span>Min ₹{c.minOrderAmount || 0}</span>
                  <span>•</span>
                  <span>Used {c.usageCount || 0}×</span>
                </div>
                <div className="flex items-center gap-1">
                  <button
                    onClick={() => handleToggle(c)}
                    className="p-1.5 rounded-lg hover:bg-gray-100 text-gray-600"
                    title={c.isActive ? 'Pause coupon' : 'Activate coupon'}
                  >
                    {c.isActive ? <XCircle className="w-4 h-4 text-amber-600" /> : <CheckCircle2 className="w-4 h-4 text-green-600" />}
                  </button>
                  <button
                    onClick={() => handleDelete(c)}
                    className="p-1.5 rounded-lg hover:bg-red-50 text-gray-400 hover:text-red-600"
                    title="Delete coupon"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
