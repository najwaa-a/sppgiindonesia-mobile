import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';
import 'package:posmbg_mobile/features/supplier/presentation/widgets/supplier_profile_tab.dart';

// TODO: Ganti data dummy dengan data Shipment berstatus COMPLETED dari Supabase.
class _RiwayatItem {
  final String orderNumber;
  final String kitchenName;
  final String items;
  final String completedTime;

  const _RiwayatItem({
    required this.orderNumber,
    required this.kitchenName,
    required this.items,
    required this.completedTime,
  });
}

/// Dashboard Utama Role Mitra Supplier Pangan
class SupplierDashboardScreen extends StatefulWidget {
  const SupplierDashboardScreen({super.key});

  @override
  State<SupplierDashboardScreen> createState() => _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen> {
  int _selectedIndex = 0;
  ProfileEntity _profile = ProfileModel.defaultForRole(AppConstants.roleSupplier);

  @override
  void initState() {
    super.initState();
    _loadProfile();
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

  Future<void> _handleAppBarLogout() async {
    await ProfileRepositoryImpl().logout();
    if (!mounted) return;
    context.go('/');
  }

  static const List<_RiwayatItem> _dummyRiwayat = [
    _RiwayatItem(
      orderNumber: 'ORD-20261122-001',
      kitchenName: 'Dapur MBG Purwokerto 01',
      items: 'Beras Rojolele 100 Kg, Wortel 25 Kg',
      completedTime: 'Hari ini, 04:45 WIB',
    ),
    _RiwayatItem(
      orderNumber: 'ORD-20261121-003',
      kitchenName: 'Dapur MBG Banyumas 02',
      items: 'Daging Ayam 50 Kg, Telur 30 Kg',
      completedTime: 'Kemarin, 05:10 WIB',
    ),
    _RiwayatItem(
      orderNumber: 'ORD-20261120-002',
      kitchenName: 'Dapur MBG Cilacap 01',
      items: 'Sayur Bayam 40 Kg, Tempe 20 Kg',
      completedTime: '20 Nov 2026, 05:00 WIB',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _selectedIndex == 0
            ? GestureDetector(
                onTap: () => setState(() => _selectedIndex = 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _profile.fullName,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _profile.roleLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              )
            : Text(
                _selectedIndex == 1 ? 'Riwayat Pengiriman' : 'Profil',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
        actions: _selectedIndex == 0
            ? [
                IconButton(
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () {},
                ),
                IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: _handleAppBarLogout,
                ),
              ]
            : null,
      ),
      body: _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Ringkasan Pengiriman Hari Ini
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
                  'Pengantaran Bahan Hari Ini',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 8),
                const Text(
                  '3 Pesanan Masuk (2 Wajib Subuh)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentAmber,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '1 Sedang Dikirim',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '2 Perlu Dikemas',
                        style: TextStyle(fontSize: 11, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Fitur Supplier Lapangan
          Text('Manajemen Order Supplier', style: AppTextStyles.headingSmall),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildSupplierTile(
                  title: 'Pesanan Masuk',
                  subtitle: 'Checklist PO dari Dapur',
                  icon: Icons.inbox_outlined,
                  color: AppColors.primaryNavy,
                  onTap: () => context.push('/supplier/incoming-orders'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildSupplierTile(
                  title: 'Status Pengiriman',
                  subtitle: 'Kemas & Kirim Armada',
                  icon: Icons.local_shipping_outlined,
                  color: AppColors.accentAmber,
                  onTap: () => context.push('/supplier/shipment'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildSupplierTile(
            title: 'Upload Bukti Serah Terima (PoD)',
            subtitle: 'Foto bukti timbangan & tanda tangan penerima di dapur',
            icon: Icons.camera_alt_outlined,
            color: AppColors.successGreen,
            onTap: () => context.push('/supplier/proof-of-delivery'),
          ),
          const SizedBox(height: 24),

          // Order Terdekat
          Text('Jadwal Pengantaran Prioritas', style: AppTextStyles.headingSmall),
          const SizedBox(height: 12),
          CustomCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Dapur MBG Purwokerto 01',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentAmber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Tiba 04:30 WIB',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Barang: Beras Rojolele 100 Kg, Wortel 25 Kg', style: TextStyle(fontSize: 13)),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Status: Diproses', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ElevatedButton(
                      onPressed: () => context.push('/supplier/shipment'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Update Status', style: TextStyle(fontSize: 12)),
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

  Widget _buildRiwayat() {
    if (_dummyRiwayat.isEmpty) {
      return const Center(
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
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16.0),
      itemCount: _dummyRiwayat.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = _dummyRiwayat[index];
        return CustomCard(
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Selesai',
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
                'Barang: ${item.items}',
                style: const TextStyle(fontSize: 13),
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order: ${item.orderNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    item.completedTime,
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
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }
}
