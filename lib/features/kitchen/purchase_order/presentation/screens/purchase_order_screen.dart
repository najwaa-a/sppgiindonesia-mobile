import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/utils/formatters.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';

/// Item bahan dalam draf Purchase Order
class PoDraftItem {
  final int productId;
  final int? variationId;
  final String name;
  final String unit;
  double quantity;
  double unitPrice;

  PoDraftItem({
    required this.productId,
    this.variationId,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
  });

  double get subtotal => quantity * unitPrice;
}

/// Penyimpanan sementara keranjang PO lintas halaman (Katalog -> Buat PO)
class PoDraftCart {
  static final List<PoDraftItem> items = [];

  static void addOrIncrement({
    required int productId,
    int? variationId,
    required String name,
    required String unit,
    double quantity = 1,
    double unitPrice = 0,
  }) {
    final idx = items.indexWhere((e) => e.productId == productId);
    if (idx >= 0) {
      items[idx].quantity += quantity;
      if (unitPrice > 0 && items[idx].unitPrice == 0) {
        items[idx].unitPrice = unitPrice;
      }
    } else {
      items.add(
        PoDraftItem(
          productId: productId,
          variationId: variationId,
          name: name,
          unit: unit,
          quantity: quantity,
          unitPrice: unitPrice,
        ),
      );
    }
  }

  static void clear() => items.clear();
}

class _SupplierOption {
  final int id;
  final String name;

  const _SupplierOption({required this.id, required this.name});
}

class _ProductOption {
  final int id;
  final int? variationId;
  final String name;
  final String unit;
  final double defaultPrice;

  const _ProductOption({
    required this.id,
    this.variationId,
    required this.name,
    required this.unit,
    required this.defaultPrice,
  });
}

/// Layar Pembuatan Purchase Order (PO) Bahan Dapur terhubung Supabase
class PurchaseOrderScreen extends StatefulWidget {
  const PurchaseOrderScreen({super.key});

  @override
  State<PurchaseOrderScreen> createState() => _PurchaseOrderScreenState();
}

class _PurchaseOrderScreenState extends State<PurchaseOrderScreen> {
  bool _isLoadingMaster = true;
  bool _isSubmitting = false;

  List<_SupplierOption> _suppliers = [];
  List<_ProductOption> _products = [];

  int? _selectedSupplierId;
  String _deliveryTime = 'Subuh (04.30 WIB)';
  String _paymentMethod = 'Pembayaran Penuh';

