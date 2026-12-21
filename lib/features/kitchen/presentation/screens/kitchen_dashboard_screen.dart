import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:posmbg_mobile/features/kitchen/presentation/widgets/kitchen_profile_tab.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';
import 'package:posmbg_mobile/features/supplier/shipment/presentation/screens/shipment_detail_screen.dart';

class _KitchenOrderItem {
  final int id;
  final String purchaseOrder;
  final String supplierName;
  final String items;
  final List<ShipmentItemDetail> itemDetails;
  final String statusLabel;
  final String timeInfo;
  final String? confirmationDateText;
  final String? receivedQtyText;
  final int? attendeeCount;
  final ParsedPodInfo podInfo;

  const _KitchenOrderItem({
    required this.id,
    required this.purchaseOrder,
    required this.supplierName,
    required this.items,
    this.itemDetails = const [],
    required this.statusLabel,
    required this.timeInfo,
    this.confirmationDateText,
    this.receivedQtyText,
    this.attendeeCount,
    this.podInfo = const ParsedPodInfo(),
  });
}

class _KitchenCookingTarget {
  final String menuName;
  final String portionLabel;

  const _KitchenCookingTarget({
    required this.menuName,
    required this.portionLabel,
  });
}

/// Dashboard Utama Role Dapur MBG (Mitra Dapur)
class KitchenDashboardScreen extends StatefulWidget {
  const KitchenDashboardScreen({super.key});

  @override
  State<KitchenDashboardScreen> createState() => _KitchenDashboardScreenState();
}

class _KitchenDashboardScreenState extends State<KitchenDashboardScreen> {
  int _selectedIndex = 0;
  ProfileEntity _profile = ProfileModel.defaultForRole(
    AppConstants.roleKitchen,
  );

