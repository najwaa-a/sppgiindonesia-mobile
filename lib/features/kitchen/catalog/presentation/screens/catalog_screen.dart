import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/utils/formatters.dart';
import 'package:posmbg_mobile/features/kitchen/catalog/domain/entities/catalog_item.dart';
import 'package:posmbg_mobile/features/kitchen/purchase_order/presentation/screens/purchase_order_screen.dart';

/// Layar Katalog Bahan Baku untuk Dapur MBG terhubung Supabase
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  bool _isLoading = true;
  String _selectedCategory = 'Semua';
  List<String> _categories = ['Semua'];
  List<CatalogItem> _items = [];
  final Map<int, int?> _variationIds = {};

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    if (!SupabaseService.isInitialized) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.products)
            .select('*')
            .order('id', ascending: true),
        client.from(SupabaseTables.categories).select('id, name'),
        client.from(SupabaseTables.units).select('id, short_name, actual_name'),
      ]);

      final productRows = List.from(results[0] as List);
      final categoryRows = List.from(results[1] as List);
      final unitRows = List.from(results[2] as List);

      // Opsional: ambil harga dari variations & stok dari variation_location_details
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

      final stockByProduct = <int, double>{};
      try {
        final stockRows = List.from(
          await client
              .from('variation_location_details')
              .select('product_id, qty_available'),
        );
        for (final s in stockRows) {
          final prodId = _toInt(s['product_id']);
          if (prodId != null) {
            stockByProduct[prodId] =
                (stockByProduct[prodId] ?? 0) + _toDouble(s['qty_available']);
          }
        }
      } catch (_) {}

      final categoryMap = <int, String>{};
      for (final c in categoryRows) {
        final id = _toInt(c['id']);
        final name = (c['name'] ?? '').toString().trim();
        if (id != null && name.isNotEmpty) {
          categoryMap[id] = name;
        }
      }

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

      final loadedItems = <CatalogItem>[];
      final foundCategories = <String>{'Semua'};

      for (final p in productRows) {
        final id = _toInt(p['id']) ?? 0;
        final name = (p['name'] ?? 'Bahan #$id').toString();
        final catId = _toInt(p['category_id']);
        final catName = catId != null
            ? (categoryMap[catId] ?? 'Bahan Baku')
            : 'Bahan Baku';
        foundCategories.add(catName);

        final unitId = _toInt(p['unit_id']);
        final unitName = unitId != null ? (unitMap[unitId] ?? 'Kg') : 'Kg';

        final variation = variationByProduct[id];
        _variationIds[id] = _toInt(variation?['id']);

        final rawPrice =
            variation?['default_purchase_price'] ??
            variation?['dpp_inc_tax'] ??
            variation?['default_sell_price'] ??
            p['purchase_price'] ??
            p['default_purchase_price'] ??
            p['price'] ??
            0;

        loadedItems.add(
          CatalogItem(
            id: id,
            name: name,
            category: catName,
            price: _toDouble(rawPrice),
            unit: unitName,
            stock: stockByProduct[id] ?? 0,
            supplierName: 'Mitra Pangan MBG',
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _items = loadedItems;
        _categories = foundCategories.toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat katalog: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    final filteredItems = _selectedCategory == 'Semua'
        ? _items
        : _items.where((i) => i.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryNavy,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Katalog Bahan Baku Segar',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              '${_items.length} item tersedia untuk PO',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFD7DCF7),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (PoDraftCart.items.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () async {
                  await context.push('/kitchen/purchase-order');
                  if (mounted) setState(() {});
                },
                icon: const Icon(
                  Icons.shopping_cart_checkout,
                  size: 18,
                  color: Colors.white,
                ),
                label: Text(
                  'PO (${PoDraftCart.items.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final isSelected = _selectedCategory == cat;
                        return InkWell(
                          onTap: () => setState(() => _selectedCategory = cat),
                          child: Container(
                            margin: const EdgeInsets.only(right: 18),
                            padding: const EdgeInsets.only(bottom: 12, top: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: isSelected
                                      ? AppColors.primaryNavy
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Text(
                              cat,
                              style: TextStyle(
                                color: isSelected
                                    ? AppColors.primaryNavy
                                    : AppColors.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filteredItems.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada data bahan pada kategori ini.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filteredItems[index];
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.divider),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceSecondary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.inventory_2_outlined,
                                      color: AppColors.primaryNavy,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.category} • Stok: ${item.stock.toInt()} ${item.unit}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.price > 0
                                              ? '${AppFormatters.formatRupiah(item.price)} / ${item.unit}'
                                              : 'Satuan: ${item.unit}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryNavy,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () {
                                      setState(() {
                                        PoDraftCart.addOrIncrement(
                                          productId: item.id,
                                          variationId: _variationIds[item.id],
                                          name: item.name,
                                          unit: item.unit,
                                          quantity: 1,
                                          unitPrice: item.price,
                                        );
                                      });
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${item.name} ditambahkan ke draf PO',
                                          ),
                                          action: SnackBarAction(
                                            label: 'Buka PO',
                                            onPressed: () => context.push(
                                              '/kitchen/purchase-order',
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      '+ PO',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
