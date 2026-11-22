import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';

/// Konten Tab Profil Dapur
class KitchenProfileTab extends StatefulWidget {
  const KitchenProfileTab({super.key});

  @override
  State<KitchenProfileTab> createState() => _KitchenProfileTabState();
}

class _KitchenProfileTabState extends State<KitchenProfileTab> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  String _displayName = 'Dapur MBG Purwokerto 01';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _displayName);
    _emailController = TextEditingController(
      text: 'dapur.purwokerto01@example.com',
    );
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
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CircleAvatar(
                radius: 50,
                backgroundColor: AppColors.primaryNavy.withValues(alpha: 0.1),
                child: const Icon(
                  Icons.restaurant,
                  size: 50,
                  color: AppColors.primaryNavy,
                ),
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
              child: Text('Mitra Dapur MBG', style: AppTextStyles.bodySmall),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Dapur',
                prefixIcon: Icon(Icons.restaurant_outlined),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama dapur wajib diisi';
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
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Email wajib diisi';
                }
                final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                if (!emailRegex.hasMatch(value.trim())) {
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
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nomor telepon wajib diisi';
                }
                final phoneRegex = RegExp(r'^\+?[0-9]+$');
                if (!phoneRegex.hasMatch(value.trim())) {
                  return 'Nomor telepon hanya boleh angka (boleh diawali +)';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            CustomButton(label: 'Simpan Perubahan', onPressed: _handleSave),
            const SizedBox(height: 16),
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
