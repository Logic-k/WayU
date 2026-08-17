import 'package:wayu/core/locale/app_locale.dart';

/// 4개 로케일 문자열 묶음. 지역 JSON의 names·story·qrLocationHint 등에 사용.
///
/// 4키 모두 필수이며 검증은 RegionValidator가 담당한다. 이 클래스는
/// "데이터가 부족해도 화면이 비지 않게" 하는 최후 폴백만 책임진다.
class LocalizedText {
  const LocalizedText({
    required this.ko,
    required this.zhHans,
    required this.zhHant,
    required this.en,
  });

  final String ko;
  final String zhHans;
  final String zhHant;
  final String en;

  /// 폴백 순서: 요청 로케일 → en → ko → 나머지 중 비어있지 않은 첫 값.
  ///
  /// 번체 요청에 간체를 대신 넣지 않는다(자형·어휘가 달라 오히려 품질을 해침).
  /// 대신 영어로 내려간다.
  String resolve(AppLocale locale) {
    final String requested = _rawFor(locale);
    if (requested.isNotEmpty) {
      return requested;
    }
    if (en.isNotEmpty) {
      return en;
    }
    if (ko.isNotEmpty) {
      return ko;
    }
    for (final AppLocale candidate in AppLocale.ordered) {
      final String value = _rawFor(candidate);
      if (value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  /// 폴백 없이 해당 로케일의 원본 값. 검증·도구용.
  String rawFor(AppLocale locale) => _rawFor(locale);

  String _rawFor(AppLocale locale) => switch (locale) {
    AppLocale.ko => ko,
    AppLocale.zhHans => zhHans,
    AppLocale.zhHant => zhHant,
    AppLocale.en => en,
  };

  /// 비어 있는 로케일 목록(검증용).
  List<AppLocale> get missingLocales => AppLocale.ordered
      .where((AppLocale l) => _rawFor(l).trim().isEmpty)
      .toList(growable: false);

  bool get isComplete => missingLocales.isEmpty;

  static LocalizedText fromJson(Map<String, dynamic> json) => LocalizedText(
    ko: _readString(json, AppLocale.ko.jsonKey),
    zhHans: _readString(json, AppLocale.zhHans.jsonKey),
    zhHant: _readString(json, AppLocale.zhHant.jsonKey),
    en: _readString(json, AppLocale.en.jsonKey),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    AppLocale.ko.jsonKey: ko,
    AppLocale.zhHans.jsonKey: zhHans,
    AppLocale.zhHant.jsonKey: zhHant,
    AppLocale.en.jsonKey: en,
  };

  static String _readString(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    return value is String ? value : '';
  }

  @override
  bool operator ==(Object other) =>
      other is LocalizedText &&
      other.ko == ko &&
      other.zhHans == zhHans &&
      other.zhHant == zhHant &&
      other.en == en;

  @override
  int get hashCode => Object.hash(ko, zhHans, zhHant, en);

  @override
  String toString() => 'LocalizedText(ko: $ko)';
}
