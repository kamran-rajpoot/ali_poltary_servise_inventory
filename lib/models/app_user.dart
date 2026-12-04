class AppUser {
  final int id;
  final String username;
  final String fullName;
  final String role; // 'admin' or 'staff'
  final bool active;
  final String? createdAt;

  const AppUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.active,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  String get displayName => fullName.isEmpty ? username : fullName;
  String get roleLabel => isAdmin ? 'Admin' : 'Staff';

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
    id: m['id'] as int,
    username: m['username'] as String,
    fullName: (m['full_name'] as String?) ?? '',
    role: (m['role'] as String?) ?? 'staff',
    active: ((m['active'] as num?) ?? 1) != 0,
    createdAt: m['created_at'] as String?,
  );
}
