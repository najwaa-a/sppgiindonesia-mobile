import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';
import 'package:posmbg_mobile/features/supplier/presentation/widgets/supplier_profile_tab.dart';
import 'package:posmbg_mobile/features/supplier/shipment/presentation/screens/shipment_detail_screen.dart';

class _SupplierOrderItem {
  final int id;
  final String orderNumber;
  final String kitchenName;
  final String supplierName;
  final String items;
  final List<ShipmentItemDetail> itemDetails;
  final String statusRaw;
  final String statusLabel;
  final String scheduleInfo;
  final String timeInfo;
  final String? confirmationDateText;
  final String? receivedQtyText;
  final int? attendeeCount;
  final ParsedPodInfo podInfo;

  const _SupplierOrderItem({
    required this.id,
    required this.orderNumber,
    required this.kitchenName,
    required this.supplierName,
    required this.items,
    this.itemDetails = const [],
    required this.statusRaw,
    required this.statusLabel,
    required this.scheduleInfo,
    required this.timeInfo,
    this.confirmationDateText,
    this.receivedQtyText,
    this.attendeeCount,
    this.podInfo = const ParsedPodInfo(),
  });
}

/// Dashboard Utama Role Mitra Supplier Pangan terhubung Supabase
class SupplierDashboardScreen extends StatefulWidget {
  const SupplierDashboardScreen({super.key});

  @override
  State<SupplierDashboardScreen> createState() =>
      _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen> {
  int _selectedIndex = 0;
  ProfileEntity _profile = ProfileModel.defaultForRole(
    AppConstants.roleSupplier,
  );

  bool _isLoadingData = true;
  List<_SupplierOrderItem> _activeOrders = [];
  List<_SupplierOrderItem> _completedHistory = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await _loadProfile();
    await _loadDashboardData();
  }

