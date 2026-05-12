/// 应用级配置（可通过 `--dart-define` 覆盖）。
abstract final class AppConfig {
  /// iot-auth-service
  static const String authBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: 'http://localhost:3001',
  );

  /// iot-device-service
  static const String deviceBaseUrl = String.fromEnvironment(
    'DEVICE_BASE_URL',
    defaultValue: 'http://localhost:3002',
  );
}
