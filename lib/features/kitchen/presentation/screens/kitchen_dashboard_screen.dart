import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:posmbg_mobile/features/kitchen/presentation/widgets/kitchen_profile_tab.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';

class _KitchenHistoryItem {
  final String purchaseOrder;
  final String supplierName;
  final String items;
  final String receivedTime;

  const _KitchenHistoryItem({
    required this.purchaseOrder,
    required this.supplierName,
    required this.items,
    required this.receivedTime,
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
  ProfileEntity _profile = ProfileModel.defaultForRole(AppConstants.roleKitchen);

  @override
  void initState() {
    super.initState();
    _loadProfile();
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

  static const List<_KitchenHistoryItem> _dummyHistory = [
    _KitchenHistoryItem(
      purchaseOrder: 'PO-20261122-001',
      supplierName: 'Koperasi Tani Makmur',
      items: 'Beras Rojolele 100 Kg, Wortel 25 Kg',
      receivedTime: 'Hari ini, 04:45 WIB',
    ),
    _KitchenHistoryItem(
      purchaseOrder: 'PO-20261121-003',
      supplierName: 'Koperasi Peternak Mandiri',
      items: 'Daging Ayam 50 Kg, Telur 30 Kg',
      receivedTime: 'Kemarin, 05:10 WIB',
    ),
    _KitchenHistoryItem(
      purchaseOrder: 'PO-20261120-002',
      supplierName: 'Kelompok Tani Sayur Segar',
      items: 'Sayur Bayam 40 Kg, Tempe 20 Kg',
      receivedTime: '20 Nov 2026, 05:00 WIB',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _selectedIndex == 0
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: InkWell(
                  onTap: () => setState(() => _selectedIndex = 2),
                  borderRadius: BorderRadius.circular(20),
                  child: CircleAvatar(
                    backgroundColor: AppColors.primaryNavy,
                    backgroundImage:
                        (_profile.photoUrl != null && _profile.photoUrl!.isNotEmpty)
                            ? NetworkImage(_profile.photoUrl!)
                            : null,
                    child: (_profile.photoUrl != null && _profile.photoUrl!.isNotEmpty)
                        ? null
                        : const Icon(Icons.person, color: Colors.white),
                  ),
                ),
              )
            : null,
        title: _selectedIndex == 0
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _profile.fullName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Petugas: Koki Lapangan',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              )
            : Text(
                _selectedIndex == 1 ? 'Riwayat Penerimaan' : 'Profil',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
      ),
      body: _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: AppColors.primaryNavy,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Beranda'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Riwayat'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildHome();
      case 1:
        return _buildHistory();
      case 2:
        return KitchenProfileTab(
          onProfileUpdated: (updated) {
            setState(() => _profile = updated);
          },
        );
      default:
        return _buildHome();
    }
  }

  Widget _buildHome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status Produksi Masak Hari Ini
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Target Masak Esok Hari',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentAmber,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '1.200 Porsi',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Menu: Nasi Ayam Suwir & Sayur Sop',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Status Bahan: Menunggu 2 pengiriman supplier',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Menu Aksi Cepat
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
                  onTap: () => context.push('/kitchen/purchase-order'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildActionCard(
            title: 'Konfirmasi Penerimaan Barang',
            subtitle: 'Verifikasi surat jalan kurir & timbangan di lokasi',
            icon: Icons.assignment_turned_in_outlined,
            color: AppColors.successGreen,
            onTap: () => context.push('/kitchen/receipt-confirmation'),
          ),
          const SizedBox(height: 24),

          // Pengiriman Aktif
          Text('Status Pengiriman Berjalan', style: AppTextStyles.headingSmall),
          const SizedBox(height: 12),
          CustomCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'PO-20261026-001',
                      style: TextStyle(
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
                        color: Colors.orange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'ON DELIVERY',
                        style: TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Supplier: Koperasi Peternak Mandiri',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Item: Ayam Potong 60 Kg, Telur 30 Kg',
                  style: TextStyle(fontSize: 13),
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Estimasi tiba: 05:00 WIB',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          context.push('/kitchen/receipt-confirmation'),
                      child: const Text('Konfirmasi Tiba >'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    if (_dummyHistory.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada penerimaan bahan yang selesai',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _dummyHistory.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = _dummyHistory[index];
        return CustomCard(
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
                    child: const Text(
                      'Diterima',
                      style: TextStyle(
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
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'PO: ${item.purchaseOrder}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    item.receivedTime,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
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
