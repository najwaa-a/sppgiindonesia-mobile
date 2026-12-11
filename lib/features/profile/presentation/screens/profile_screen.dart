import 'package:flutter/material.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import '../../data/datasources/profile_local_datasource.dart';
import '../widgets/profile_view.dart';

/// Layar mandiri untuk melihat & memperbarui profil pengguna
class ProfileScreen extends StatefulWidget {
  final String? role;

  const ProfileScreen({super.key, this.role});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _resolvedRole;

  @override
  void initState() {
    super.initState();
    if (widget.role != null && widget.role!.isNotEmpty) {
      _resolvedRole = widget.role;
    } else {
      _resolveRole();
    }
  }

  Future<void> _resolveRole() async {
    final savedRole = await ProfileLocalDataSource().getSavedRole();
    if (!mounted) return;
    setState(() {
      _resolvedRole = (savedRole != null && savedRole.isNotEmpty)
          ? savedRole
          : AppConstants.roleKitchen;
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = _resolvedRole;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Pengguna'),
      ),
      body: role == null
          ? const Center(child: CircularProgressIndicator())
          : ProfileView(role: role),
    );
  }
}
