/// 组织信息 — 对齐 backend openapi.rs § OrgResponse
class OrgInfo {
  final String id;
  final String name;
  final String? role;
  final String? createdAt;

  const OrgInfo({
    required this.id,
    required this.name,
    this.role,
    this.createdAt,
  });

  factory OrgInfo.fromJson(Map<String, dynamic> json) {
    return OrgInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      role: json['role'] as String?,
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
        'created_at': createdAt,
      };
}
