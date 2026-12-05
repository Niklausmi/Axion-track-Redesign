// lib/utils/app_info.dart
//
// Real installed-app metadata (from the platform package info), falling back
// to the constants in version.dart if the plugin is unavailable (e.g. tests,
// unsupported desktop targets).
import 'package:package_info_plus/package_info_plus.dart';
import 'version.dart';

class AppInfo {
  final String version;
  final String build;
  const AppInfo(this.version, this.build);

  /// e.g. "4.1.0 (7)"
  String get label => build.isEmpty ? version : '$version ($build)';

  static AppInfo fallback() => const AppInfo(kAppVersion, '$kAppBuildNumber');

  static Future<AppInfo> load() async {
    try {
      final p = await PackageInfo.fromPlatform();
      if (p.version.isEmpty) return fallback();
      return AppInfo(p.version, p.buildNumber);
    } catch (_) {
      return fallback();
    }
  }
}
