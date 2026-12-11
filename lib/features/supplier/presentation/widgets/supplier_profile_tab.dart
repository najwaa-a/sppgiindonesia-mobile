import 'package:flutter/material.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';
import 'package:posmbg_mobile/features/profile/presentation/widgets/profile_view.dart';

export 'package:posmbg_mobile/features/profile/presentation/widgets/profile_avatar.dart'
    show ProfileAvatar;

/// Konten Tab Profil Supplier
class SupplierProfileTab extends StatelessWidget {
  final ValueChanged<ProfileEntity>? onProfileUpdated;

  const SupplierProfileTab({super.key, this.onProfileUpdated});

  @override
  Widget build(BuildContext context) {
    return ProfileView(
      role: AppConstants.roleSupplier,
      onProfileUpdated: onProfileUpdated,
    );
  }
}
