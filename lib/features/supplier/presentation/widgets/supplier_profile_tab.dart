import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';

/// Widget avatar profil dengan opsi photoUrl atau fallback ikon default
class ProfileAvatar extends StatelessWidget {
  final String? photoUrl;
  final double radius;

  const ProfileAvatar({
    super.key,
    this.photoUrl,
    this.radius = 50,
  });

  @override
  Widget build(BuildContext context) {
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(photoUrl!),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryNavy.withValues(alpha: 0.1),
      child: Icon(
        Icons.storefront,
        size: radius,
        color: AppColors.primaryNavy,
      ),
    );
  }
}

/// Konten Tab Profil Supplier
class SupplierProfileTab extends StatefulWidget {
  const SupplierProfileTab({super.key});

  @override
  State<SupplierProfileTab> createState() => _SupplierProfileTabState();
}

class _SupplierProfileTabState extends State<SupplierProfileTab> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  String _displayName = 'Koperasi Tani Makmur';
  final String? _photoUrl = null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _displayName);
    _emailController = TextEditingController(text: 'koperasi.tanimakmur@example.com');
    _phoneController = TextEditingController(text: '+6281234567890');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _handleSave() {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _displayName = _nameController.text.trim();
      });

      // TODO: Nanti update data ke tabel profil user di Supabase.

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Foto Profil (Default)
            Center(
              child: ProfileAvatar(
                photoUrl: _photoUrl,
                radius: 50,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _displayName,
                style: AppTextStyles.headingSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Supplier Pangan Terverifikasi',
                style: AppTextStyles.bodySmall,
              ),
            ),
            const SizedBox(height: 24),

            // 2. Form Data Diri
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap / Nama Entitas',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Nama wajib diisi';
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
            const SizedBox(height: 24),

            // 3. Tombol Simpan
            CustomButton(
              label: 'Simpan Perubahan',
              onPressed: _handleSave,
            ),
            const SizedBox(height: 16),

            // 4. Tombol Keluar
            CustomCard(
              onTap: () => context.go('/'),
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
          ],
        ),
      ),
    );
  }
}

