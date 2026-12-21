import React, { useState, useRef } from 'react';
import { Plus, Tags, Trash2, Upload, X, Image as ImageIcon } from 'lucide-react';
import { optimizeImageFile } from '../../utils/imageOptimizer';

export default function CategoryManager({ categories, items, onAddCategory, onDeleteCategory, currentUser }) {
  const [newCatName, setNewCatName] = useState('');
  const [newCatIcon, setNewCatIcon] = useState('🍎');
  const [newCatImage, setNewCatImage] = useState('');
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef(null);

  const visibleCategories = categories; // Categories are now global master data

  const handleIconFileChange = async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setIsUploading(true);
    try {
      const isSvg = file.type === 'image/svg+xml' || file.name.toLowerCase().endsWith('.svg');
      if (isSvg) {
        const reader = new FileReader();
        reader.onload = (ev) => {
          setNewCatImage(ev.target?.result || '');
          setIsUploading(false);
        };
        reader.onerror = () => setIsUploading(false);
        reader.readAsDataURL(file);
        return;
      }
      const { dataUrl } = await optimizeImageFile(file, 256, 256, 0.9);
      if (dataUrl) setNewCatImage(dataUrl);
    } catch (err) {
      console.error('Failed to process category icon:', err);
    } finally {
      setIsUploading(false);
      if (fileInputRef.current) fileInputRef.current.value = '';
    }
  };

  const handleSubmit = (e) => {
    e.preventDefault();
    if (!newCatName.trim()) return;
    onAddCategory({
      name: newCatName.trim(),
      icon: newCatIcon || '🛍️',
      image: newCatImage
    });
    setNewCatName('');
    setNewCatIcon('🍎');
    setNewCatImage('');
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="flex items-center gap-2">
          <h1 className="text-2xl font-black text-gray-900 tracking-tight">Master Food Categories</h1>
          <span className="px-2.5 py-1 bg-purple-100 text-purple-800 rounded-lg text-xs font-black flex items-center gap-1 border border-purple-200">
            <Tags className="w-3.5 h-3.5" /> Global Master Data
          </span>
        </div>
        <p className="text-xs text-gray-500">Organize store items into customer navigation categories</p>
      </div>

      {/* Add Category Card */}
      <div className="bg-white rounded-2xl p-5 border border-gray-100 shadow-sm space-y-4 max-w-2xl">
        <h3 className="font-extrabold text-sm text-gray-900 flex items-center gap-2">
          <Tags className="w-4 h-4 text-green-700" />
          Create New Global Category
        </h3>

        <form onSubmit={handleSubmit} className="space-y-3 text-xs">
          <div className="flex flex-wrap sm:flex-nowrap gap-2 items-center">
            {/* Uploaded icon preview OR emoji input */}
            {newCatImage ? (
              <div className="relative w-12 h-11 rounded-xl border border-green-300 bg-green-50 flex items-center justify-center overflow-hidden shrink-0">
                <img src={newCatImage} alt="Icon preview" className="w-full h-full object-cover" />
                <button
                  type="button"
                  onClick={() => setNewCatImage('')}
                  className="absolute -top-1 -right-1 w-4 h-4 bg-red-600 text-white rounded-full flex items-center justify-center shadow hover:bg-red-700"
                  title="Remove uploaded icon"
                >
                  <X className="w-2.5 h-2.5" />
                </button>
              </div>
            ) : (
              <input
                type="text"
                placeholder="🍎"
                title="Emoji icon (or upload an icon image)"
                value={newCatIcon}
                onChange={(e) => setNewCatIcon(e.target.value)}
                className="w-14 h-11 p-2 bg-gray-50 border border-gray-200 rounded-xl text-center text-base outline-none focus:border-green-600 shrink-0"
              />
            )}

            {/* Upload icon button */}
            <input
              ref={fileInputRef}
              type="file"
              accept="image/*"
              onChange={handleIconFileChange}
              className="hidden"
            />
            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              disabled={isUploading}
              className="h-11 px-3 bg-gray-50 hover:bg-green-50 text-gray-700 hover:text-green-700 border border-gray-200 hover:border-green-300 font-bold rounded-xl flex items-center gap-1.5 transition shrink-0"
              title="Upload category icon image (PNG, JPG, WebP, SVG)"
            >
              <Upload className="w-3.5 h-3.5" />
              {isUploading ? 'Uploading...' : (newCatImage ? 'Change Icon' : 'Upload Icon')}
            </button>

            <input
              type="text"
              required
              placeholder="Category Name (e.g. Organic Fruits)"
              value={newCatName}
              onChange={(e) => setNewCatName(e.target.value)}
              className="flex-1 min-w-[180px] h-11 px-3 bg-gray-50 border border-gray-200 rounded-xl outline-none focus:border-green-600 font-medium"
            />

            <button
              type="submit"
              disabled={isUploading}
              className="h-11 px-4 bg-green-700 hover:bg-green-800 disabled:opacity-60 text-white font-extrabold rounded-xl shadow shadow-green-700/20 flex items-center gap-1 shrink-0"
            >
              <Plus className="w-4 h-4" /> Add
            </button>
          </div>

          <p className="text-[11px] text-gray-400 flex items-center gap-1">
            <ImageIcon className="w-3 h-3" />
            Upload a custom icon image (PNG, JPG, WebP, SVG) or use an emoji icon.
          </p>
        </form>
      </div>

      {/* Categories Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4">
        {visibleCategories.map((cat) => {
          const count = items.filter(i => i.categoryId === cat.id).length;

          return (
            <div key={cat.id} className="bg-white rounded-2xl p-4 border border-gray-100 shadow-sm flex items-center justify-between hover:shadow-md transition">
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-gray-100 flex items-center justify-center text-xl shadow-inner overflow-hidden shrink-0">
                  {cat.image ? (
                    <img src={cat.image} alt={cat.name} className="w-full h-full object-cover" />
                  ) : (
                    cat.icon || '🛍️'
                  )}
                </div>
                <div className="min-w-0">
                  <h4 className="font-extrabold text-xs text-gray-900 truncate">{cat.name}</h4>
                  <p className="text-[11px] text-gray-500 font-semibold">{count} in your store</p>
                </div>
              </div>

              <button
                onClick={() => {
                  if (confirm(`Delete category ${cat.name}?`)) {
                    onDeleteCategory(cat.id);
                  }
                }}
                className="p-2 text-gray-400 hover:text-red-600 rounded-lg transition shrink-0"
                title="Delete category"
              >
                <Trash2 className="w-4 h-4" />
              </button>
            </div>
          );
        })}
      </div>

    </div>
  );
}
