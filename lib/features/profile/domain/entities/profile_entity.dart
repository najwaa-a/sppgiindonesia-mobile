import 'package:posmbg_mobile/core/constants/app_constants.dart';

/// Entity profil pengguna lapangan (Dapur MBG / Supplier)
class ProfileEntity {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final String phone;
  final String? address;
  final String? entityCode;
  final String? photoUrl;
  final bool isVerified;
  final DateTime? updatedAt;

  const ProfileEntity({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.phone,
    this.address,
    this.entityCode,
    this.photoUrl,
    this.isVerified = true,
    this.updatedAt,
  });

  bool get isKitchen => role.toLowerCase() == AppConstants.roleKitchen;
  bool get isSupplier => role.toLowerCase() == AppConstants.roleSupplier;

  String get roleLabel =>
      isKitchen ? 'Mitra Dapur MBG' : 'Supplier Pangan Terverifikasi';

  String get nameFieldLabel =>
      isKitchen ? 'Nama Dapur' : 'Nama Lengkap / Nama Entitas';

  ProfileEntity copyWith({
    String? id,
    String? fullName,
    String? email,
    String? role,
    String? phone,
    String? address,
    String? entityCode,
    String? photoUrl,
    bool clearPhotoUrl = false,
    bool? isVerified,
    DateTime? updatedAt,
  }) {
    return ProfileEntity(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      entityCode: entityCode ?? this.entityCode,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      isVerified: isVerified ?? this.isVerified,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