  @override
  void initState() {
    super.initState();
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
    if (!SupabaseService.isInitialized) {
      setState(() => _isLoadingMaster = false);
      return;
    }

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.contacts)
            .select('id, supplier_business_name, name, type')
            .eq('type', 'supplier')
            .order('id', ascending: true),
        client
            .from(SupabaseTables.products)
            .select('*')
            .order('id', ascending: true),
        client.from(SupabaseTables.units).select('id, short_name, actual_name'),
      ]);

      final contactRows = List.from(results[0] as List);
      final productRows = List.from(results[1] as List);
      final unitRows = List.from(results[2] as List);

      // Opsional: ambil variasi harga beli dari tabel variations jika tersedia
      final variationByProduct = <int, Map<String, dynamic>>{};
      try {
        final varRows = List.from(await client.from('variations').select('*'));
        for (final v in varRows) {
          final prodId = _toInt(v['product_id']);
          if (prodId != null && !variationByProduct.containsKey(prodId)) {
            variationByProduct[prodId] = v;
          }
        }
      } catch (_) {}

      final unitMap = <int, String>{};
      for (final u in unitRows) {
        final id = _toInt(u['id']);
        if (id != null) {
          final shortName = (u['short_name'] ?? '').toString().trim();
          final actualName = (u['actual_name'] ?? '').toString().trim();
          unitMap[id] = shortName.isNotEmpty
              ? shortName
              : (actualName.isNotEmpty ? actualName : 'Unit');
        }
      }

      final suppliers = contactRows.map((c) {
        final id = _toInt(c['id']) ?? 0;
        final business = (c['supplier_business_name'] ?? '').toString().trim();
        final person = (c['name'] ?? '').toString().trim();
        final label = business.isNotEmpty
            ? business
            : (person.isNotEmpty ? person : 'Supplier #$id');
        return _SupplierOption(id: id, name: label);
      }).toList();

      final products = productRows.map((p) {
        final id = _toInt(p['id']) ?? 0;
        final name = (p['name'] ?? 'Bahan #$id').toString();
        final unitId = _toInt(p['unit_id']);
        final unitLabel = unitId != null ? (unitMap[unitId] ?? 'Kg') : 'Kg';

        final variation = variationByProduct[id];
        final variationId = _toInt(variation?['id']);
        final rawPrice =
            variation?['default_purchase_price'] ??
            variation?['dpp_inc_tax'] ??
            variation?['default_sell_price'] ??
            p['purchase_price'] ??
            p['default_purchase_price'] ??
            p['price'] ??
            0;

        return _ProductOption(
          id: id,
          variationId: variationId,
          name: name,
          unit: unitLabel,
          defaultPrice: _toDouble(rawPrice),
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _suppliers = suppliers;
        _products = products;
        if (_suppliers.isNotEmpty) {
          _selectedSupplierId = _suppliers.first.id;
        }
        _isLoadingMaster = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMaster = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data supplier/bahan: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  double get _totalEstimate =>
      PoDraftCart.items.fold(0.0, (sum, item) => sum + item.subtotal);

  Future<void> _showAddItemDialog() async {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada master produk di database.')),
      );
      return;
    }

    _ProductOption selectedProduct = _products.first;
    final qtyController = TextEditingController(text: '10');
    final priceController = TextEditingController(
      text: selectedProduct.defaultPrice > 0
          ? selectedProduct.defaultPrice.toInt().toString()
          : '',
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tambah Item Bahan ke PO',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: selectedProduct.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Bahan Pangan',
                    ),
                    items: _products
                        .map(
                          (p) => DropdownMenuItem<int>(
                            value: p.id,
                            child: Text(
                              '${p.name} (${p.unit})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      final found = _products.firstWhere((p) => p.id == val);
                      setModalState(() {
                        selectedProduct = found;
                        priceController.text = found.defaultPrice > 0
                            ? found.defaultPrice.toInt().toString()
                            : '';
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: qtyController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Jumlah (${selectedProduct.unit})',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: priceController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Harga Satuan (Rp)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      final qty =
                          double.tryParse(
                            qtyController.text.replaceAll(',', '.'),
                          ) ??
                          0;
                      final price =
                          double.tryParse(
                            priceController.text.replaceAll('.', '').trim(),
                          ) ??
                          0;

                      if (qty <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Jumlah pesanan harus lebih dari 0'),
                          ),
                        );
                        return;
                      }

                      setState(() {
                        PoDraftCart.addOrIncrement(
                          productId: selectedProduct.id,
                          variationId: selectedProduct.variationId,
                          name: selectedProduct.name,
                          unit: selectedProduct.unit,
                          quantity: qty,
                          unitPrice: price,
                        );
                      });
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Tambahkan ke Daftar PO'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitPurchaseOrder() async {
    if (_isSubmitting) return;

    if (_selectedSupplierId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih supplier terlebih dahulu.')),
      );
      return;
    }

    if (PoDraftCart.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Daftar item PO masih kosong. Tambahkan minimal 1 bahan.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = SupabaseService.client;
      final now = DateTime.now();
      final suffix = (now.millisecondsSinceEpoch % 10000).toString().padLeft(
        4,
        '0',
      );
      final poNumber = 'PO-MBG-${now.year}-$suffix';

      // Cek struktur kolom eksisting pada transactions agar kompatibel dengan constraint DB
      Map<String, dynamic> sampleTx = {};
      try {
        final existing = await client
            .from(SupabaseTables.transactions)
            .select('*')
            .eq('type', 'purchase')
            .limit(1);
        if (existing.isNotEmpty) {
          sampleTx = Map<String, dynamic>.from(existing.first);
        }
      } catch (_) {}

      final txPayload = <String, dynamic>{
        'business_id': sampleTx['business_id'] ?? 1,
        if (sampleTx.containsKey('location_id') &&
            sampleTx['location_id'] != null)
          'location_id': sampleTx['location_id'],
        if (sampleTx.containsKey('created_by') &&
            sampleTx['created_by'] != null)
          'created_by': sampleTx['created_by'],
        'type': 'purchase',
        'status': 'ordered',
        'payment_status': _paymentMethod == 'Pembayaran Penuh' ? 'paid' : 'due',
        'contact_id': _selectedSupplierId,
        'ref_no': poNumber,
        'transaction_date': now.toIso8601String(),
        'shipping_status': 'ordered',
        'shipping_details': 'Jadwal: $_deliveryTime • $_paymentMethod',
        if (sampleTx.isEmpty || sampleTx.containsKey('final_total'))
          'final_total': _totalEstimate,
      };

      final insertedTx = await client
          .from(SupabaseTables.transactions)
          .insert(txPayload)
          .select('id')
          .single();

      final txId = _toInt(insertedTx['id']);
      if (txId == null) {
        throw Exception('Gagal mendapatkan ID transaksi PO baru.');
      }

      final linePayloads = PoDraftCart.items.map((item) {
        return <String, dynamic>{
          'transaction_id': txId,
          'product_id': item.productId,
          if (item.variationId != null) 'variation_id': item.variationId,
          'quantity': item.quantity,
          'purchase_price': item.unitPrice,
          'purchase_price_inc_tax': item.unitPrice,
        };
      }).toList();

      await client.from(SupabaseTables.purchaseLines).insert(linePayloads);

      PoDraftCart.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Purchase Order $poNumber berhasil dikirim ke Supplier!',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menerbitkan PO: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  String _formatQty(double qty) {
    if (qty == qty.toInt()) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Buat Purchase Order Baru',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: _isLoadingMaster
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Informasi Pengadaan Masak',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 12),

                  // Pilih Supplier dari Supabase
                  DropdownButtonFormField<int>(
                    key: ValueKey(_selectedSupplierId),
                    initialValue: _selectedSupplierId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Supplier Rekanan',
                    ),
                    items: _suppliers
                        .map(
                          (s) => DropdownMenuItem<int>(
                            value: s.id,
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedSupplierId = v),
                  ),
                  const SizedBox(height: 16),

                  // Jam Kirim Wajib
                  DropdownButtonFormField<String>(
                    initialValue: _deliveryTime,
                    decoration: const InputDecoration(
                      labelText: 'Jadwal Pengantaran ke Dapur',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Subuh (04.30 WIB)',
                        child: Text('Subuh (04.30 WIB) - Prioritas'),
                      ),
                      DropdownMenuItem(
                        value: 'Pagi (06.00 WIB)',
                        child: Text('Pagi (06.00 WIB)'),
                      ),
                      DropdownMenuItem(
                        value: 'Siang (11.00 WIB)',
                        child: Text('Siang (11.00 WIB)'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _deliveryTime = v!),
                  ),
                  const SizedBox(height: 16),

                  // Metode Pembayaran
                  DropdownButtonFormField<String>(
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Metode Pembayaran',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Pembayaran Penuh',
                        child: Text('Pembayaran Penuh'),
                      ),
                      DropdownMenuItem(
                        value: 'Termin Parsial (Tempo 7 Hari)',
                        child: Text('Termin Parsial (Tempo 7 Hari)'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _paymentMethod = v!),
                  ),
                  const SizedBox(height: 24),

                  // Header Daftar Item + Tombol Tambah Item
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daftar Item Bahan (${PoDraftCart.items.length})',
                        style: AppTextStyles.headingSmall,
                      ),
                      TextButton.icon(
                        onPressed: _showAddItemDialog,
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Tambah Item'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: PoDraftCart.items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.shopping_basket_outlined,
                                  size: 36,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Belum ada bahan yang dipilih',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Klik "+ Tambah Item" di atas atau pilih "+ PO" dari Katalog Bahan.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            children: [
                              ...List.generate(PoDraftCart.items.length, (i) {
                                final item = PoDraftCart.items[i];
                                return Column(
                                  children: [
                                    if (i > 0) const Divider(height: 20),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${_formatQty(item.quantity)} ${item.unit} × ${AppFormatters.formatRupiah(item.unitPrice)}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.remove_circle_outline,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              if (item.quantity > 1) {
                                                item.quantity -= 1;
                                              } else {
                                                PoDraftCart.items.removeAt(i);
                                              }
                                            });
                                          },
                                        ),
                                        Text(
                                          _formatQty(item.quantity),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.add_circle_outline,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              item.quantity += 1;
                                            });
                                          },
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          AppFormatters.formatRupiah(
                                            item.subtotal,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              }),
                              const Divider(height: 24, thickness: 1.5),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Total Estimasi Biaya PO:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatRupiah(_totalEstimate),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 32),

                  CustomButton(
                    label: _isSubmitting
                        ? 'Menyimpan PO...'
                        : 'Kirim Purchase Order ke Supplier',
                    icon: Icons.send_outlined,
                    onPressed: _submitPurchaseOrder,
                  ),
                ],
              ),
            ),
    );
  }
}
