import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/app_locale_flutter.dart';

void main() {
  group('AppLocale (순수 Dart)', () {
    test('4개 로케일이 정해진 순서로 노출된다', () {
      expect(AppLocale.ordered, <AppLocale>[
        AppLocale.ko,
        AppLocale.zhHans,
        AppLocale.zhHant,
        AppLocale.en,
      ]);
    });

    test('endonym은 각 언어의 자국어 표기다', () {
      expect(AppLocale.ko.endonym, '한국어');
      expect(AppLocale.zhHans.endonym, '简体中文');
      expect(AppLocale.zhHant.endonym, '繁體中文');
      expect(AppLocale.en.endonym, 'English');
    });

    test('languageTag는 BCP-47 형태다', () {
      expect(AppLocale.zhHans.languageTag, 'zh-Hans');
      expect(AppLocale.zhHant.languageTag, 'zh-Hant');
    });

    test('Flutter 없이 임포트해도 컴파일된다 (tool/ CLI 요건)', () {
      // 이 그룹의 어떤 코드도 dart:ui / package:flutter 를 건드리지 않는다.
      expect(AppLocale.values, hasLength(4));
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

  group('AppLocale.fromSubtags', () {
    test('scriptCode가 명시되면 그대로 따른다', () {
      expect(
        AppLocale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        AppLocale.zhHant,
      );
      expect(
        AppLocale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        AppLocale.zhHans,
      );
    });

    test('scriptCode가 국가코드보다 우선한다', () {
      expect(
        AppLocale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hans',
          countryCode: 'TW',
        ),
        AppLocale.zhHans,
      );
    });

    test('scriptCode 없는 중문은 국가코드로 추정한다', () {
      for (final String region in <String>['TW', 'HK', 'MO']) {
        expect(
          AppLocale.fromSubtags(languageCode: 'zh', countryCode: region),
          AppLocale.zhHant,
          reason: 'zh-$region 는 번체여야 한다',
        );
      }
      expect(
        AppLocale.fromSubtags(languageCode: 'zh', countryCode: 'CN'),
        AppLocale.zhHans,
      );
      expect(
        AppLocale.fromSubtags(languageCode: 'zh', countryCode: 'SG'),
        AppLocale.zhHans,
      );
      expect(AppLocale.fromSubtags(languageCode: 'zh'), AppLocale.zhHans);
    });

    test('지원하지 않는 언어는 영어로 폴백', () {
      expect(AppLocale.fromSubtags(languageCode: 'ja'), AppLocale.en);
      expect(AppLocale.fromSubtags(languageCode: 'fr'), AppLocale.en);
    });
  });

  group('AppLocaleFlutter.toLocale', () {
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
      final List<Locale> locales = AppLocaleResolver.supportedLocales;
      expect(locales, hasLength(4));
      expect(locales.toSet(), hasLength(4));
    });
  });

  group('AppLocaleResolver.fromLocale', () {
    test('Flutter Locale의 서브태그를 그대로 넘긴다', () {
      expect(
        AppLocaleResolver.fromLocale(
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ),
        AppLocale.zhHant,
      );
      expect(
        AppLocaleResolver.fromLocale(const Locale('zh', 'TW')),
        AppLocale.zhHant,
      );
      expect(
        AppLocaleResolver.fromLocale(const Locale('zh', 'CN')),
        AppLocale.zhHans,
      );
      expect(AppLocaleResolver.fromLocale(const Locale('ja')), AppLocale.en);
    });
  });

  group('AppLocaleResolver.resolveFrom', () {
    test('선호 목록에서 첫 지원 로케일을 고른다', () {
      expect(
        AppLocaleResolver.resolveFrom(<Locale>[
          const Locale('ja'),
          const Locale('zh', 'TW'),
          const Locale('en'),
        ]),
        AppLocale.zhHant,
      );
    });

    test('선호 목록이 비었거나 지원 언어가 없으면 한국어', () {
      expect(AppLocaleResolver.resolveFrom(null), AppLocale.ko);
      expect(AppLocaleResolver.resolveFrom(<Locale>[]), AppLocale.ko);
      expect(
        AppLocaleResolver.resolveFrom(<Locale>[
          const Locale('ja'),
          const Locale('de'),
        ]),
        AppLocale.ko,
      );
    });
  });
}
