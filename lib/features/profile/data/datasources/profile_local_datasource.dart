import 'dart:convert';
import 'package:posmbg_mobile/core/storage/secure_storage_service.dart';
import '../models/profile_model.dart';

/// Sumber data lokal untuk cache & mode demo offline profil pengguna
class ProfileLocalDataSource {
  static const Duration _storageTimeout = Duration(milliseconds: 500);
  final SecureStorageService _storageService;

  // Fallback in-memory agar tetap aman pada platform/test tanpa plugin channel
  static final Map<String, ProfileModel> _memoryCache = {};

  ProfileLocalDataSource({SecureStorageService? storageService})
      : _storageService = storageService ?? SecureStorageService();

  Future<ProfileModel?> getCachedProfile(String role) async {
    final mem = _memoryCache[role];
    if (mem != null) return mem;

    try {
      final raw = await _storageService.getUserData().timeout(_storageTimeout);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final model = ProfileModel.fromJson(decoded, fallbackRole: role);
        if (model.role.toLowerCase() == role.toLowerCase()) {
          _memoryCache[role] = model;
          return model;
        }
      }
    } catch (_) {
      // Abaikan error storage/JSON dan kembalikan null agar fallback default dipakai
    }

    return null;
  }

  Future<String?> getSavedRole() async {
    try {
      return await _storageService.getUserRole().timeout(_storageTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheProfile(ProfileModel profile) async {
    _memoryCache[profile.role] = profile;

    try {
      await _storageService.saveUserRole(profile.role).timeout(_storageTimeout);
      await _storageService
          .saveUserData(jsonEncode(profile.toJson()))
          .timeout(_storageTimeout);
    } catch (_) {
      // Tetap aman jika SecureStorage tidak tersedia (mis. saat widget test)
    }
  }

  Future<void> clearCache() async {
    _memoryCache.clear();
    try {
      await _storageService.clearAll().timeout(_storageTimeout);
    } catch (_) {
      // Abaikan jika SecureStorage tidak tersedia
    }
  }
}
