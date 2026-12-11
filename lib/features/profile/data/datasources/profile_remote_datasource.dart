import 'package:posmbg_mobile/core/network/supabase_service.dart';
import '../models/profile_model.dart';

/// Sumber data remote untuk profil pengguna melalui Supabase
class ProfileRemoteDataSource {
  bool get isAvailable =>
      SupabaseService.isInitialized && SupabaseService.isAuthenticated;

  Future<ProfileModel?> fetchCurrentProfile({required String fallbackRole}) async {
    if (!isAvailable) return null;

    final user = SupabaseService.currentUser!;
    final row = await SupabaseService.getUserProfile(user.id);
    final metadata = user.userMetadata ?? <String, dynamic>{};

    if (row == null) {
      return ProfileModel(
        id: user.id,
        fullName: (metadata['full_name'] ?? '').toString(),
        email: user.email ?? '',
        role: (metadata['role'] ?? fallbackRole).toString(),
        phone: (metadata['phone'] ?? '').toString(),
        isVerified: true,
      );
    }

    return ProfileModel.fromJson(
      {
        ...row,
        'email': row['email'] ?? user.email ?? '',
      },
      fallbackRole: fallbackRole,
    );
  }

  Future<ProfileModel> updateProfile(ProfileModel profile) async {
    if (!isAvailable) return profile;

    final user = SupabaseService.currentUser!;
    final payload = profile.copyWith(id: user.id);
    final model = ProfileModel.fromEntity(payload);

    final updated = await SupabaseService.upsertUserProfile(model.toSupabaseMap());
    if (updated == null) return model;

    return ProfileModel.fromJson(
      {
        ...updated,
        'email': updated['email'] ?? model.email,
      },
      fallbackRole: model.role,
    );
  }

  Future<void> changePassword(String newPassword) async {
    if (!isAvailable) return;
    await SupabaseService.updatePassword(newPassword);
  }

  Future<void> signOut() async {
    await SupabaseService.signOut();
  }
}
