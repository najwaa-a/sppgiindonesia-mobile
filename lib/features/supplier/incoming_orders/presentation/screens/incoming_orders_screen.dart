import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';

class _IncomingPoOrder {
  final int id;
  final String orderId;
  final String kitchenName;
  final String supplierName;
  final String schedule;
  final String statusRaw;
  final String statusLabel;
  final Color statusColor;
  final List<String> items;
  final List<bool> checkedStates;

  _IncomingPoOrder({
    required this.id,
    required this.orderId,
    required this.kitchenName,
    required this.supplierName,
    required this.schedule,
    required this.statusRaw,
    required this.statusLabel,
    required this.statusColor,
    required this.items,
  }) : checkedStates = List<bool>.filled(items.length, false);
}

/// Layar Daftar Pesanan Masuk (PO dari Dapur) bagi Supplier terhubung Supabase
class IncomingOrdersScreen extends StatefulWidget {
  const IncomingOrdersScreen({super.key});

  @override
  State<IncomingOrdersScreen> createState() => _IncomingOrdersScreenState();
}

class _IncomingOrdersScreenState extends State<IncomingOrdersScreen> {
  bool _isLoading = true;
  List<_IncomingPoOrder> _orders = [];

  @override
  void initState() {
    super.initState();
    _loadIncomingOrders();
  }

