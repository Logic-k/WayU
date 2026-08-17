import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/passport/passport_store.dart';
import 'package:wayu/data/settings/settings_store.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';

StampRecord _stamp(String id, {StampMethod method = StampMethod.gps}) =>
    StampRecord(
      regionId: 'huinnyeoul',
      checkpointId: id,
      at: DateTime.utc(2026, 8, 17, 10),
      method: method,
    );

void main() {
  group('InMemoryPassportStore', () {
    test('적립하고 읽는다', () async {
      final PassportStore store = InMemoryPassportStore();
      expect(await store.add(_stamp('hy-01')), isTrue);
      expect((await store.load()).count, 1);
    });

    test('중복 적립은 false를 주고 늘지 않는다', () async {
      final PassportStore store = InMemoryPassportStore();
      await store.add(_stamp('hy-01'));
      expect(await store.add(_stamp('hy-01', method: StampMethod.qr)), isFalse);
      expect((await store.load()).count, 1);
    });
  });

  // 실제 디스크 저장까지 확인한다. hive_ce는 순수 Dart로 `init(path)`를 받으므로
  // 임시 폴더만 주면 위젯 바인딩 없이도 돌아간다 — 이 검증을 위젯 테스트로
  // 미루면 "앱을 닫아도 남는가"를 끝까지 확인하지 못한다.
  group('HivePassportStore (실제 디스크)', () {
    late Directory dir;
    late String boxName;
    int counter = 0;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('wayu_hive_test');
      boxName = 'passport_${counter++}';
      Hive.init(dir.path);
    });

    tearDown(() async {
      await Hive.close();
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    test('⭐ 저장한 스탬프가 박스를 닫고 다시 열어도 남는다', () async {
      final HivePassportStore store = HivePassportStore(boxName: boxName);
      expect(await store.add(_stamp('hy-01')), isTrue);
      expect(await store.add(_stamp('hy-02', method: StampMethod.qr)), isTrue);

      // 앱 재시작을 흉내낸다: 박스를 닫고 같은 경로로 새 저장소를 만든다.
      await Hive.box<Map<dynamic, dynamic>>(boxName).close();

      final Passport reloaded = await HivePassportStore(
        boxName: boxName,
      ).load();
      expect(reloaded.count, 2);
      expect(reloaded.has('huinnyeoul', 'hy-01'), isTrue);
      expect(
        reloaded.stampFor('huinnyeoul', 'hy-02')!.method,
        StampMethod.qr,
      );
    });

    test('중복 적립은 덮어쓰지 않는다', () async {
      final HivePassportStore store = HivePassportStore(boxName: boxName);
      await store.add(_stamp('hy-01'));
      expect(await store.add(_stamp('hy-01', method: StampMethod.qr)), isFalse);

      final Passport p = await store.load();
      expect(p.count, 1);
      expect(p.stampFor('huinnyeoul', 'hy-01')!.method, StampMethod.gps);
    });

    test('⭐ 한 행이 깨져도 나머지 여권은 살린다', () async {
      final HivePassportStore store = HivePassportStore(boxName: boxName);
      await store.add(_stamp('hy-01'));

      // 스키마가 바뀌었거나 부분 기록된 행을 흉내낸다.
      final Box<Map<dynamic, dynamic>> box =
          Hive.box<Map<dynamic, dynamic>>(boxName);
      await box.put('huinnyeoul/broken', <String, dynamic>{'regionId': 'x'});

      final Passport p = await store.load();
      expect(p.count, 1, reason: '깨진 행 하나 때문에 여권을 버리면 안 된다');
      expect(p.has('huinnyeoul', 'hy-01'), isTrue);
    });

    test('clear는 전부 지운다', () async {
      final HivePassportStore store = HivePassportStore(boxName: boxName);
      await store.add(_stamp('hy-01'));
      await store.clear();
      expect((await store.load()).isEmpty, isTrue);
    });
  });

  group('HiveSettingsStore (실제 디스크)', () {
    late Directory dir;
    late String boxName;
    int counter = 0;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('wayu_hive_settings');
      boxName = 'settings_${counter++}';
      Hive.init(dir.path);
    });

    tearDown(() async {
      await Hive.close();
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    test('고른 언어가 재시작 후에도 남는다', () async {
      await HiveSettingsStore(boxName: boxName).saveLocale(AppLocale.zhHant);
      await Hive.box<String>(boxName).close();

      expect(
        await HiveSettingsStore(boxName: boxName).loadLocale(),
        AppLocale.zhHant,
      );
    });

    test('아직 안 골랐으면 null (언어 선택 화면이 뜬다)', () async {
      expect(await HiveSettingsStore(boxName: boxName).loadLocale(), isNull);
    });

    test('⭐ 저장값이 알 수 없는 키면 null — 엉뚱한 언어로 열지 않는다', () async {
      await Hive.openBox<String>(boxName);
      await Hive.box<String>(boxName).put(kLocaleKey, 'ja');

      expect(await HiveSettingsStore(boxName: boxName).loadLocale(), isNull);
    });

    test('clearLocale은 선택을 지운다', () async {
      final HiveSettingsStore store = HiveSettingsStore(boxName: boxName);
      await store.saveLocale(AppLocale.ko);
      await store.clearLocale();
      expect(await store.loadLocale(), isNull);
    });
  });
}
