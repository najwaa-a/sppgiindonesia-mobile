import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/supabase_tables.dart';
import 'package:flutter/foundation.dart';

/// Service terpusat untuk interaksi dengan Supabase (Auth, Database, Storage)
class SupabaseService {
  static bool get isInitialized {
    try {
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }

  static SupabaseClient get client => Supabase.instance.client;

  // --- AUTHENTICATION ---
  static User? get currentUser => isInitialized ? client.auth.currentUser : null;
  static bool get isAuthenticated => currentUser != null;

  /// Registrasi pengguna baru dengan metadata role ('kitchen' / 'supplier')
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? phone,
  }) async {
    final response = await client.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        'role': role,
        'phone': phone,
      },
    );

    // Otomatis simpan profil di tabel profiles jika user berhasil dibuat
    if (response.user != null) {
      await client.from(SupabaseTables.profiles).upsert({
        'id': response.user!.id,
        'full_name': fullName,
        'email': email,
        'role': role,
        'phone': phone,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    return response;
  }

  /// Login email dan password
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Logout sesi
  static Future<void> signOut() async {
    if (!isInitialized) return;
    await client.auth.signOut();
  }

  /// Ambil role user dari tabel profiles
  static Future<String?> getUserRole(String userId) async {
    if (!isInitialized) return null;
    try {
      final data = await client
          .from(SupabaseTables.profiles)
          .select('role')
          .eq('id', userId)
          .maybeSingle();
      return data?['role'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Ambil data profil lengkap user dari tabel profiles
  static Future? getUserProfile(String userId) async {
    if (!isInitialized) return null;
    try {
      final res = await client
          .from(SupabaseTables.profiles)
          .select()
          .eq('id', userId)
          .maybeSingle();
      debugPrint('RAW PROFILE ROW ($userId): $res');
      return res;
    } catch (e) {
      debugPrint('ERROR GET PROFILE: $e');
      return null;
    }
  }

  /// Simpan atau perbarui profil user pada tabel profiles
  static Future<Map<String, dynamic>?> upsertUserProfile(
    Map<String, dynamic> profileData,
  ) async {
    if (!isInitialized) return null;
    final result = await client
        .from(SupabaseTables.profiles)
        .upsert(profileData)
        .select()
        .maybeSingle();
    return result;
  }

  /// Perbarui password akun yang sedang masuk
  static Future<void> updatePassword(String newPassword) async {
    if (!isInitialized || !isAuthenticated) return;
    await client.auth.updateUser(UserAttributes(password: newPassword));
  }

  // --- DATABASE HELPERS ---
  static PostgrestQueryBuilder from(String table) => client.from(table);

  // --- STORAGE HELPERS ---
  /// Upload file bukti serah terima (PoD) ke Supabase Storage bucket
  static Future<String?> uploadProofPhoto({
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    try {
      final path = 'proofs/$fileName';
      await client.storage.from(SupabaseTables.bucketProofOfDelivery).uploadBinary(
            path,
            fileBytes,
            fileOptions: const FileOptions(upsert: true),
          );
      return client.storage.from(SupabaseTables.bucketProofOfDelivery).getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }
}
