/// 后端（campus-orbit-api）基址的唯一来源。
///
/// 这个地址以前硬编码在三处：`main.dart` 里 `JwxtService` 的两个常量、
/// `location_service.dart` 和 `weather_service.dart` 各自的 `_baseUrl`。
/// 换环境（线上 / 本地 / 内网穿透）要改三个文件、容易漏掉天气与定位。
/// 现在只认这里，其余地方一律引用 [ApiConfig.baseUrl]。
///
/// 需要临时换地址不必改代码，用 `--dart-define` 覆盖即可：
///
/// ```bash
/// # Android 模拟器访问宿主机的 localhost（10.0.2.2 是模拟器里的固定映射）
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// # 真机：用开发机在局域网里的 IP，后端要监听 0.0.0.0
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.5:8000
///
/// # 内网穿透给的 https 地址
/// flutter run --dart-define=API_BASE_URL=https://xxxx.trycloudflare.com
/// ```
///
/// 不传 `API_BASE_URL` 时用下面的线上默认值，与改造前行为一致。
class ApiConfig {
  ApiConfig._();

  /// 后端基址（不含结尾斜杠）。可用 `--dart-define=API_BASE_URL=...` 覆盖。
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://agora.byteflow.asia',
  );
}
