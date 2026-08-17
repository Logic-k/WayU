import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/localized_text.dart';

const LocalizedText _full = LocalizedText(
  ko: '흰여울문화마을',
  zhHans: '白浪文化村',
  zhHant: '白浪文化村',
  en: 'Huinnyeoul Culture Village',
);

void main() {
  group('resolve', () {
    test('요청한 로케일 값을 그대로 반환', () {
      expect(_full.resolve(AppLocale.ko), '흰여울문화마을');
      expect(_full.resolve(AppLocale.en), 'Huinnyeoul Culture Village');
    });

    test('번체가 비면 간체가 아니라 영어로 폴백한다', () {
      const LocalizedText missingHant = LocalizedText(
        ko: '감천문화마을',
        zhHans: '甘川文化村',
        zhHant: '',
        en: 'Gamcheon Culture Village',
      );

      expect(missingHant.resolve(AppLocale.zhHant), 'Gamcheon Culture Village');
      expect(
        missingHant.resolve(AppLocale.zhHant),
        isNot('甘川文化村'),
        reason: '간체 자형을 번체 자리에 넣지 않는다',
      );
    });

    test('영어도 비면 한국어로 폴백', () {
      const LocalizedText onlyKo = LocalizedText(
        ko: '무지개계단',
        zhHans: '',
        zhHant: '',
        en: '',
      );
      expect(onlyKo.resolve(AppLocale.zhHans), '무지개계단');
    });

    test('전부 비면 빈 문자열(예외 없음)', () {
      const LocalizedText empty = LocalizedText(
        ko: '',
        zhHans: '',
        zhHant: '',
        en: '',
      );
      expect(empty.resolve(AppLocale.ko), '');
    });
  });

  group('rawFor / missingLocales', () {
    test('rawFor는 폴백하지 않는다', () {
      const LocalizedText missingHant = LocalizedText(
        ko: 'ㄱ',
        zhHans: '简',
        zhHant: '',
        en: 'e',
      );
      expect(missingHant.rawFor(AppLocale.zhHant), '');
    });

    test('공백만 있는 값도 누락으로 본다', () {
      const LocalizedText blank = LocalizedText(
        ko: 'ㄱ',
        zhHans: '   ',
        zhHant: '\n',
        en: 'e',
      );
      expect(blank.missingLocales, <AppLocale>[
        AppLocale.zhHans,
        AppLocale.zhHant,
      ]);
      expect(blank.isComplete, isFalse);
      expect(_full.isComplete, isTrue);
    });
  });

  group('json', () {
    test('라운드트립이 값을 보존한다', () {
      final Map<String, dynamic> json = _full.toJson();
      expect(json.keys.toSet(), <String>{'ko', 'zh-Hans', 'zh-Hant', 'en'});
      expect(LocalizedText.fromJson(json), _full);
    });

    test('누락 키·잘못된 타입은 빈 문자열로 읽는다', () {
      final LocalizedText parsed = LocalizedText.fromJson(<String, dynamic>{
        'ko': '테스트',
        'zh-Hans': 42,
      });
      expect(parsed.ko, '테스트');
      expect(parsed.zhHans, '');
      expect(parsed.zhHant, '');
      expect(parsed.en, '');
      expect(parsed.missingLocales, hasLength(3));
    });
  });
}
