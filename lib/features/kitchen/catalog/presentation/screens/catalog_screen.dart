import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/utils/formatters.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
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
        final varRows = List.from(
          await client.from('variations').select('*'),
        );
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

        final rawPrice = variation?['default_purchase_price'] ??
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
      appBar: AppBar(
        title: const Text('Katalog Bahan Baku Segar'),
        actions: [
          if (PoDraftCart.items.isNotEmpty)
            TextButton.icon(
              onPressed: () async {
                await context.push('/kitchen/purchase-order');
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.shopping_cart_checkout, size: 18),
              label: Text('PO (${PoDraftCart.items.length})'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Filter Kategori dari Supabase
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(cat),
                          selectedColor:
                              AppColors.primaryNavy.withValues(alpha: 0.15),
                          checkmarkColor: AppColors.primaryNavy,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? AppColors.primaryNavy
                                : AppColors.textSecondary,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Daftar Item dari Supabase
                Expanded(
                  child: filteredItems.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada data bahan pada kategori ini.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredItems.length,
                          itemBuilder: (context, index) {
                            final item = filteredItems[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: CustomCard(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceSecondary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.lunch_dining_outlined,
                                        color: AppColors.primaryNavy,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.name,
                                            style: AppTextStyles.headingSmall
                                                .copyWith(fontSize: 15),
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
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primaryNavy,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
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
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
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
                                          vertical: 8,
                                        ),
                                        minimumSize: Size.zero,
                                      ),
                                      child: const Text(
                                        '+ PO',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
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