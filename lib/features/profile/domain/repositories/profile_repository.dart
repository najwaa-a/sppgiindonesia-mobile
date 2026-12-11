import '../entities/profile_entity.dart';

/// Kontrak repository untuk manajemen profil pengguna
abstract class ProfileRepository {
  /// Memuat profil pengguna saat ini dengan fallback role tertentu
  Future<ProfileEntity> getProfile({required String fallbackRole});

  /// Memperbarui data profil pengguna
  Future<ProfileEntity> updateProfile(ProfileEntity profile);

  /// Memperbarui kata sandi pengguna
  Future<void> changePassword(String newPassword);

  /// Menghapus sesi lokal dan logout dari backend
  Future<void> logout();
}
