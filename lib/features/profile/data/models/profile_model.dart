import 'package:posmbg_mobile/core/constants/app_constants.dart';
import '../../domain/entities/profile_entity.dart';

/// Model data profil dengan serialisasi JSON untuk Supabase & storage lokal
class ProfileModel extends ProfileEntity {
  const ProfileModel({
    required super.id,
    required super.fullName,
    required super.email,
    required super.role,
    required super.phone,
    super.address,
    super.entityCode,
    super.photoUrl,
    super.isVerified,
    super.updatedAt,
  });

  factory ProfileModel.fromEntity(ProfileEntity entity) {
    return ProfileModel(
      id: entity.id,
      fullName: entity.fullName,
      email: entity.email,
      role: entity.role,
      phone: entity.phone,
      address: entity.address,
      entityCode: entity.entityCode,
      photoUrl: entity.photoUrl,
      isVerified: entity.isVerified,
      updatedAt: entity.updatedAt,
    );
  }

  factory ProfileModel.fromJson(
    Map<String, dynamic> json, {
    String fallbackRole = AppConstants.roleKitchen,
  }) {
    final role = (json['role'] as String?)?.trim();
    final effectiveRole = (role != null && role.isNotEmpty) ? role : fallbackRole;

    return ProfileModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: effectiveRole,
      phone: (json['phone'] ?? '').toString(),
      address: json['address']?.toString(),
      entityCode: json['entity_code']?.toString(),
      photoUrl: (json['photo_url'] ?? json['avatar_url'])?.toString(),
      isVerified: json['is_verified'] is bool ? json['is_verified'] as bool : true,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'role': role,
      'phone': phone,
      'address': address,
      'entity_code': entityCode,
      'photo_url': photoUrl,
      'is_verified': isVerified,
      'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  /// Payload khusus kolom standar tabel profiles di Supabase
  Map<String, dynamic> toSupabaseMap() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'role': role,
      'phone': phone,
      if (address != null) 'address': address,
      if (entityCode != null) 'entity_code': entityCode,
      if (photoUrl != null) 'photo_url': photoUrl,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  factory ProfileModel.defaultForRole(String role) {
    if (role.toLowerCase() == AppConstants.roleSupplier) {
      return const ProfileModel(
        id: 'demo-supplier-01',
        fullName: 'Koperasi Tani Makmur',
        email: 'koperasi.tanimakmur@example.com',
        role: AppConstants.roleSupplier,
        phone: '+6281234567890',
        address: 'Jl. Jenderal Soedirman No. 120, Purwokerto',
        entityCode: 'SUP-KTM-001',
        isVerified: true,
      );
    }

    return const ProfileModel(
      id: 'demo-kitchen-01',
      fullName: 'Dapur MBG Purwokerto 01',
      email: 'dapur.purwokerto01@example.com',
      role: AppConstants.roleKitchen,
      phone: '+6281234567890',
      address: 'Jl. HR Bunyamin No. 45, Purwokerto Utara',
      entityCode: 'SPPG-PWT-001',
      isVerified: true,
    );
  }
}
