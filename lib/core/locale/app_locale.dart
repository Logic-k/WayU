/// WayU가 지원하는 4개 로케일.
///
/// **이 파일은 순수 Dart다** — Flutter에 의존하지 않는다. 덕분에 도메인·데이터
/// 레이어와 `tool/` CLI가 Flutter 없이 동작한다. Flutter [Locale] 변환은
/// `app_locale_flutter.dart`의 확장에 있다.
///
/// 규칙: 번체(zh-Hant)는 간체(zh-Hans)의 자형 변환본이 아니다. 공식 데이터로
/// 확인됨 — 흰여울문화마을이 간체 `白浅滩`, 번체 `白淺灘`, 부산명소정보는
/// 간체를 `白川`으로 쓴다. (docs/decisions.md D-09)
library;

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

  /// 언어 선택 화면과 데이터 검증에서 쓰는 표시 순서.
  static const List<AppLocale> ordered = <AppLocale>[
    AppLocale.ko,
    AppLocale.zhHans,
    AppLocale.zhHant,
    AppLocale.en,
  ];

  /// JSON 키에서 역변환. 알 수 없는 키는 null.
  static AppLocale? fromJsonKey(String key) {
    for (final AppLocale locale in AppLocale.values) {
      if (locale.jsonKey == key) {
        return locale;
      }
    }
    return null;
  }

  /// BCP-47 언어 태그 (`ko`, `zh-Hans`, `zh-Hant`, `en`).
  String get languageTag => jsonKey;

  /// 언어·문자 코드로 해석. Flutter [Locale] 없이 판별해야 할 때 쓴다.
  ///
  /// 중문 판별 순서:
  ///   1) scriptCode가 명시되면 그대로 사용 (zh-Hant-TW, zh-Hans-CN)
  ///   2) scriptCode가 없으면 국가코드로 추정 (zh-TW/HK/MO → 번체)
  ///   3) 그 외 중문은 간체로 간주 (zh-CN, zh-SG, zh)
  /// 지원하지 않는 언어는 영어로 폴백한다.
  static AppLocale fromSubtags({
    required String languageCode,
    String? scriptCode,
    String? countryCode,
  }) {
    if (languageCode == 'ko') {
      return AppLocale.ko;
    }
    if (languageCode == 'zh') {
      if (scriptCode == 'Hant') {
        return AppLocale.zhHant;
      }
      if (scriptCode == 'Hans') {
        return AppLocale.zhHans;
      }
      const Set<String> traditionalRegions = <String>{'TW', 'HK', 'MO'};
      if (countryCode != null && traditionalRegions.contains(countryCode)) {
        return AppLocale.zhHant;
      }
      return AppLocale.zhHans;
    }
    return AppLocale.en;
  }
}
