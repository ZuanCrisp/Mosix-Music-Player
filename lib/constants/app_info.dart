import 'package:flutter/foundation.dart';

class AppInfo {
  static const String version = '5.5.1';
  static const String buildNumber = '182';

  static const String gitCommit = String.fromEnvironment('GIT_COMMIT');
  static String get shortGitCommit =>
      gitCommit.length > 8 ? gitCommit.substring(0, 8) : gitCommit;

  /// The version shown to people; debug builds stay internal.
  static String get displayVersion => versionLabel();

  @visibleForTesting
  static String versionLabel({bool debug = kDebugMode}) =>
      debug ? 'Internal' : version;

  static const String appName = 'Mosix';
  static const String license = 'LGPL-3.0-only';
  static const String copyright = '© 2026 ZuanCrisp';

  static const String mobileAuthor = 'ZuanCrisp';

  static const String githubRepo = 'ZuanCrisp/Mosix-Music-Player';
  static const String githubUrl = 'https://github.com/$githubRepo';

  /// Desktop packages are published in the same repository as the phone ones,
  /// as their own releases tagged `vX.Y.Z-desktop`.
  static const String desktopGithubRepo = githubRepo;
  // Announcements and donate config: edit config/remote_config.json on main.
  static const String remoteConfigApiUrl =
      'https://raw.githubusercontent.com/$githubRepo/main/config/remote_config.json';

  static const String kofiUrl = 'https://github.com/ZuanCrisp';
  static const String githubSponsorsUrl =
      'https://github.com/sponsors/ZuanCrisp/';
}
