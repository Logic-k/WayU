import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';

void main() {
  group('AppLocale.toLocale', () {
    test('중문은 항상 scriptCode를 포함한다', () {
      final Locale hans = AppLocale.zhHans.toLocale();
      final Locale hant = AppLocale.zhHant.toLocale();

      expect(hans.languageCode, 'zh');
      expect(hans.scriptCode, 'Hans');
      expect(hant.languageCode, 'zh');
      expect(hant.scriptCode, 'Hant');
      expect(hans, isNot(equals(hant)));
    });

    test('한국어/영어는 scriptCode 없음', () {
      expect(AppLocale.ko.toLocale(), const Locale('ko'));
      expect(AppLocale.en.toLocale(), const Locale('en'));
    });

    test('supportedLocales는 4종이며 중복이 없다', () {
      final List<Locale> locales = AppLocale.supportedLocales;
      expect(locales, hasLength(4));
      expect(locales.toSet(), hasLength(4));
    });
  });

  group('AppLocale.fromJsonKey', () {
    test('4개 키를 모두 역변환한다', () {
      expect(AppLocale.fromJsonKey('ko'), AppLocale.ko);
      expect(AppLocale.fromJsonKey('zh-Hans'), AppLocale.zhHans);
      expect(AppLocale.fromJsonKey('zh-Hant'), AppLocale.zhHant);
      expect(AppLocale.fromJsonKey('en'), AppLocale.en);
    });

    test('알 수 없는 키는 null', () {
      expect(AppLocale.fromJsonKey('zh'), isNull);
      expect(AppLocale.fromJsonKey('zh_Hant'), isNull);
      expect(AppLocale.fromJsonKey('ja'), isNull);
    });
  });

  group('AppLocale.fromLocale', () {
    test('scriptCode가 명시되면 그대로 따른다', () {
      expect(
        AppLocale.fromLocale(
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ),
        AppLocale.zhHant,
      );
      expect(
        AppLocale.fromLocale(
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        ),
        AppLocale.zhHans,
      );
    });

    test('scriptCode 없는 중문은 국가코드로 추정한다', () {
      for (final String region in <String>['TW', 'HK', 'MO']) {
        expect(
          AppLocale.fromLocale(Locale('zh', region)),
          AppLocale.zhHant,
          reason: 'zh-$region 는 번체여야 한다',
        );
      }
      expect(AppLocale.fromLocale(const Locale('zh', 'CN')), AppLocale.zhHans);
      expect(AppLocale.fromLocale(const Locale('zh', 'SG')), AppLocale.zhHans);
      expect(AppLocale.fromLocale(const Locale('zh')), AppLocale.zhHans);
    });

    test('scriptCode가 국가코드보다 우선한다', () {
      // zh-Hans-TW 같은 조합에서도 명시된 scriptCode를 신뢰한다.
      expect(
        AppLocale.fromLocale(
          const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'TW',
          ),
        ),
        AppLocale.zhHans,
      );
    });

    test('지원하지 않는 언어는 영어로 폴백', () {
      expect(AppLocale.fromLocale(const Locale('ja')), AppLocale.en);
      expect(AppLocale.fromLocale(const Locale('fr')), AppLocale.en);
    });
  });

  group('AppLocale.resolveFrom', () {
    test('선호 목록에서 첫 지원 로케일을 고른다', () {
      expect(
        AppLocale.resolveFrom(<Locale>[
          const Locale('ja'),
          const Locale('zh', 'TW'),
          const Locale('en'),
        ]),
        AppLocale.zhHant,
      );
    });

    test('선호 목록이 비었거나 지원 언어가 없으면 한국어', () {
      expect(AppLocale.resolveFrom(null), AppLocale.ko);
      expect(AppLocale.resolveFrom(<Locale>[]), AppLocale.ko);
      expect(
        AppLocale.resolveFrom(<Locale>[const Locale('ja'), const Locale('de')]),
        AppLocale.ko,
      );
    });
  });
}
