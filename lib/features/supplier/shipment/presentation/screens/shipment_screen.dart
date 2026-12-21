import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';

class _ShipmentPoDetail {
  final int id;
  final String poCode;
  final String kitchenName;
  final String supplierName;
  final String shippingStatus;
  final String shippingDetails;
  final List<String> items;

  const _ShipmentPoDetail({
    required this.id,
    required this.poCode,
    required this.kitchenName,
    required this.supplierName,
    required this.shippingStatus,
    required this.shippingDetails,
    required this.items,
  });
}

/// Layar Pembaruan Status Pengiriman dan Surat Jalan Digital terhubung Supabase
class ShipmentScreen extends StatefulWidget {
  final int? transactionId;

  const ShipmentScreen({
    super.key,
    this.transactionId,
  });

  @override
  State<ShipmentScreen> createState() => _ShipmentScreenState();
}

class _ShipmentScreenState extends State<ShipmentScreen> {
  String _currentStatus = AppConstants.statusProcessing;
  final _driverController = TextEditingController(text: 'Ahmad Faisal');
  final _vehicleController = TextEditingController(text: 'AA 1234 XY (Pick Up)');

  bool _isLoading = true;
  bool _isSaving = false;

  List<_ShipmentPoDetail> _orders = [];
  int? _selectedTxId;

  @override
  void initState() {
    super.initState();
    _loadShipmentOrders();
  }

  @override
  void dispose() {
    _driverController.dispose();
    _vehicleController.dispose();
    super.dispose();
  }

