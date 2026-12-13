import 'package:flutter/foundation.dart';
import '../../domain/entities/profile_entity.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_local_datasource.dart';
import '../datasources/profile_remote_datasource.dart';
import '../models/profile_model.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';

/// Implementasi ProfileRepository dengan sinkronisasi Supabase & cache lokal
class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileLocalDataSource _localDataSource;
  final ProfileRemoteDataSource _remoteDataSource;

  ProfileRepositoryImpl({
    ProfileLocalDataSource? localDataSource,
    ProfileRemoteDataSource? remoteDataSource,
  })  : _localDataSource = localDataSource ?? ProfileLocalDataSource(),
        _remoteDataSource = remoteDataSource ?? ProfileRemoteDataSource();

@override
  Future<ProfileEntity> getProfile({required String fallbackRole}) async {
    if (_remoteDataSource.isAvailable) {
      try {
        final remoteProfile = await _remoteDataSource.fetchCurrentProfile(
          fallbackRole: fallbackRole,
        );
        if (remoteProfile != null && remoteProfile.fullName.isNotEmpty) {
          await _localDataSource.cacheProfile(remoteProfile);
          return remoteProfile;
        }
      } catch (e) {
        debugPrint('ERROR REPO GET PROFILE: $e');
      }
    }

    final cached = await _localDataSource.getCachedProfile(fallbackRole);
    if (cached != null &&
        (!SupabaseService.isInitialized || !cached.id.startsWith('demo-'))) {
      return cached;
    }

    return ProfileModel.defaultForRole(fallbackRole);
  }

  @override
  Future<ProfileEntity> updateProfile(ProfileEntity profile) async {
    var model = ProfileModel.fromEntity(
      profile.copyWith(updatedAt: DateTime.now()),
    );

    if (_remoteDataSource.isAvailable) {
      model = await _remoteDataSource.updateProfile(model);
    }

    await _localDataSource.cacheProfile(model);
    return model;
  }

  @override
  Future<void> changePassword(String newPassword) async {
    await _remoteDataSource.changePassword(newPassword);
  }

  @override
  Future<void> logout() async {
    try {
      await _remoteDataSource.signOut();
    } finally {
      await _localDataSource.clearCache();
    }
  }
}