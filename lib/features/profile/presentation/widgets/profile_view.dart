import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import '../../data/models/profile_model.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/entities/profile_entity.dart';
import '../../domain/repositories/profile_repository.dart';
import 'profile_avatar.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';

/// Komponen utama tampilan & form edit profil untuk Dapur MBG maupun Supplier
class ProfileView extends StatefulWidget {
  final String role;
  final ProfileRepository? repository;
  final ValueChanged<ProfileEntity>? onProfileUpdated;

  const ProfileView({
    super.key,
    required this.role,
    this.repository,
    this.onProfileUpdated,
  });

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final ProfileRepository _repository;
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _entityCodeController;
  late final TextEditingController _addressController;

  late ProfileEntity _profile;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ProfileRepositoryImpl();
    _profile = ProfileModel.defaultForRole(widget.role);
    _nameController = TextEditingController(text: _profile.fullName);
    _emailController = TextEditingController(text: _profile.email);
    _phoneController = TextEditingController(text: _profile.phone);
    _entityCodeController = TextEditingController(text: _profile.entityCode ?? '');
    _addressController = TextEditingController(text: _profile.address ?? '');
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _entityCodeController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final loaded = await _repository.getProfile(fallbackRole: widget.role);
      if (!mounted) return;
      setState(() {
        _profile = loaded;
        _nameController.text = loaded.fullName;
        _emailController.text = loaded.email;
        _phoneController.text = loaded.phone;
        _entityCodeController.text = loaded.entityCode ?? '';
        _addressController.text = loaded.address ?? '';
      });

      if (loaded.id.startsWith('demo-')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Mode default aktif | init: ${SupabaseService.isInitialized} | auth: ${SupabaseService.currentUser?.email ?? "kosong"}',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat profil: $e')),
      );
    }
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);

    final updatedEntity = _profile.copyWith(
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      entityCode: _entityCodeController.text.trim().isEmpty
          ? null
          : _entityCodeController.text.trim(),
      address: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
    );

    try {
      final saved = await _repository.updateProfile(updatedEntity);
      if (!mounted) return;
      setState(() {
        _profile = saved;
        _isSaving = false;
      });
      widget.onProfileUpdated?.call(saved);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui profil: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  Future<void> _showEditPhotoDialog() async {
    final controller = TextEditingController(text: _profile.photoUrl ?? '');
    final result = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Foto Profil'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'URL Foto Profil',
            hintText: 'https://contoh.com/foto.jpg',
            prefixIcon: Icon(Icons.link),
          ),
        ),
        actions: [
          if (_profile.photoUrl != null && _profile.photoUrl!.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(''),
              child: const Text(
                'Hapus Foto',
                style: TextStyle(color: AppColors.errorRed),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result == null || !mounted) return;

    final updated = result.isEmpty
        ? _profile.copyWith(clearPhotoUrl: true)
        : _profile.copyWith(photoUrl: result);

    final saved = await _repository.updateProfile(updated);
    if (!mounted) return;
    setState(() => _profile = saved);
    widget.onProfileUpdated?.call(saved);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isEmpty ? 'Foto profil dihapus' : 'Foto profil diperbarui',
        ),
        backgroundColor: AppColors.successGreen,
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Kata Sandi'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kata Sandi Baru',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (value) {
                  if (value == null || value.length < 6) {
                    return 'Minimal 6 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi',
                  prefixIcon: Icon(Icons.lock_reset_outlined),
                ),
                validator: (value) {
                  if (value != passwordController.text) {
                    return 'Konfirmasi kata sandi tidak cocok';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    final newPassword = passwordController.text;
    passwordController.dispose();
    confirmController.dispose();

    if (confirmed != true || !mounted) return;

    try {
      await _repository.changePassword(newPassword);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kata sandi berhasil diperbarui'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah kata sandi: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  Future<void> _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari sesi akun ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) return;

    await _repository.logout();
    if (!mounted) return;

    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKitchen = _profile.isKitchen;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header Foto & Identitas Akun
            Center(
              child: ProfileAvatar(
                photoUrl: _profile.photoUrl,
                role: _profile.role,
                radius: 50,
                onEditTap: _showEditPhotoDialog,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _profile.fullName,
                style: AppTextStyles.headingSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _profile.roleLabel,
                    style: AppTextStyles.bodySmall,
                  ),
                  if (_profile.isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified,
                      size: 15,
                      color: AppColors.successGreen,
                    ),
                  ],
                ],
              ),
            ),
            if (_profile.entityCode != null &&
                _profile.entityCode!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryNavy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'ID: ${_profile.entityCode}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryNavy,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),

            // 2. Ringkasan Status Akun
            CustomCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: AppColors.surfaceSecondary,
              child: Row(
                children: [
                  Expanded(
                    child: _buildInfoMetric(
                      label: 'Peran Sistem',
                      value: isKitchen ? 'Dapur MBG' : 'Supplier',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 28,
                    color: AppColors.divider,
                  ),
                  Expanded(
                    child: _buildInfoMetric(
                      label: 'Status Akun',
                      value: _profile.isVerified ? 'Terverifikasi' : 'Menunggu',
                      valueColor: _profile.isVerified
                          ? AppColors.successGreen
                          : AppColors.warningOrange,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. Form Data Profil
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: _profile.nameFieldLabel,
                prefixIcon: Icon(
                  isKitchen ? Icons.restaurant_outlined : Icons.person_outline,
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return isKitchen
                      ? 'Nama dapur wajib diisi'
                      : 'Nama wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Email wajib diisi';
                }
                final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                if (!emailRegex.hasMatch(v.trim())) {
                  return 'Format email tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor WhatsApp / HP',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Nomor telepon wajib diisi';
                }
                final phoneRegex = RegExp(r'^\+?[0-9]+$');
                if (!phoneRegex.hasMatch(v.trim())) {
                  return 'Nomor telepon hanya boleh angka (boleh diawali +)';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _entityCodeController,
              decoration: InputDecoration(
                labelText: isKitchen ? 'Kode Unit Dapur' : 'Kode Mitra Supplier',
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _addressController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Alamat Lengkap',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 24),

            // 4. Tombol Simpan
            CustomButton(
              label: 'Simpan Perubahan',
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _handleSave,
            ),
            const SizedBox(height: 20),

            // 5. Pengaturan & Keamanan Akun
            Text(
              'Keamanan & Aplikasi',
              style: AppTextStyles.headingSmall.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 10),
            CustomCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.lock_outline,
                      color: AppColors.primaryNavy,
                    ),
                    title: const Text(
                      'Ubah Kata Sandi',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Perbarui keamanan akses akun Anda',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _showChangePasswordDialog,
                  ),
                  const Divider(height: 1, color: AppColors.divider),
                  ListTile(
                    leading: const Icon(
                      Icons.info_outline,
                      color: AppColors.primaryNavy,
                    ),
                    title: const Text(
                      'Versi Aplikasi',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      '${AppConstants.appName} Mobile',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      'v${AppConstants.appVersion}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 6. Tombol Keluar
            CustomCard(
              onTap: _handleLogout,
              color: AppColors.errorRed,
              child: const Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      'Keluar',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoMetric({
    required String label,
    required String value,
    Color valueColor = AppColors.primaryNavy,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
