import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/domain/passport/passport.dart';
import 'package:wayu/domain/passport/stamp_record.dart';

StampRecord _stamp(
  String checkpointId, {
  String region = 'huinnyeoul',
  int minute = 0,
  StampMethod method = StampMethod.gps,
}) => StampRecord(
  regionId: region,
  checkpointId: checkpointId,
  at: DateTime.utc(2026, 8, 17, 10, minute),
  method: method,
);

void main() {
  group('StampRecord 직렬화', () {
    test('왕복해도 값이 같다', () {
      final StampRecord original = _stamp('hy-01', method: StampMethod.qr);
      expect(StampRecord.fromJson(original.toJson()), original);
    });

    test('시각은 UTC로 저장된다 (기기 시간대와 무관하게 순서 유지)', () {
      final StampRecord local = StampRecord(
        regionId: 'huinnyeoul',
        checkpointId: 'hy-01',
        at: DateTime.utc(2026, 8, 17, 1).toLocal(),
        method: StampMethod.gps,
      );
      expect(local.toJson()['at'], '2026-08-17T01:00:00.000Z');
    });

    test('알 수 없는 method는 스탬프를 버리지 않고 qr로 읽는다', () {
      final StampRecord read = StampRecord.fromJson(<String, dynamic>{
        'regionId': 'huinnyeoul',
        'checkpointId': 'hy-01',
        'at': '2026-08-17T10:00:00.000Z',
        'method': 'nfc', // 미래에 추가될지도 모르는 값
      });
      expect(read.method, StampMethod.qr);
      expect(read.checkpointId, 'hy-01');
    });

    test('키는 지역+지점이라 같은 지점이 중복되지 않는다', () {
      expect(_stamp('hy-01').key, 'huinnyeoul/hy-01');
      expect(
        _stamp('hy-01', region: 'gamcheon').key,
        isNot(_stamp('hy-01').key),
      );
    });
  });

  group('Passport 집계', () {
    test('빈 여권', () {
      expect(Passport.empty.count, 0);
      expect(Passport.empty.isEmpty, isTrue);
      expect(Passport.empty.has('huinnyeoul', 'hy-01'), isFalse);
    });

    test('적립 시각 순으로 정렬한다', () {
      final Passport p = Passport(<StampRecord>[
        _stamp('hy-03', minute: 30),
        _stamp('hy-01', minute: 10),
        _stamp('hy-02', minute: 20),
      ]);
      expect(
        p.all.map((StampRecord s) => s.checkpointId),
        <String>['hy-01', 'hy-02', 'hy-03'],
      );
    });

    test('같은 지점을 다시 찍으면 첫 방문 시각을 지킨다', () {
      final Passport p = Passport(<StampRecord>[
        _stamp('hy-01', minute: 10),
      ]).withStamp(_stamp('hy-01', minute: 50, method: StampMethod.qr));

      expect(p.count, 1);
      expect(p.stampFor('huinnyeoul', 'hy-01')!.at.minute, 10);
      expect(p.stampFor('huinnyeoul', 'hy-01')!.method, StampMethod.gps);
    });

    test('지역별로 분리해 센다', () {
      final Passport p = Passport(<StampRecord>[
        _stamp('hy-01'),
        _stamp('hy-02'),
        _stamp('gc-01', region: 'gamcheon'),
      ]);
      expect(p.countForRegion('huinnyeoul'), 2);
      expect(p.countForRegion('gamcheon'), 1);
      expect(p.forRegion('gamcheon').single.checkpointId, 'gc-01');
    });

    group('완주 판정', () {
      final Passport p = Passport(<StampRecord>[
        _stamp('hy-01', minute: 10),
        _stamp('hy-02', minute: 40),
        _stamp('hy-03', minute: 25),
      ]);

      test('목록 전부를 모으면 완주다', () {
        expect(p.hasAll('huinnyeoul', <String>['hy-01', 'hy-02']), isTrue);
      });

      test('하나라도 빠지면 미완주다', () {
        expect(
          p.hasAll('huinnyeoul', <String>['hy-01', 'hy-99']),
          isFalse,
        );
      });

      test('⭐ 빈 목록은 완주가 아니다 (완주할 것이 없다)', () {
        // every()는 빈 목록에서 true를 준다 — 그대로 두면 코스가 비었을 때
        // 인증서가 발급된다.
        expect(p.hasAll('huinnyeoul', <String>[]), isFalse);
        expect(Passport.empty.hasAll('huinnyeoul', <String>[]), isFalse);
      });

      test('다른 지역의 같은 id는 세지 않는다', () {
        expect(p.hasAll('gamcheon', <String>['hy-01']), isFalse);
      });

      test('진행률은 모은 개수다', () {
        expect(
          p.progress('huinnyeoul', <String>['hy-01', 'hy-02', 'hy-99']),
          2,
        );
      });

      test('완주 시각은 마지막 스탬프 시각이다 (입력 순서와 무관)', () {
        // hy-02(40분)가 마지막이지만 목록 순서는 01, 02, 03이다.
        expect(
          p.completedAt('huinnyeoul', <String>['hy-01', 'hy-02', 'hy-03']),
          DateTime.utc(2026, 8, 17, 10, 40),
        );
      });

      test('미완주면 완주 시각이 없다', () {
        expect(
          p.completedAt('huinnyeoul', <String>['hy-01', 'hy-99']),
          isNull,
        );
      });
    });
  });
}
