/// 登录响应 — 对齐 backend openapi.rs § LoginResponse
///
/// 字段 camelCase（与 #[serde(rename_all = "camelCase")] 一致）
class LoginResponse {
  final String token;
  final String refreshToken;
  final int expiresIn;
  final UserInfo? userInfo;

  const LoginResponse({
    required this.token,
    required this.refreshToken,
    required this.expiresIn,
    this.userInfo,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      token: json['token'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresIn: json['expiresIn'] as int,
      userInfo: json['userInfo'] != null
          ? UserInfo.fromJson(json['userInfo'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'token': token,
        'refreshToken': refreshToken,
        'expiresIn': expiresIn,
        'userInfo': userInfo?.toJson(),
      };
}

/// 用户信息 — 对齐 backend openapi.rs § UserInfoResponse
class UserInfo {
  final String id;
  final String name;
  final String? phone;
  final String? avatar;
  final String? createdAt;

  const UserInfo({
    required this.id,
    required this.name,
    this.phone,
    this.avatar,
    this.createdAt,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    return UserInfo(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String?,
      avatar: json['avatar'] as String?,
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'avatar': avatar,
        'created_at': createdAt,
      };
}
