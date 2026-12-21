import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/widgets/app_logo.dart';
import 'package:posmbg_mobile/features/profile/data/datasources/profile_local_datasource.dart';
import 'package:posmbg_mobile/features/profile/data/datasources/profile_remote_datasource.dart';

/// Halaman Home / Welcoming Onboarding SPPGIndonesia Mobile
/// Terdiri dari 3 halaman swipeable:
/// - Slide 1: Welcome & Overview Ekosistem MBG
/// - Slide 2: Sinergi 2 Aktor Lapangan (Dapur MBG & Supplier)
/// - Slide 3: Form Login Langsung dengan tautan ke pendaftaran (Sign Up)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _pageController = PageController();

  // Form state untuk Slide 3 (Form Login)
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _selectedRole = AppConstants.roleKitchen;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _pageController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      String effectiveRole = _selectedRole;
      final localSource = ProfileLocalDataSource();

      if (!SupabaseService.isInitialized) {
        throw Exception('Koneksi Supabase belum siap. Periksa file .env');
      }

      await SupabaseService.signIn(email: email, password: password);

      final remoteProfile = await ProfileRemoteDataSource().fetchCurrentProfile(
        fallbackRole: _selectedRole,
      );

      if (remoteProfile != null) {
        effectiveRole = remoteProfile.role;
        await localSource.cacheProfile(remoteProfile);
      }

      if (!mounted) return;
      if (effectiveRole == AppConstants.roleKitchen) {
        context.go('/kitchen/dashboard');
      } else {
        context.go('/supplier/dashboard');
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal masuk: ${e.message}'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _fillDemoAccount(String role) {
    setState(() {
      _selectedRole = role;
      if (role == AppConstants.roleKitchen) {
        _emailController.text = 'dapur.sentra@sppg.id';
        _passwordController.text = 'password123';
      } else {
        _emailController.text = 'supplier.berkah@sppg.id';
        _passwordController.text = 'password123';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: PageView(
          controller: _pageController,
          onPageChanged: (_) {},
          children: [
            _buildSlide1Welcome(),
            _buildSlide2Features(),
            _buildSlide3Login(),
          ],
        ),
      ),
    );
  }

  // ---------- Shared brand header (Stitch navy band) ----------
  Widget _buildBrandHeader({
    required String eyebrow,
    required String title,
    required String subtitle,
    bool showSkip = true,
    bool compact = false,
  }) {
    return Container(
      width: double.infinity,
      color: AppColors.primaryNavy,
      padding: EdgeInsets.fromLTRB(16, compact ? 20 : 20, 16, compact ? 20 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppLogo(
                size: 56,
                border: Border.fromBorderSide(
                  BorderSide(color: Color(0x33E0E0FF)),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SPPGIndonesia',
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Logistik Pangan MBG',
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFFE0E0FF),
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              if (showSkip)
                InkWell(
                  onTap: () => _goToPage(2),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Lewati',
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFE0E0FF),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.chevron_right, size: 16, color: Color(0xFFE0E0FF)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 16 : 24),
          Text(
            eyebrow.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFFE0E0FF),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'RedHatText',
              fontSize: compact ? 20 : 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.4,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: compact ? 12 : 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFFE0E0FF),
              height: compact ? 1.5 : 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterNav({
    required int step, // 0-based
    required String buttonLabel,
    required VoidCallback onNext,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Row(
            children: List.generate(3, (i) {
              final active = i == step;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 4),
                width: active ? 24 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? AppColors.primaryNavy : AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
          const Spacer(),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    buttonLabel,
                    style: const TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SLIDE 1: WELCOME & OVERVIEW MBG (Stitch 1:1)
  // ==========================================
  Widget _buildSlide1Welcome() {
    return Column(
      children: [
        _buildBrandHeader(
          eyebrow: 'Program Makan Bergizi Gratis',
          title: 'Pengadaan & Distribusi Pangan Terintegrasi',
          subtitle:
              'Solusi digital terpadu untuk Dapur MBG dan Supplier dalam menjamin kelancaran pasokan bahan baku makanan anak sekolah.',
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceSecondary,
                    border: Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cepat • Rapi • Transparan',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Mulai dari pembuatan PO bulanan/perlu hingga serah terima timbangan lapangan terverifikasi.',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildOnboardingListItem(
                  icon: Icons.local_shipping_outlined,
                  title: 'Real-Time Tracking',
                  subtitle: 'Pantau status pengantaran dari gudang supplier hingga dapur',
                ),
                const Divider(height: 1, color: AppColors.divider),
                _buildOnboardingListItem(
                  icon: Icons.scale_outlined,
                  title: 'Cek Timbangan',
                  subtitle: 'Verifikasi berat fisik dan bukti serah terima di lokasi',
                ),
                const Divider(height: 1, color: AppColors.divider),
                _buildOnboardingListItem(
                  icon: Icons.fact_check_outlined,
                  title: 'Audit Trail',
                  subtitle: 'Riwayat PO, surat jalan, dan invoice tercatat rapi',
                ),
                const Divider(height: 1, color: AppColors.divider),
              ],
            ),
          ),
        ),
        _buildFooterNav(
          step: 0,
          buttonLabel: 'Lanjut',
          onNext: () => _goToPage(1),
        ),
      ],
    );
  }

  Widget _buildOnboardingListItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: AppColors.surfaceSecondary,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AppColors.primaryNavy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SLIDE 2: SINERGI 2 ROLE LAPANGAN (Stitch 1:1)
  // ==========================================
  Widget _buildSlide2Features() {
    return Column(
      children: [
        _buildBrandHeader(
          eyebrow: 'Kolaborasi Dua Pihak',
          title: 'Dapur MBG & Supplier Dalam Satu Sistem',
          subtitle:
              'Hubungan transparan antara tim pemesan dan mitra penyedia bahan pangan tanpa miskomunikasi.',
          compact: true,
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                _buildRoleSection(
                  icon: Icons.restaurant_outlined,
                  title: 'Dapur MBG (Penerima)',
                  badgeLabel: 'Serba Otomatis',
                  badgeBg: const Color(0xFFF1EFFF),
                  badgeFg: const Color(0xFF1E2676),
                  items: const [
                    'Katalog bahan pangan segar dan harga terstandar',
                    'Buat Purchase Order (PO) sesuai kuota porsi harian',
                    'Konfirmasi penerimaan dengan foto timbangan fisik',
                  ],
                ),
                const Divider(height: 1, color: AppColors.divider),
                _buildRoleSection(
                  icon: Icons.local_shipping_outlined,
                  title: 'Supplier (Penyedia)',
                  badgeLabel: 'Mitra Bahan Baku',
                  badgeBg: const Color(0xFFFFEEDC),
                  badgeFg: const Color(0xFF624000),
                  items: const [
                    'Notifikasi instan pesanan masuk dari pihak dapur',
                    'Atur jadwal pengiriman dan cetak Surat Jalan digital',
                    'Lacak penyelesaian invoice dan unggah bukti serah terima',
                  ],
                ),
                const Divider(height: 1, color: AppColors.divider),
              ],
            ),
          ),
        ),
        _buildFooterNav(
          step: 1,
          buttonLabel: 'Ke Form Login',
          onNext: () => _goToPage(2),
        ),
      ],
    );
  }

  Widget _buildRoleSection({
    required IconData icon,
    required String title,
    required String badgeLabel,
    required Color badgeBg,
    required Color badgeFg,
    required List<String> items,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primaryNavy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.check, size: 16, color: AppColors.primaryNavy),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SLIDE 3: FORM LOGIN (Stitch 1:1, logic preserved)
  // ==========================================
  Widget _buildSlide3Login() {
    return Column(
      children: [
        // Navy portal header (matches Stitch Login)
        Container(
          width: double.infinity,
          color: AppColors.primaryNavy,
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppLogo(
                    size: 72,
                    borderRadius: 10,
                    border: Border.fromBorderSide(
                      BorderSide(color: Color(0x33E0E0FF)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SPPGIndonesia',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Logistik Pangan MBG',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 12,
                          color: Color(0xFFE0E0FF),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'PORTAL OPERASIONAL',
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFE0E0FF),
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Masuk ke Akun Anda',
                style: TextStyle(
                  fontFamily: 'RedHatText',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.4,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Masukkan email dan kata sandi untuk mengakses dashboard operasional.',
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 12,
                  color: Color(0xFFE0E0FF),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),

        // Form
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Role selector (kept for logic; styled native/compact)
                  const Text(
                    'Pilih Peran',
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildRoleChip(
                          label: 'Dapur MBG',
                          icon: Icons.restaurant_outlined,
                          role: AppConstants.roleKitchen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildRoleChip(
                          label: 'Supplier',
                          icon: Icons.local_shipping_outlined,
                          role: AppConstants.roleSupplier,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Email
                  const Text(
                    'Email Akun',
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'nama@sppg.id',
                      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                      prefixIcon: const Icon(Icons.mail_outline, size: 18, color: AppColors.textMuted),
                      filled: true,
                      fillColor: AppColors.surfaceSecondary,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.primaryNavy, width: 1),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Email wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password
                  const Text(
                    'Kata Sandi',
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: const TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Masukkan kata sandi',
                      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                      prefixIcon: const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceSecondary,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.divider),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.primaryNavy, width: 1),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Kata sandi wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // Submit
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryNavy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.login, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Masuk',
                                  style: TextStyle(
                                    fontFamily: 'InstrumentSans',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Register link (Stitch)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Belum memiliki akun?',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/register'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Daftar Sekarang',
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryNavy,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 12),

                  // Demo helper (kept, discreet)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Akses Demo Pengujian',
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _fillDemoAccount(AppConstants.roleKitchen),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primaryNavy,
                                  side: const BorderSide(color: AppColors.divider),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Akun Dapur', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _fillDemoAccount(AppConstants.roleSupplier),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primaryNavy,
                                  side: const BorderSide(color: AppColors.divider),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Akun Supplier', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  const Text(
                    'SPPGIndonesia • Sistem Logistik Pangan Terintegrasi',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleChip({
    required String label,
    required IconData icon,
    required String role,
  }) {
    final selected = _selectedRole == role;
    return InkWell(
      onTap: () => setState(() => _selectedRole = role),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryNavy : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? AppColors.primaryNavy : AppColors.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}