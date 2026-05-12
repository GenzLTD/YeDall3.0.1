/// 后端 API 基地址 — 与仓库根 `.env.example` 对齐。
///
/// 环境切换：
/// - dev（默认）：127.0.0.1 本地 Docker
/// - staging：局域网 IP（真机调试）
/// - prod：HTTPS 生产域名
///
/// 运行时通过 dart-define 覆盖：
/// flutter run --dart-define=YE_DALL_ENV=staging \
///   --dart-define=AUTH_BASE_URL=http://192.168.1.10:3001 ...
class AppConfig {
  AppConfig._();

  /// 当前环境标识
  static const String env = String.fromEnvironment(
    'YE_DALL_ENV',
    defaultValue: 'dev',
  );

  static bool get isDev => env == 'dev';
  static bool get isStaging => env == 'staging';
  static bool get isProd => env == 'prod';

  /// Auth Service（iot-auth-service :3001）
  static const String authBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: 'http://127.0.0.1:3001',
  );

  /// Device Service（iot-device-service :3002）
  static const String deviceBaseUrl = String.fromEnvironment(
    'DEVICE_BASE_URL',
    defaultValue: 'http://127.0.0.1:3002',
  );

  /// AI Brain Service（ai-brain-service :3003）
  static const String aiBaseUrl = String.fromEnvironment(
    'AI_BASE_URL',
    defaultValue: 'http://127.0.0.1:3003',
  );
}
