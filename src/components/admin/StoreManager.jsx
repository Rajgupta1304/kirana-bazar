import React, { useState, useEffect } from 'react';
import { Store, MapPin, CheckCircle, XCircle, Plus, Users } from 'lucide-react';
import { apiClient } from '../../api/client';

export default function StoreManager({ onRefresh }) {
  const [stores, setStores] = useState([]);
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [formData, setFormData] = useState({
    name: '',
    address: '',
    legalName: 'KIRANA BAZAR COMMERCE PRIVATE LIMITED',
    gstin: '06AAFCK9846E1ZF',
    fssai: '10826005001354',
    cin: 'U74140HR2024PTC055568',
    pan: 'AAFCK9846E',
    state: 'Haryana',
    pincode: '122001',
    active: true
  });
  const [editingId, setEditingId] = useState(null);
  const [errorMsg, setErrorMsg] = useState('');

  const fetchStores = async () => {
    try {
      const data = await apiClient.getStores();
      if (Array.isArray(data)) setStores(data);
    } catch (e) {
      console.error(e);
    }
  };

  useEffect(() => {
    fetchStores();
  }, []);

  const handleOpenModal = (store = null) => {
    if (store) {
      setEditingId(store.id);
      setFormData({
        name: store.name || '',
        address: store.address?.line1 || store.address || '',
        legalName: store.legalName || 'KIRANA BAZAR COMMERCE PRIVATE LIMITED',
        gstin: store.gstin || '06AAFCK9846E1ZF',
        fssai: store.fssai || '10826005001354',
        cin: store.cin || 'U74140HR2024PTC055568',
        pan: store.pan || 'AAFCK9846E',
        state: store.state || 'Haryana',
        pincode: store.pincode || '122001',
        active: store.active !== false
      });
    } else {
      setEditingId(null);
      setFormData({
        name: '',
        address: '',
        legalName: 'KIRANA BAZAR COMMERCE PRIVATE LIMITED',
        gstin: '06AAFCK9846E1ZF',
        fssai: '10826005001354',
        cin: 'U74140HR2024PTC055568',
        pan: 'AAFCK9846E',
        state: 'Haryana',
        pincode: '122001',
        active: true
      });
    }
    setErrorMsg('');
    setIsModalOpen(true);
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    try {
      const res = editingId
        ? await apiClient.updateStore(editingId, formData)
        : await apiClient.createStore(formData);
      if (res?.error) throw new Error(res.error);
      await fetchStores();
      onRefresh?.();
      setIsModalOpen(false);
    } catch (err) {
      setErrorMsg(err.message);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-gray-900 tracking-tight">Store Management</h1>
          <p className="text-xs text-gray-500">Manage dark-store physical locations</p>
        </div>
        <button
          onClick={() => handleOpenModal()}
          className="px-4 py-2 bg-green-700 hover:bg-green-800 text-white rounded-xl font-extrabold text-xs shadow-lg shadow-green-700/20 flex items-center gap-2 transition"
        >
          <Plus className="w-4 h-4" />
          <span>Add New Store</span>
        </button>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {stores.map(store => (
          <div key={store.id} className="bg-white p-5 rounded-2xl border border-gray-100 shadow-sm flex flex-col justify-between">
            <div>
              <div className="flex justify-between items-start mb-3">
                <div className="w-10 h-10 rounded-xl bg-amber-100 text-amber-700 flex items-center justify-center">
                  <Store className="w-5 h-5" />
                </div>
                <span className={`px-2 py-1 rounded-md text-[10px] font-bold ${store.active ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                  {store.active ? 'ACTIVE' : 'SUSPENDED'}
                </span>
              </div>
              <h3 className="font-extrabold text-gray-900 text-lg">{store.name}</h3>
              <p className="text-xs text-gray-500 mt-1 flex items-center gap-1">
                <MapPin className="w-3 h-3" /> {store.address?.line1 || store.address}
              </p>
              <p className="text-xs text-gray-400 mt-1 flex items-center gap-1">
                <Users className="w-3 h-3" /> ID: {store.id}
              </p>
              <div className="mt-2.5 pt-2.5 border-t border-gray-100 text-[11px] text-gray-500 space-y-0.5">
                <div><span className="font-bold text-gray-700">GSTIN:</span> {store.gstin || '06AAFCK9846E1ZF'}</div>
                <div><span className="font-bold text-gray-700">FSSAI:</span> {store.fssai || '10826005001354'}</div>
              </div>
            </div>
            
            <button
              onClick={() => handleOpenModal(store)}
              className="mt-4 w-full py-2 border border-gray-200 rounded-xl text-xs font-bold text-gray-700 hover:bg-gray-50 transition"
            >
              Edit Store Details
            </button>
          </div>
        ))}
      </div>

      {isModalOpen && (
        <div className="fixed inset-0 z-50 bg-black/60 backdrop-blur-sm flex justify-center items-center p-4">
          <div className="bg-white max-w-lg w-full max-h-[88vh] overflow-y-auto rounded-3xl p-6 shadow-2xl space-y-4">
            <h3 className="font-black text-lg text-gray-900">{editingId ? 'Edit Store & Tax Invoice Settings' : 'Create New Store'}</h3>
            {errorMsg && <div className="text-red-600 text-xs font-bold">{errorMsg}</div>}
            
            <form onSubmit={handleSubmit} className="space-y-3.5 text-xs">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <label className="font-bold text-gray-700 block mb-1">Store / Branch Name *</label>
                  <input
                    type="text"
                    required
                    value={formData.name}
                    onChange={e => setFormData({ ...formData, name: e.target.value })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none"
                  />
                </div>
                <div>
                  <label className="font-bold text-gray-700 block mb-1">Seller Legal Entity Name</label>
                  <input
                    type="text"
                    value={formData.legalName}
                    onChange={e => setFormData({ ...formData, legalName: e.target.value })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none"
                  />
                </div>
              </div>
              <div>
                <label className="font-bold text-gray-700 block mb-1">Full Store Address (Printed on Tax Invoice) *</label>
                <input
                  type="text"
                  required
                  value={formData.address}
                  onChange={e => setFormData({ ...formData, address: e.target.value })}
                  className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none"
                />
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="font-bold text-gray-700 block mb-1">GSTIN</label>
                  <input
                    type="text"
                    value={formData.gstin}
                    onChange={e => setFormData({ ...formData, gstin: e.target.value.toUpperCase() })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none font-mono"
                  />
                </div>
                <div>
                  <label className="font-bold text-gray-700 block mb-1">FSSAI License No.</label>
                  <input
                    type="text"
                    value={formData.fssai}
                    onChange={e => setFormData({ ...formData, fssai: e.target.value })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none font-mono"
                  />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="font-bold text-gray-700 block mb-1">CIN</label>
                  <input
                    type="text"
                    value={formData.cin}
                    onChange={e => setFormData({ ...formData, cin: e.target.value.toUpperCase() })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none font-mono"
                  />
                </div>
                <div>
                  <label className="font-bold text-gray-700 block mb-1">PAN</label>
                  <input
                    type="text"
                    value={formData.pan}
                    onChange={e => setFormData({ ...formData, pan: e.target.value.toUpperCase() })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none font-mono"
                  />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="font-bold text-gray-700 block mb-1">State (Place of Supply)</label>
                  <input
                    type="text"
                    value={formData.state}
                    onChange={e => setFormData({ ...formData, state: e.target.value })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none"
                  />
                </div>
                <div>
                  <label className="font-bold text-gray-700 block mb-1">Pin Code</label>
                  <input
                    type="text"
                    value={formData.pincode}
                    onChange={e => setFormData({ ...formData, pincode: e.target.value })}
                    className="w-full p-2.5 bg-gray-50 border border-gray-200 rounded-xl outline-none"
                  />
                </div>
              </div>
              <div className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={formData.active}
                  onChange={e => setFormData({ ...formData, active: e.target.checked })}
                />
                <label className="font-bold text-gray-700">Store is Active</label>
              </div>
              
              <div className="flex gap-2 pt-2">
                <button type="button" onClick={() => setIsModalOpen(false)} className="flex-1 py-2.5 bg-gray-100 text-gray-700 font-bold rounded-xl">Cancel</button>
                <button type="submit" className="flex-1 py-2.5 bg-green-700 text-white font-extrabold rounded-xl shadow">{editingId ? 'Save Store & Tax Details' : 'Create Store'}</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
