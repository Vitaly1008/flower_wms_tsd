class AppVersion {
  static const String version = '1.2.0';
  static const int buildNumber = 5;

  // 👇 ДОБАВЛЯЕМ
  static const String fullVersion = '$version+$buildNumber';

  static const String buildDate = '2026-06-29';
  static const String releaseName = 'Full Offline Mode';

  static String get display {
    return 'v$version (build $buildNumber)';
  }

  static String get info {
    return '''
========================================
  ALPHA WMS
  Версия: $fullVersion
  Релиз: $releaseName
  Дата сборки: $buildDate
========================================
''';
  }
}
