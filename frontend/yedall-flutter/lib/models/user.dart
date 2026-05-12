/// 完整用户模型 — 与 iot-auth-service GET /api/user/info 响应对齐。
///
/// 登录时返回的简化版见 `login_response.dart` 中的 `UserInfo`。
class User {
  final String id;
  final String nickname;
  final String? phone;
  final String? avatar;
  final String? email;
  final List<String>? orgIds;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.nickname,
    this.phone,
    this.avatar,
    this.email,
    this.orgIds,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      nickname: json['nickname'] as String? ?? '',
      phone: json['phone'] as String?,
      avatar: json['avatar'] as String?,
      email: json['email'] as String?,
      orgIds: (json['orgIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nickname': nickname,
        'phone': phone,
        'avatar': avatar,
        'email': email,
        'orgIds': orgIds,
      };
}
