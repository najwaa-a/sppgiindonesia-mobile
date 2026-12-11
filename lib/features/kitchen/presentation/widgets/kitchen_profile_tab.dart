import 'package:flutter/material.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/features/profile/domain/entities/profile_entity.dart';
import 'package:posmbg_mobile/features/profile/presentation/widgets/profile_view.dart';

/// Konten Tab Profil Dapur
class KitchenProfileTab extends StatelessWidget {
  final ValueChanged<ProfileEntity>? onProfileUpdated;

  const KitchenProfileTab({super.key, this.onProfileUpdated});

  @override
  Widget build(BuildContext context) {
    return ProfileView(
      role: AppConstants.roleKitchen,
      onProfileUpdated: onProfileUpdated,
    );
  }
}
