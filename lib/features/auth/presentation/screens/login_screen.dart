import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/app_logo.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/features/profile/data/datasources/profile_local_datasource.dart';
import 'package:posmbg_mobile/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';

/// Layar Login dengan deteksi peran otomatis dari Supabase (Dapur MBG / Supplier)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      final localSource = ProfileLocalDataSource();

      if (!SupabaseService.isInitialized) {
        throw Exception('Koneksi Supabase belum siap. Periksa file .env');
      }

      final authRes = await SupabaseService.signIn(
        email: email,
        password: password,
      );

      final user = authRes.user;
      if (user == null) {
        throw Exception('Sesi user Supabase tidak terbentuk.');
      }

      final metaRole = (user.userMetadata?['role'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

      final remoteProfile = await ProfileRemoteDataSource().fetchCurrentProfile(
        fallbackRole: metaRole,
      );

      final rawRole = (remoteProfile?.role ?? metaRole).trim().toLowerCase();
      final kitchenRole = AppConstants.roleKitchen;
      final supplierRole = AppConstants.roleSupplier;
      final isKitchen = rawRole == kitchenRole.toLowerCase();
      final isSupplier = rawRole == supplierRole.toLowerCase();

      if (!isKitchen && !isSupplier) {
        try {
          await SupabaseService.client.auth.signOut();
        } catch (_) {}
        throw Exception(
          'Peran akun belum terdaftar pada profil. Pastikan akun sudah memiliki peran Dapur MBG atau Supplier.',
        );
      }

      final effectiveRole = isKitchen ? kitchenRole : supplierRole;

      if (remoteProfile != null) {
        await localSource.cacheProfile(remoteProfile);
      } else {
        final base = ProfileModel.defaultForRole(effectiveRole);
        final fallbackProfile = ProfileModel.fromEntity(
          base.copyWith(
            fullName: (user.userMetadata?['full_name'] ?? '').toString().trim(),
            email: user.email ?? email,
            phone: (user.userMetadata?['phone'] ?? '').toString().trim(),
            entityCode: '',
            address: '',
          ),
        );
        await localSource.cacheProfile(fallbackProfile);
      }

      if (!mounted) return;
      final roleLabel = isKitchen ? 'Dapur MBG' : 'Supplier';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil masuk sebagai $roleLabel (${user.email})'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      if (isKitchen) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Center(
                  child: AppLogo(
                    size: 108,
                    borderRadius: 22,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Masuk ke SPPGIndonesia',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headingLarge.copyWith(fontSize: 28),
                ),
                const SizedBox(height: 10),
                Text(
                  'Kelola pengadaan, distribusi, dan konfirmasi bahan pangan MBG dalam satu portal operasional.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.divider),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF101828).withValues(alpha: 0.04),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          hintText: 'nama@sppg.id',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Email wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Kata sandi',
                          hintText: 'Masukkan kata sandi',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Kata sandi wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 22),
                      CustomButton(
                        label: _isLoading ? 'Memproses...' : 'Masuk',
                        onPressed: _handleLogin,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Belum punya akun? ',
                      style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/register'),
                      child: Text(
                        'Daftar sekarang',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontSize: 13,
                          color: AppColors.primaryNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}