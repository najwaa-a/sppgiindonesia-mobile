class SupabaseTables {
  // Tabel Entitas & Pengguna
  static const String profiles = 'profiles'; // profil user & role (kitchen / supplier)
  static const String users = 'Users'; // master user ERP
  static const String contacts = 'contacts'; // data supplier & mitra dapur

  // Tabel Katalog, Satuan & Bahan Pangan
  static const String products = 'products'; // daftar bahan pangan & menu
  static const String categories = 'categories'; // kategori bahan baku
  static const String units = 'units'; // satuan ukuran (Kg, Ltr, Pcs)

  // Tabel Transaksi & Logistik ERP
  static const String transactions = 'transactions'; // induk transaksi PO, pembelian & pengiriman
  static const String purchaseLines = 'purchase_lines'; // rincian item barang pada transaksi PO
  static const String shipmentConfirmations = 'shipment_confirmations'; // berita acara penerimaan barang

  // Tabel Produksi & Resep Dapur
  static const String mfgRecipes = 'mfg_recipes'; // formula resep & porsi masak
  static const String mfgRecipeIngredients = 'mfg_recipe_ingredients'; // komposisi bahan resep

  // Alias kompatibilitas untuk layar lain yang belum dimigrasi
  static const String purchaseOrders = 'transactions';
  static const String purchaseOrderItems = 'purchase_lines';
  static const String shipments = 'transactions';
  static const String receiptConfirmations = 'shipment_confirmations';

  // Storage Buckets Supabase
  static const String bucketProofOfDelivery = 'proof_of_delivery'; // foto timbangan serah terima
  static const String bucketProductImages = 'product_images'; // foto bahan pangan
}