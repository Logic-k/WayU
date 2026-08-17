import 'package:flutter/widgets.dart';
import 'package:wayu/core/locale/app_locale.dart';

/// [AppLocale]의 Flutter 연동. UI 레이어에서만 필요하다.
///
/// 순수 Dart인 [AppLocale]과 분리해 두면 도메인·데이터 레이어와 `tool/` CLI가
/// Flutter 없이 동작한다.
extension AppLocaleFlutter on AppLocale {
  /// Flutter [Locale]로 변환.
  ///
  /// zh는 반드시 scriptCode를 포함한다. `Locale('zh')` 단독은 간체/번체를
  /// 구분할 수 없어 사용하지 않는다.
  Locale toLocale() => scriptCode == null
      ? Locale(languageCode)
      : Locale.fromSubtags(languageCode: languageCode, scriptCode: scriptCode);
}

/// 단말 로케일 → 앱 로케일 해석.
class AppLocaleResolver {
  const AppLocaleResolver._();

  static List<Locale> get supportedLocales => AppLocale.ordered
      .map((AppLocale l) => l.toLocale())
      .toList(growable: false);

  /// 단일 [Locale] 해석. 판별 규칙은 [AppLocale.fromSubtags] 참조.
  static AppLocale fromLocale(Locale locale) => AppLocale.fromSubtags(
    languageCode: locale.languageCode,
    scriptCode: locale.scriptCode,
    countryCode: locale.countryCode,
  );

  /// 단말의 선호 로케일 목록 중 첫 번째로 해석 가능한 로케일.
  /// 지원 언어가 없으면 한국어.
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