  Future<void> _loadShipmentOrders() async {
    if (!SupabaseService.isInitialized) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.transactions)
            .select(
              'id, type, status, shipping_status, invoice_no, ref_no, '
              'shipping_details, contact_id, created_at',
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

      String defaultKitchenLabel = 'Dapur MBG Sentra';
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
            defaultKitchenLabel = 'Dapur MBG ($name • $code)';
          } else if (name.isNotEmpty) {
            defaultKitchenLabel = 'Dapur MBG ($name)';
          } else if (code.isNotEmpty) {
            defaultKitchenLabel = 'Dapur MBG ($code)';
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

      final parsed = activeTxRows.map((tx) {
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
        final shipDetails = (tx['shipping_details'] ?? '').toString().trim();

        return _ShipmentPoDetail(
          id: id,
          poCode: poCode,
          kitchenName: defaultKitchenLabel,
          supplierName: supplierName,
          shippingStatus: shipStatus,
          shippingDetails: shipDetails,
          items: linesByTx[id] ?? ['Rincian bahan belum tercatat'],
        );
      }).toList();

      int? initialId;
      if (widget.transactionId != null &&
          parsed.any((o) => o.id == widget.transactionId)) {
        initialId = widget.transactionId;
      } else if (parsed.isNotEmpty) {
        initialId = parsed.first.id;
      }

      if (!mounted) return;
      setState(() {
        _orders = parsed;
        _selectedTxId = initialId;
        _syncStatusFromOrder(_selectedOrder);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data pengiriman: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  _ShipmentPoDetail? get _selectedOrder {
    if (_selectedTxId == null) return null;
    for (final o in _orders) {
      if (o.id == _selectedTxId) return o;
    }
    return null;
  }

  void _syncStatusFromOrder(_ShipmentPoDetail? order) {
    if (order == null) return;
    if (order.shippingStatus == 'shipped') {
      _currentStatus = AppConstants.statusOnDelivery;
    } else if (order.shippingStatus == 'packed') {
      _currentStatus = AppConstants.statusReadyForDelivery;
    } else {
      _currentStatus = AppConstants.statusProcessing;
    }
  }

  String _mapUiStatusToDb(String uiStatus) {
    if (uiStatus == AppConstants.statusOnDelivery) return 'shipped';
    if (uiStatus == AppConstants.statusReadyForDelivery) return 'packed';
    return 'ordered';
  }

  Future<void> _saveAndDispatch({bool forceOnDelivery = true}) async {
    final order = _selectedOrder;
    if (order == null || _isSaving) return;

    final driver = _driverController.text.trim();
    final vehicle = _vehicleController.text.trim();

    if (driver.isEmpty || vehicle.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama pengemudi dan kendaraan wajib diisi.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final targetUiStatus =
          forceOnDelivery ? AppConstants.statusOnDelivery : _currentStatus;
      final dbShippingStatus = _mapUiStatusToDb(targetUiStatus);

      final updatedDetails =
          'Kurir: $driver ($vehicle) • Status: $targetUiStatus';

      await SupabaseService.client
          .from(SupabaseTables.transactions)
          .update({
            'shipping_status': dbShippingStatus,
            'shipping_details': updatedDetails,
          })
          .eq('id', order.id);

      if (!mounted) return;
      setState(() {
        _currentStatus = targetUiStatus;
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            forceOnDelivery
                ? 'Armada ${order.poCode} diberangkatkan! Status: ON DELIVERY.'
                : 'Status ${order.poCode} diperbarui ke $targetUiStatus.',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui pengiriman: $e'),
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
    final order = _selectedOrder;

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
              'Status & Surat Jalan Pengiriman',
              style: TextStyle(
                fontFamily: 'RedHatText',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Pengelolaan kurir & dokumen jalan',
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
          : _orders.isEmpty || order == null
              ? Center(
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
                          child: const Icon(Icons.local_shipping_outlined, size: 24, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Tidak ada pengiriman aktif',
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
                          'Semua pesanan sudah terkirim atau belum ada PO masuk dari Dapur.',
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
                              'Kembali',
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
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Pemilih PO jika ada lebih dari 1 pesanan aktif
                      if (_orders.length > 1) ...[
                        DropdownButtonFormField<int>(
                          key: ValueKey(_selectedTxId),
                          initialValue: _selectedTxId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Purchase Order',
                          ),
                          items: _orders
                              .map(
                                (o) => DropdownMenuItem<int>(
                                  value: o.id,
                                  child: Text(
                                    '${o.poCode} — ${o.supplierName}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedTxId = val;
                              _syncStatusFromOrder(_selectedOrder);
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Info Surat Jalan dari Supabase
                      CustomCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Surat Jalan: SJ-${order.poCode}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryNavy
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _currentStatus,
                                    style: const TextStyle(
                                      color: AppColors.primaryNavy,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tujuan: ${order.kitchenName}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            Text(
                              'Supplier: ${order.supplierName}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (order.shippingDetails.isNotEmpty)
                              Text(
                                order.shippingDetails,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Alur State Machine Status
                      Text(
                        'Progres Status Pengiriman',
                        style: AppTextStyles.headingSmall,
                      ),
                      const SizedBox(height: 12),
                      _buildStatusStep(
                        '1. Diproses (PROCESSING)',
                        _currentStatus == AppConstants.statusProcessing,
                        () => setState(
                          () => _currentStatus = AppConstants.statusProcessing,
                        ),
                      ),
                      _buildStatusStep(
                        '2. Dikemas (READY FOR DELIVERY)',
                        _currentStatus == AppConstants.statusReadyForDelivery,
                        () => setState(
                          () => _currentStatus =
                              AppConstants.statusReadyForDelivery,
                        ),
                      ),
                      _buildStatusStep(
                        '3. Dikirim / Armada Berangkat (ON DELIVERY)',
                        _currentStatus == AppConstants.statusOnDelivery,
                        () => setState(
                          () => _currentStatus = AppConstants.statusOnDelivery,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Data Armada & Kuantitas Terkunci
                      Text(
                        'Data Armada & Kuantitas Terkunci',
                        style: AppTextStyles.headingSmall,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _driverController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Pengemudi / Kurir',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _vehicleController,
                        decoration: const InputDecoration(
                          labelText: 'Nomor Plat & Jenis Kendaraan',
                        ),
                      ),
                      const SizedBox(height: 16),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.lock_outline,
                                  size: 16,
                                  color: AppColors.primaryNavy,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Kuantitas Terkunci Surat Jalan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...order.items.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  '• $item',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      CustomButton(
                        label: _isSaving
                            ? 'Menyimpan Status...'
                            : 'Simpan & Berangkatkan Armada',
                        icon: Icons.local_shipping,
                        onPressed: () => _saveAndDispatch(forceOnDelivery: true),
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        label: 'Lanjut ke Upload Bukti Serah Terima',
                        icon: Icons.camera_alt,
                        isOutlined: true,
                        onPressed: () => context.push(
                          '/supplier/proof-of-delivery?transactionId=${order.id}',
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildStatusStep(String title, bool isActive, VoidCallback onSelect) {
    return InkWell(
      onTap: onSelect,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primaryNavy.withValues(alpha: 0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? AppColors.primaryNavy : AppColors.divider,
            width: isActive ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isActive ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isActive ? AppColors.primaryNavy : AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  color: isActive ? AppColors.primaryNavy : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}