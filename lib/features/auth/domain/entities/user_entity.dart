/// Entity user untuk autentikasi dan role detection
class UserEntity {
  final int id;
  final String name;
  final String email;
  final String role; // 'kitchen' atau 'supplier'
  final String? token;
  final String? phone;
  final String? photoUrl;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.token,
    this.phone,
    this.photoUrl,
  });

  bool get isKitchen => role.toLowerCase() == 'kitchen';
  bool get isSupplier => role.toLowerCase() == 'supplier';
}
