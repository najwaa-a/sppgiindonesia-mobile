import 'package:flutter/material.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';

/// Widget avatar profil dengan dukungan foto URL, fallback ikon role, dan aksi edit foto
class ProfileAvatar extends StatelessWidget {
  final String? photoUrl;
  final String role;
  final double radius;
  final VoidCallback? onEditTap;

  const ProfileAvatar({
    super.key,
    this.photoUrl,
    this.role = AppConstants.roleSupplier,
    this.radius = 50,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final fallbackIcon = role.toLowerCase() == AppConstants.roleKitchen
        ? Icons.restaurant
        : Icons.storefront;

    final hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;

    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryNavy.withValues(alpha: 0.1),
      backgroundImage: hasPhoto ? NetworkImage(photoUrl!.trim()) : null,
      onBackgroundImageError: hasPhoto ? (_, _) {} : null,
      child: hasPhoto
          ? null
          : Icon(
              fallbackIcon,
              size: radius,
              color: AppColors.primaryNavy,
            ),
    );

    if (onEditTap == null) {
      return avatar;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Material(
            color: AppColors.primaryNavy,
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              onTap: onEditTap,
              customBorder: const CircleBorder(),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.camera_alt_outlined,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