  Future<void> _loadProfile() async {
    try {
      final loaded = await ProfileRepositoryImpl().getProfile(
        fallbackRole: AppConstants.roleSupplier,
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
            .select('id, supplier_business_name, name, type'),
        client.from(SupabaseTables.products).select('id, name, unit_id'),
        client.from(SupabaseTables.units).select('id, short_name, actual_name'),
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
      final confirmationRows = List.from(results[4] as List);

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

      final confirmedTxIds = <int>{};
      final Map<int, List<dynamic>> confirmationsByTx = {};
      for (final c in confirmationRows) {
        final txId = _toInt(c['transaction_id']);
        if (txId == null) continue;
        confirmedTxIds.add(txId);
        confirmationsByTx
            .putIfAbsent(txId, () => [])
            .add(Map<String, dynamic>.from(c as Map));
      }

      final contactMap = <int, String>{};
      int? matchedContactId;
      final profileNameLower = _profile.fullName.trim().toLowerCase();

      for (final c in contactRows) {
        final id = _toInt(c['id']);
        if (id == null) continue;
        final contactType = (c['type'] ?? '').toString().toLowerCase();
        final business = (c['supplier_business_name'] ?? '').toString().trim();
        final person = (c['name'] ?? '').toString().trim();
        final displayName = business.isNotEmpty
            ? business
            : (person.isNotEmpty ? person : 'Supplier #$id');
        contactMap[id] = displayName;

        if (contactType == 'supplier' &&
            profileNameLower.isNotEmpty &&
            (displayName.toLowerCase().contains(profileNameLower) ||
                profileNameLower.contains(displayName.toLowerCase()))) {
          matchedContactId = id;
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

      final relevantTxRows = matchedContactId != null
          ? txRows
                .where((t) => _toInt(t['contact_id']) == matchedContactId)
                .toList()
          : txRows;

      final txIds = relevantTxRows
          .map((t) => _toInt(t['id']))
          .whereType<int>()
          .toList();

      final linesByTx = <int, List<String>>{};
      final itemDetailsByTx = <int, List<ShipmentItemDetail>>{};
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

          linesByTx
              .putIfAbsent(txId, () => [])
              .add('$prodName $qtyText'.trim());
          itemDetailsByTx
              .putIfAbsent(txId, () => [])
              .add(ShipmentItemDetail(name: prodName, quantityText: qtyText));
        }
      }

      final active = <_SupplierOrderItem>[];
      final history = <_SupplierOrderItem>[];

      for (final tx in relevantTxRows) {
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

        final rawDate = (tx['transaction_date'] ?? tx['created_at'] ?? '')
            .toString();
        final formattedDate = _formatDateTime(rawDate);
        final shipDetails = (tx['shipping_details'] ?? '').toString().trim();

        final isCompleted =
            status == 'received' || shippingStatus == 'delivered';

        if (isCompleted) {
          if (confirmedTxIds.contains(id) || itemList.isNotEmpty) {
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
              _SupplierOrderItem(
                id: id,
                orderNumber: poCode,
                kitchenName: defaultKitchenLabel,
                supplierName: supplierName,
                items: itemsText,
                itemDetails: itemDetailsByTx[id] ?? const [],
                statusRaw: 'delivered',
                statusLabel: 'Selesai',
                scheduleInfo: shipDetails,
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
          final isShipped = shippingStatus == 'shipped';
          final isPacked = shippingStatus == 'packed';
          final label = isShipped
              ? 'Sedang Dikirim'
              : (isPacked ? 'Siap Kirim' : 'Perlu Diproses');

          active.add(
            _SupplierOrderItem(
              id: id,
              orderNumber: poCode,
              kitchenName: defaultKitchenLabel,
              supplierName: supplierName,
              items: itemsText,
              statusRaw: shippingStatus.isNotEmpty ? shippingStatus : status,
              statusLabel: label,
              scheduleInfo: shipDetails.isNotEmpty
                  ? shipDetails
                  : 'Order: $formattedDate',
              timeInfo: formattedDate,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _activeOrders = active;
        _completedHistory = history;
        _isLoadingData = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingData = false);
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

  Future<void> _handleAppBarLogout() async {
    await ProfileRepositoryImpl().logout();
    if (!mounted) return;
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _selectedIndex == 0
          ? null
          : AppBar(
              toolbarHeight: 72,
              title: Text(
                _selectedIndex == 1 ? 'Riwayat Pengiriman' : 'Profil',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
      body: _buildBody(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) {
            setState(() => _selectedIndex = index);
          },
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
        return _buildBeranda();
      case 1:
        return _buildRiwayat();
      case 2:
        return _buildProfil();
      default:
        return _buildBeranda();
    }
  }

  Widget _buildBeranda() {
    final totalActive = _activeOrders.length;
    final shippingCount = _activeOrders
        .where((o) => o.statusRaw == 'shipped')
        .length;
    final pendingPackCount = totalActive - shippingCount;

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
                child: Row(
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
                                    : 'S',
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
                                : 'Supplier',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _profile.roleLabel,
                            style: const TextStyle(
                              color: Color(0xFFD7DCF7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _loadDashboardData,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Muat Ulang Data',
                    ),
                    IconButton(
                      onPressed: _handleAppBarLogout,
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Keluar',
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.secondaryNavy, AppColors.darkNavy],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pengantaran Bahan Aktif',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          totalActive > 0
                              ? '$totalActive Pesanan Masuk dari Dapur'
                              : 'Tidak ada pesanan aktif saat ini',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentAmber,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$shippingCount Sedang Dikirim',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$pendingPackCount Perlu Dikemas',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Manajemen Order Supplier',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSupplierTile(
                          title: 'Pesanan Masuk',
                          subtitle: 'Checklist PO dari Dapur',
                          icon: Icons.inbox_outlined,
                          color: AppColors.primaryNavy,
                          onTap: () async {
                            await context.push('/supplier/incoming-orders');
                            _loadDashboardData();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSupplierTile(
                          title: 'Status Pengiriman',
                          subtitle: 'Kemas & Kirim Armada',
                          icon: Icons.local_shipping_outlined,
                          color: AppColors.accentAmber,
                          onTap: () async {
                            await context.push('/supplier/shipment');
                            _loadDashboardData();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildSupplierTile(
                    title: 'Upload Bukti Serah Terima (PoD)',
                    subtitle:
                        'Foto bukti timbangan & tanda tangan penerima di dapur',
                    icon: Icons.camera_alt_outlined,
                    color: AppColors.successGreen,
                    onTap: () async {
                      await context.push('/supplier/proof-of-delivery');
                      _loadDashboardData();
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Jadwal Pengantaran Aktif',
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
                  else if (_activeOrders.isEmpty)
                    CustomCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Belum ada pesanan baru dari Dapur MBG',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Purchase Order baru yang dibuat oleh pihak Dapur akan otomatis muncul di sini.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _activeOrders.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final order = _activeOrders[index];
                        return CustomCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${order.orderNumber} • ${order.kitchenName}',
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
                                      color: AppColors.accentAmber.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      order.statusLabel,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tujuan Supplier: ${order.supplierName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Barang: ${order.items}',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const Divider(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      order.scheduleInfo,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: () async {
                                      await context.push(
                                        '/supplier/shipment?transactionId=${order.id}',
                                      );
                                      _loadDashboardData();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                    child: const Text(
                                      'Update Status',
                                      style: TextStyle(fontSize: 12),
                                    ),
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

  Widget _buildRiwayat() {
    if (_isLoadingData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_completedHistory.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 160),
            Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Text(
                  'Belum ada pengiriman yang selesai',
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
        padding: const EdgeInsets.all(16.0),
        itemCount: _completedHistory.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = _completedHistory[index];
          final hasPhoto = item.podInfo.hasPhotoUrl;

          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ShipmentDetailScreen(
                    poNumber: item.orderNumber,
                    statusLabel: item.statusLabel,
                    kitchenName: item.kitchenName,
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
                          item.kitchenName,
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
                    'Barang: ${item.items}',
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
                          '${item.orderNumber} • ${item.timeInfo}',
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

  Widget _buildProfil() {
    return SupplierProfileTab(
      onProfileUpdated: (updated) {
        setState(() => _profile = updated);
      },
    );
  }

  Widget _buildSupplierTile({
    required String title,
    required String subtitle,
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
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}