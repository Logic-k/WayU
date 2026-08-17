import 'package:flutter/widgets.dart';

/// WayU가 지원하는 4개 로케일.
///
/// 규칙: 번체(zh-Hant)는 간체(zh-Hans)의 자형 변환본이 아니다. 어휘가 다르므로
/// 두 로케일은 항상 독립된 문자열로 취급한다. (CLAUDE.md 스키마 요지)
enum AppLocale {
  ko(jsonKey: 'ko', languageCode: 'ko', scriptCode: null, endonym: '한국어'),
  zhHans(
    jsonKey: 'zh-Hans',
    languageCode: 'zh',
    scriptCode: 'Hans',
    endonym: '简体中文',
  ),
  zhHant(
    jsonKey: 'zh-Hant',
    languageCode: 'zh',
    scriptCode: 'Hant',
    endonym: '繁體中文',
  ),
  en(jsonKey: 'en', languageCode: 'en', scriptCode: null, endonym: 'English');

  const AppLocale({
    required this.jsonKey,
    required this.languageCode,
    required this.scriptCode,
    required this.endonym,
  });

  /// 지역 JSON(assets/regions/*.json)에서 쓰는 키. 4키 전부 필수.
  final String jsonKey;

  final String languageCode;
  final String? scriptCode;

  /// 언어 자체 표기(endonym). 어떤 로케일에서 보든 번역하지 않는다.
  final String endonym;

  /// Flutter [Locale]로 변환.
  ///
  /// zh는 반드시 scriptCode를 포함한다. `Locale('zh')` 단독은 간체/번체를
  /// 구분할 수 없어 사용하지 않는다.
  Locale toLocale() => scriptCode == null
      ? Locale(languageCode)
      : Locale.fromSubtags(languageCode: languageCode, scriptCode: scriptCode);

  static const List<AppLocale> ordered = <AppLocale>[
    AppLocale.ko,
    AppLocale.zhHans,
    AppLocale.zhHant,
    AppLocale.en,
  ];

  static List<Locale> get supportedLocales =>
      ordered.map((AppLocale l) => l.toLocale()).toList(growable: false);

  /// JSON 키에서 역변환. 알 수 없는 키는 null.
  static AppLocale? fromJsonKey(String key) {
    for (final AppLocale locale in AppLocale.values) {
      if (locale.jsonKey == key) {
        return locale;
      }
    }
    return null;
  }

  /// 단말 로케일 → 앱 로케일 해석.
  ///
  /// 중문 판별 순서:
  ///   1) scriptCode가 명시되면 그대로 사용 (zh-Hant-TW, zh-Hans-CN)
  ///   2) scriptCode가 없으면 국가코드로 추정 (zh-TW/HK/MO → 번체)
  ///   3) 그 외 중문은 간체로 간주 (zh-CN, zh-SG, zh)
  /// 지원하지 않는 언어는 영어로 폴백한다.
  static AppLocale fromLocale(Locale locale) {
    if (locale.languageCode == 'ko') {
      return AppLocale.ko;
    }
    if (locale.languageCode == 'zh') {
      final String? script = locale.scriptCode;
      if (script == 'Hant') {
        return AppLocale.zhHant;
      }
      if (script == 'Hans') {
        return AppLocale.zhHans;
      }
      const Set<String> traditionalRegions = <String>{'TW', 'HK', 'MO'};
      if (traditionalRegions.contains(locale.countryCode)) {
        return AppLocale.zhHant;
      }
      return AppLocale.zhHans;
    }
    return AppLocale.en;
  }

  /// 여러 후보(단말의 선호 로케일 목록) 중 첫 번째로 해석 가능한 로케일.
  static AppLocale resolveFrom(List<Locale>? preferred) {
    if (preferred == null || preferred.isEmpty) {
      return AppLocale.ko;
    }
    for (final Locale locale in preferred) {
      if (locale.languageCode == 'ko' ||
          locale.languageCode == 'zh' ||
          locale.languageCode == 'en') {
        return fromLocale(locale);
      }
    }
    return AppLocale.ko;
  }
}