  bool _isLoadingData = true;
  _KitchenCookingTarget? _cookingTarget;
  List<_KitchenOrderItem> _activeDeliveries = [];
  List<_KitchenOrderItem> _receivedHistory = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([_loadProfile(), _loadDashboardData()]);
  }

  Future<void> _loadProfile() async {
    try {
      final loaded = await ProfileRepositoryImpl().getProfile(
        fallbackRole: AppConstants.roleKitchen,
      );
      if (!mounted) return;
      setState(() => _profile = loaded);
    } catch (_) {}
  }

  Future<void> _loadDashboardData() async {
    if (!SupabaseService.isInitialized) {
      if (mounted) setState(() => _isLoadingData = false);
      return;
    }

    if (mounted) setState(() => _isLoadingData = true);

    try {
      final client = SupabaseService.client;

      // 1. Ambil master data pendukung (contacts, products, units) untuk pemetaan relasi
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
        client
            .from(SupabaseTables.mfgRecipes)
            .select('id, product_id, total_quantity, sub_unit_id')
            .order('id', ascending: false)
            .limit(1),
        client
            .from(SupabaseTables.shipmentConfirmations)
            .select(
              'id, transaction_id, jumlah_diterima, jumlah_penerima_hadir, '
              'tanggal_konfirmasi, keterangan',
            )
            .order('id', ascending: false),
      ]);

      final txRows = List.from(results[0] as List);
      final contactRows = List.from(results[1] as List);
      final productRows = List.from(results[2] as List);
      final unitRows = List.from(results[3] as List);
      final recipeRows = List.from(results[4] as List);
      final confirmationRows = List.from(results[5] as List);

      final confirmedTxIds = <int>{};
      final Map<int, List<dynamic>> confirmationsByTx = {};
      for (final c in confirmationRows) {
        if (c is! Map) continue;
        final txId = _toInt(c['transaction_id']);
        if (txId == null) continue;
        confirmedTxIds.add(txId);
        confirmationsByTx
            .putIfAbsent(txId, () => [])
            .add(Map<String, dynamic>.from(c));
      }

      // Map ID -> Data untuk lookup cepat
      final contactMap = <int, String>{};
      for (final c in contactRows) {
        final id = _toInt(c['id']);
        if (id != null) {
          final business = (c['supplier_business_name'] ?? '')
              .toString()
              .trim();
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

      final Map<int, Map<String, dynamic>> productMap = {};
      for (final p in productRows) {
        final id = _toInt(p['id']);
        if (id != null && p is Map) {
          productMap[id] = Map<String, dynamic>.from(p);
        }
      }

      // 2. Ambil rincian item (purchase_lines) jika ada transaksi PO
      final txIds = txRows
          .map((t) => _toInt(t['id']))
          .whereType<int>()
          .toList();

      final Map<int, List<String>> linesByTx = {};
      final Map<int, List<ShipmentItemDetail>> itemDetailsByTx = {};
      if (txIds.isNotEmpty) {
        final lineRows = List.from(
          await client
              .from(SupabaseTables.purchaseLines)
              .select(
                'transaction_id, product_id, quantity, po_quantity_purchased',
              )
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
          final qtyText = '$qtyFormatted $unitLabel'.trim();

          final itemSummary = '$prodName $qtyText'.trim();
          linesByTx.putIfAbsent(txId, () => []).add(itemSummary);
          itemDetailsByTx
              .putIfAbsent(txId, () => [])
              .add(ShipmentItemDetail(name: prodName, quantityText: qtyText));
        }
      }

      // 3. Pisahkan antara Pengiriman Berjalan vs Riwayat Penerimaan
      final active = <_KitchenOrderItem>[];
      final history = <_KitchenOrderItem>[];

      for (final tx in txRows) {
        final id = _toInt(tx['id']) ?? 0;
        final status = (tx['status'] ?? '').toString().toLowerCase();
        final shippingStatus = (tx['shipping_status'] ?? '')
            .toString()
            .toLowerCase();

        final refNo = (tx['ref_no'] ?? '').toString().trim();
        final invoiceNo = (tx['invoice_no'] ?? '').toString().trim();
        final poCode = refNo.isNotEmpty
            ? refNo
            : (invoiceNo.isNotEmpty ? invoiceNo : 'PO-$id');

        final contactId = _toInt(tx['contact_id']);
        final supplierName = contactId != null
            ? (contactMap[contactId] ?? 'Supplier Mitra')
            : 'Supplier Mitra';

        final itemList = linesByTx[id] ?? [];
        final itemsText = itemList.isNotEmpty
            ? itemList.join(', ')
            : 'Rincian bahan belum tercatat';

        final isAlreadyCompleted =
            status == 'received' || shippingStatus == 'delivered';

        final rawDate = (tx['transaction_date'] ?? tx['created_at'] ?? '')
            .toString();
        final formattedDate = _formatDateTime(rawDate);
        final shipDetails = (tx['shipping_details'] ?? '').toString().trim();

        if (isAlreadyCompleted) {
          if (confirmedTxIds.contains(id)) {
            final confList = confirmationsByTx[id] ?? <dynamic>[];
            final latestConf =
                confList.isNotEmpty && confList.first is Map
                    ? confList.first as Map
                    : null;
            final confNotes = <String>[
              for (final c in confList)
                if (c is Map) (c['keterangan'] ?? '').toString(),
            ];

            final parsedPod = ParsedPodInfo.parse(
              shippingDetails: shipDetails,
              confirmationNotes: confNotes,
            );

            final rawConfDate = (latestConf?['tanggal_konfirmasi'] ?? '')
                .toString()
                .trim();
            final rawReceivedQty = latestConf?['jumlah_diterima'];
            final receivedQtyVal = num.tryParse(
              rawReceivedQty?.toString() ?? '',
            );
            final receivedQtyText =
                (receivedQtyVal != null && receivedQtyVal > 0)
                    ? _formatNumber(receivedQtyVal)
                    : null;
            final attendeeCount = _toInt(latestConf?['jumlah_penerima_hadir']);

            history.add(
              _KitchenOrderItem(
                id: id,
                purchaseOrder: poCode,
                supplierName: supplierName,
                items: itemsText,
                itemDetails: itemDetailsByTx[id] ?? const [],
                statusLabel: 'Diterima',
                timeInfo: formattedDate,
                confirmationDateText: rawConfDate.isNotEmpty
                    ? _formatDateOnly(rawConfDate)
                    : null,
                receivedQtyText: receivedQtyText,
                attendeeCount: attendeeCount,
                podInfo: parsedPod,
              ),
            );
          }
        } else {
          final badgeText = shippingStatus.isNotEmpty
              ? shippingStatus.toUpperCase()
              : (status.isNotEmpty ? status.toUpperCase() : 'DIPROSES');

          active.add(
            _KitchenOrderItem(
              id: id,
              purchaseOrder: poCode,
              supplierName: supplierName,
              items: itemsText,
              statusLabel: badgeText,
              timeInfo: shipDetails.isNotEmpty
                  ? shipDetails
                  : 'Tanggal order: $formattedDate',
            ),
          );
        }
      }

      // 4. Susun Target Masak dari mfg_recipes jika tersedia
      _KitchenCookingTarget? target;
      if (recipeRows.isNotEmpty) {
        final recipe = recipeRows.first;
        final prodId = _toInt(recipe['product_id']);
        final prod = prodId != null ? productMap[prodId] : null;
        final menuName = (prod?['name'] ?? 'Menu Produksi Dapur').toString();

        final subUnitId = _toInt(recipe['sub_unit_id']);
        final unitText =
            subUnitId != null && (unitMap[subUnitId] ?? '').isNotEmpty
            ? unitMap[subUnitId]!
            : 'Porsi';
        final qtyText = _formatNumber(recipe['total_quantity'] ?? 0);

        target = _KitchenCookingTarget(
          menuName: menuName,
          portionLabel: '$qtyText $unitText',
        );
      }

      if (!mounted) return;
      setState(() {
        _activeDeliveries = active;
        _receivedHistory = history;
        _cookingTarget = target;
        _isLoadingData = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingData = false);
    }
  }

  String _buildKitchenLabel() {
    final name = _profile.fullName.trim();
    final code = (_profile.entityCode ?? '').trim();
    if (name.isNotEmpty && code.isNotEmpty) {
      return 'Dapur MBG ($name • $code)';
    } else if (name.isNotEmpty) {
      return 'Dapur MBG ($name)';
    } else if (code.isNotEmpty) {
      return 'Dapur MBG ($code)';
    }
    return 'Dapur MBG Sentra';
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  String _formatNumber(dynamic value) {
    final numVal = num.tryParse(value.toString()) ?? 0;
    if (numVal == numVal.toInt()) {
      return numVal.toInt().toString();
    }
    return numVal.toStringAsFixed(1);
  }

  String _formatDateTime(String isoString) {
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '-';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute WIB';
  }

  String _formatDateOnly(String dateString) {
    final dt = dateString.contains('T')
        ? DateTime.tryParse(dateString)?.toLocal()
        : DateTime.tryParse(dateString);
    if (dt == null) return dateString;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final unitSubtitle =
        (_profile.entityCode != null && _profile.entityCode!.trim().isNotEmpty)
        ? 'Unit: ${_profile.entityCode}'
        : 'Mitra Dapur MBG';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _selectedIndex == 0
          ? null
          : AppBar(
              toolbarHeight: 72,
              title: Text(
                _selectedIndex == 1 ? 'Riwayat Penerimaan' : 'Profil',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
      body: _selectedIndex == 0 ? _buildHome(unitSubtitle) : _buildBody(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) => setState(() => _selectedIndex = index),
          selectedItemColor: AppColors.primaryNavy,
          unselectedItemColor: AppColors.textSecondary,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_rounded),
              label: 'Riwayat',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildHome(
          (_profile.entityCode != null &&
                  _profile.entityCode!.trim().isNotEmpty)
              ? 'Unit: ${_profile.entityCode}'
              : 'Mitra Dapur MBG',
        );
      case 1:
        return _buildHistory();
      case 2:
        return KitchenProfileTab(
          onProfileUpdated: (updated) {
            setState(() => _profile = updated);
          },
        );
      default:
        return _buildHome('Mitra Dapur MBG');
    }
  }

  Widget _buildHome(String unitSubtitle) {
    final pendingCount = _activeDeliveries.length;
    final statusBahanText = pendingCount > 0
        ? 'Status Bahan: Menunggu $pendingCount pengiriman supplier'
        : 'Status Bahan: Tidak ada pengiriman tertunda';

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              decoration: const BoxDecoration(
                color: AppColors.primaryNavy,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () => setState(() => _selectedIndex = 2),
                          borderRadius: BorderRadius.circular(20),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.darkNavy,
                            backgroundImage:
                                (_profile.photoUrl != null &&
                                    _profile.photoUrl!.isNotEmpty)
                                ? NetworkImage(_profile.photoUrl!)
                                : null,
                            child:
                                (_profile.photoUrl != null &&
                                    _profile.photoUrl!.isNotEmpty)
                                ? null
                                : Text(
                                    _profile.fullName.isNotEmpty
                                        ? _profile.fullName[0].toUpperCase()
                                        : 'D',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _profile.fullName.isNotEmpty
                                    ? _profile.fullName
                                    : 'Dapur MBG',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                unitSubtitle,
                                style: const TextStyle(
                                  color: Color(0xFFD7DCF7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.darkNavy,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            color: Color(0xFFD7DCF7),
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.darkNavy,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Target Masak Dapur',
                                style: TextStyle(
                                  color: Color(0xFFD7DCF7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accentAmber,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _cookingTarget?.portionLabel ??
                                      'Belum Diatur',
                                  style: const TextStyle(
                                    color: Color(0xFF291800),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _cookingTarget != null
                                ? 'Menu: ${_cookingTarget!.menuName}'
                                : 'Menu: Belum ada jadwal produksi',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(height: 1, color: Colors.white12),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                color: Color(0xFFD7DCF7),
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  statusBahanText,
                                  style: const TextStyle(
                                    color: Color(0xFFD7DCF7),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Aksi Cepat Dapur', style: AppTextStyles.headingSmall),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionCard(
                          title: 'Katalog Bahan',
                          icon: Icons.inventory_2_outlined,
                          color: AppColors.primaryNavy,
                          onTap: () => context.push('/kitchen/catalog'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildActionCard(
                          title: 'Buat PO',
                          icon: Icons.add_shopping_cart,
                          color: AppColors.accentAmber,
                          onTap: () async {
                            await context.push('/kitchen/purchase-order');
                            _loadDashboardData();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildActionCard(
                    title: 'Konfirmasi Penerimaan Barang',
                    subtitle:
                        'Verifikasi surat jalan kurir & timbangan di lokasi',
                    icon: Icons.assignment_turned_in_outlined,
                    color: AppColors.successGreen,
                    onTap: () async {
                      await context.push('/kitchen/receipt-confirmation');
                      _loadDashboardData();
                    },
                  ),
                  const SizedBox(height: 24),

                  // Pengiriman Aktif
                  Text(
                    'Status Pengiriman Berjalan',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 12),
                  if (_isLoadingData)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_activeDeliveries.isEmpty)
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Belum ada pengiriman berjalan',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Pesanan bahan baku yang sedang diproses atau dikirim oleh supplier akan tampil di sini.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () async {
                                await context.push('/kitchen/purchase-order');
                                _loadDashboardData();
                              },
                              child: const Text('+ Buat PO Baru'),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _activeDeliveries.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final delivery = _activeDeliveries[index];
                        return CustomCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    delivery.purchaseOrder,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      delivery.statusLabel,
                                      style: const TextStyle(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Supplier: ${delivery.supplierName}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Item: ${delivery.items}',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const Divider(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      delivery.timeInfo,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      await context.push(
                                        '/kitchen/receipt-confirmation?transactionId=${delivery.id}',
                                      );
                                      _loadDashboardData();
                                    },
                                    child: const Text('Konfirmasi Tiba >'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistory() {
    if (_isLoadingData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_receivedHistory.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 160),
            Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada penerimaan bahan yang selesai',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _receivedHistory.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = _receivedHistory[index];
          final hasPhoto = item.podInfo.hasPhotoUrl;

          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ShipmentDetailScreen(
                    poNumber: item.purchaseOrder,
                    statusLabel: item.statusLabel,
                    kitchenName: _buildKitchenLabel(),
                    supplierName: item.supplierName,
                    orderDateText: item.timeInfo,
                    confirmationDateText: item.confirmationDateText,
                    receivedQtyText: item.receivedQtyText,
                    attendeeCount: item.attendeeCount,
                    podInfo: item.podInfo,
                    items: item.itemDetails,
                  ),
                ),
              );
            },
            child: CustomCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.supplierName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.statusLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.successGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bahan: ${item.items}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        hasPhoto
                            ? Icons.photo_outlined
                            : Icons.image_not_supported_outlined,
                        size: 15,
                        color: hasPhoto
                            ? AppColors.primaryNavy
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        hasPhoto
                            ? 'Foto bukti serah terima tersedia'
                            : 'Tanpa foto bukti serah terima',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: hasPhoto
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: hasPhoto
                              ? AppColors.primaryNavy
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.purchaseOrder} • ${item.timeInfo}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lihat Detail',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryNavy,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: AppColors.primaryNavy,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionCard({
    required String title,
    String? subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.1),
              radius: 20,
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}