  Future<void> _loadIncomingOrders() async {
    if (!SupabaseService.isInitialized) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.transactions)
            .select(
              'id, type, status, shipping_status, invoice_no, ref_no, '
              'transaction_date, shipping_details, contact_id, created_at',
            )
            .eq('type', 'purchase')
            .order('id', ascending: false)
            .limit(30),
        client
            .from(SupabaseTables.contacts)
            .select('id, supplier_business_name, name'),
        client.from(SupabaseTables.products).select('id, name, unit_id'),
        client.from(SupabaseTables.units).select('id, short_name, actual_name'),
      ]);

      final txRows = List.from(results[0] as List);
      final contactRows = List.from(results[1] as List);
      final productRows = List.from(results[2] as List);
      final unitRows = List.from(results[3] as List);

      String kitchenLabel = 'Dapur MBG Sentra';
      try {
        final kitchenProfiles = List.from(
          await client
              .from(SupabaseTables.profiles)
              .select('full_name, entity_code, email')
              .eq('role', AppConstants.roleKitchen),
        );
        if (kitchenProfiles.isNotEmpty) {
          final kp = kitchenProfiles.firstWhere(
            (p) =>
                (p['entity_code'] ?? '').toString().trim().isNotEmpty ||
                (p['email'] ?? '').toString().trim().isNotEmpty,
            orElse: () => kitchenProfiles.first,
          );
          final code = (kp['entity_code'] ?? '').toString().trim();
          final name = (kp['full_name'] ?? '').toString().trim();
          if (name.isNotEmpty && code.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($name • $code)';
          } else if (name.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($name)';
          } else if (code.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($code)';
          }
        }
      } catch (_) {}

      final contactMap = <int, String>{};
      for (final c in contactRows) {
        final id = _toInt(c['id']);
        if (id != null) {
          final business = (c['supplier_business_name'] ?? '').toString().trim();
          final person = (c['name'] ?? '').toString().trim();
          contactMap[id] = business.isNotEmpty
              ? business
              : (person.isNotEmpty ? person : 'Supplier #$id');
        }
      }

      final unitMap = <int, String>{};
      for (final u in unitRows) {
        final id = _toInt(u['id']);
        if (id != null) {
          final shortName = (u['short_name'] ?? '').toString().trim();
          final actualName = (u['actual_name'] ?? '').toString().trim();
          unitMap[id] = shortName.isNotEmpty ? shortName : actualName;
        }
      }

      final productMap = <int, Map<String, dynamic>>{};
      for (final p in productRows) {
        final id = _toInt(p['id']);
        if (id != null) productMap[id] = p;
      }

      final activeTxRows = txRows.where((tx) {
        final status = (tx['status'] ?? '').toString().toLowerCase();
        final shipStatus =
            (tx['shipping_status'] ?? '').toString().toLowerCase();
        return status != 'received' && shipStatus != 'delivered';
      }).toList();

      final txIds = activeTxRows
          .map((t) => _toInt(t['id']))
          .whereType<int>()
          .toList();

      final linesByTx = <int, List<String>>{};
      if (txIds.isNotEmpty) {
        final lineRows = List.from(
          await client
              .from(SupabaseTables.purchaseLines)
              .select('transaction_id, product_id, quantity, po_quantity_purchased')
              .inFilter('transaction_id', txIds),
        );

        for (final line in lineRows) {
          final txId = _toInt(line['transaction_id']);
          final prodId = _toInt(line['product_id']);
          if (txId == null) continue;

          final prod = prodId != null ? productMap[prodId] : null;
          final prodName = (prod?['name'] ?? 'Bahan #$prodId').toString();
          final unitId = _toInt(prod?['unit_id']);
          final unitLabel = unitId != null ? (unitMap[unitId] ?? '') : '';

          final rawQty = line['quantity'] ?? line['po_quantity_purchased'] ?? 0;
          final qtyFormatted = _formatNumber(rawQty);

          linesByTx
              .putIfAbsent(txId, () => [])
              .add('$prodName: $qtyFormatted $unitLabel'.trim());
        }
      }

      final parsedOrders = activeTxRows.map((tx) {
        final id = _toInt(tx['id']) ?? 0;
        final refNo = (tx['ref_no'] ?? '').toString().trim();
        final invoiceNo = (tx['invoice_no'] ?? '').toString().trim();
        final poCode = refNo.isNotEmpty
            ? refNo
            : (invoiceNo.isNotEmpty ? invoiceNo : 'PO-$id');

        final contactId = _toInt(tx['contact_id']);
        final supplierName = contactId != null
            ? (contactMap[contactId] ?? 'Supplier Mitra')
            : 'Supplier Mitra';

        final shipStatus =
            (tx['shipping_status'] ?? '').toString().toLowerCase();
        String label = 'PERLU DIPROSES';
        Color badgeColor = AppColors.accentAmber;

        if (shipStatus == 'shipped') {
          label = 'SEDANG DIKIRIM';
          badgeColor = AppColors.successGreen;
        } else if (shipStatus == 'packed') {
          label = 'DIKEMAS';
          badgeColor = Colors.blue;
        }

        final schedule = (tx['shipping_details'] ?? '').toString().trim();

        return _IncomingPoOrder(
          id: id,
          orderId: poCode,
          kitchenName: kitchenLabel,
          supplierName: supplierName,
          schedule: schedule.isNotEmpty
              ? schedule
              : 'Menunggu penjadwalan pengiriman',
          statusRaw: shipStatus,
          statusLabel: label,
          statusColor: badgeColor,
          items: linesByTx[id] ?? ['Rincian item belum tercatat'],
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _orders = parsedOrders;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat pesanan masuk: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _markAsPacked(_IncomingPoOrder order) async {
    try {
      await SupabaseService.client
          .from(SupabaseTables.transactions)
          .update({'shipping_status': 'packed'}).eq('id', order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${order.orderId} ditandai sudah DIKEMAS.'),
          backgroundColor: Colors.blue.shade700,
        ),
      );
      _loadIncomingOrders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui status: $e'),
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

  String _formatNumber(dynamic value) {
    final numVal = num.tryParse(value.toString()) ?? 0;
    if (numVal == numVal.toInt()) return numVal.toInt().toString();
    return numVal.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.darkNavy,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0x33E0E0FF)),
            ),
            child: const Icon(Icons.arrow_back, size: 20, color: Colors.white),
          ),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 4,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pesanan Masuk dari Dapur',
              style: TextStyle(
                fontFamily: 'RedHatText',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Daftar Purchase Order Dapur MBG',
              style: TextStyle(
                fontFamily: 'InstrumentSans',
                fontSize: 12,
                color: Color(0xFFE0E0FF),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? RefreshIndicator(
                  onRefresh: _loadIncomingOrders,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.18),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.inbox_outlined, size: 24, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Belum ada Purchase Order aktif dari Dapur.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'InstrumentSans',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Pesanan baru dari Dapur MBG akan muncul di halaman ini untuk segera diproses.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'InstrumentSans',
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 44,
                                child: ElevatedButton(
                                  onPressed: () => context.pop(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryNavy,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  child: const Text(
                                    'Kembali ke Beranda',
                                    style: TextStyle(
                                      fontFamily: 'InstrumentSans',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadIncomingOrders,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: _orders.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 16),
                    itemBuilder: (context, index) {
                      return _buildOrderCard(_orders[index]);
                    },
                  ),
                ),
    );
  }

  Widget _buildOrderCard(_IncomingPoOrder order) {
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                order.orderId,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: order.statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.statusLabel,
                  style: TextStyle(
                    color: order.statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.kitchenName,
            style: AppTextStyles.headingSmall.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(
            'Supplier: ${order.supplierName}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.schedule,
                size: 14,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  order.schedule,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          const Text(
            'Checklist Item Bahan:',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...List.generate(order.items.length, (i) {
            final checked = order.checkedStates[i];
            return InkWell(
              onTap: () {
                setState(() => order.checkedStates[i] = !checked);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      checked
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 18,
                      color: checked
                          ? AppColors.successGreen
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.items[i],
                        style: TextStyle(
                          fontSize: 13,
                          decoration:
                              checked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (order.statusRaw != 'packed' && order.statusRaw != 'shipped')
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton(
                    onPressed: () => _markAsPacked(order),
                    child: const Text('Tandai Dikemas'),
                  ),
                ),
              OutlinedButton(
                onPressed: () async {
                  await context.push(
                    '/supplier/shipment?transactionId=${order.id}',
                  );
                  _loadIncomingOrders();
                },
                child: const Text('Siapkan Pengiriman'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}