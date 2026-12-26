/// Model người dùng (khớp bảng public.users trên Supabase, liên kết auth.users qua authUid)
class UserModel {
  final int userId;
  final String? authUid;
  final String username;
  final String fullName;
  final String phone;
  final String email;
  final String address;
  final int role; // 0: Khách hàng, 1: Admin
  final bool active;
  final DateTime? createdAt;

  bool get isAdmin => role == 1;

  const UserModel({
    required this.userId,
    this.authUid,
    required this.username,
    required this.fullName,
    this.phone = '',
    this.email = '',
    this.address = '',
    this.role = 0,
    this.active = true,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      authUid: json['auth_uid'] as String?,
      username: json['username'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      address: json['address'] as String? ?? '',
      role: (json['role'] as num?)?.toInt() ?? 0,
      active: json['active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        if (authUid != null) 'auth_uid': authUid,
        'username': username,
        'full_name': fullName,
        'phone': phone,
        'email': email,
        'address': address,
        'role': role,
        'active': active,
        'created_at': createdAt?.toIso8601String(),
      };

  UserModel copyWith({
    String? authUid,
    String? fullName,
    String? phone,
    String? email,
    String? address,
  }) {
    return UserModel(
      userId: userId,
      authUid: authUid ?? this.authUid,
      username: username,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      role: role,
      active: active,
      createdAt: createdAt,
    );
  }
}
