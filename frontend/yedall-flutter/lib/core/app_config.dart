/// 应用级配置（可通过 `--dart-define` 覆盖）。
///
/// 对齐 HarmonyOS `common/Config.ets` + `kasaya/KasayaBootstrap.ets`。
abstract final class AppConfig {
  /// HTTP 请求超时 — 与鸿蒙 `Config.REQUEST_TIMEOUT`（15000ms）一致
  static const Duration requestTimeout = Duration(milliseconds: 15000);

  /// 冷启动 `restoreSession` 超时 — 与鸿蒙 `Index.ets` 的 `RESTORE_TIMEOUT_MS`（8000）一致
  static const Duration restoreSessionTimeout = Duration(milliseconds: 8000);

  /// iot-auth-service
  /// 注意：iOS 模拟器上 localhost 指向模拟器自身，需用 127.0.0.1 访问 Mac 本机
  /// 鸿蒙模拟器 dev 默认 `http://10.0.2.2:3001`（见 Config.ets）
  static const String authBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: 'http://127.0.0.1:3001',
  );

  /// iot-device-service
  static const String deviceBaseUrl = String.fromEnvironment(
    'DEVICE_BASE_URL',
    defaultValue: 'http://127.0.0.1:3002',
  );
}
