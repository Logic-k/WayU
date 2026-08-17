import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/data/regions/region_validator.dart';
import 'package:wayu/domain/models/region.dart';

import '../support/region_fixtures.dart';

/// 메모리 기반 가짜 번들.
///
/// CachingAssetBundle이 아니라 AssetBundle을 직접 상속한다 — 번들이 스스로
/// 캐시해버리면 "저장소가 캐시하는지"를 검증할 수 없다.
class _FakeBundle extends AssetBundle {
  _FakeBundle(this.contents);

  final Map<String, String> contents;
  final List<String> requested = <String>[];

  @override
  Future<ByteData> load(String key) async {
    requested.add(key);
    final String? value = contents[key];
    if (value == null) {
      throw StateError('Asset not found: $key');
    }
    final Uint8List bytes = utf8.encode(value);
    return ByteData.view(bytes.buffer);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const String pathA = 'assets/regions/a.json';
  const String pathB = 'assets/regions/b.json';

  String encode(Map<String, dynamic> json) => jsonEncode(json);

  test('선언한 에셋을 모두 읽어 지역 목록을 만든다', () async {
    final Map<String, dynamic> b = deepCopy(validRegionJson())
      ..['id'] = 'othertown';
    for (final Map<String, dynamic> cp
        in (b['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      (cp['checkin'] as Map<String, dynamic>)['qrPayload'] =
          'wayu:v1:othertown:${cp['id']}';
    }

    final _FakeBundle bundle = _FakeBundle(<String, String>{
      pathA: encode(validRegionJson()),
      pathB: encode(b),
    });
    final RegionRepository repository = RegionRepository(
      bundle: bundle,
      assetPaths: <String>[pathA, pathB],
    );

    final List<Region> regions = await repository.loadAll();

    expect(regions, hasLength(2));
    expect(
      regions.map((Region r) => r.id),
      <String>['testville', 'othertown'],
    );
    expect(bundle.requested, <String>[pathA, pathB]);
  });

  test('두 번째 호출은 캐시를 쓴다 (에셋 재요청 없음)', () async {
    final _FakeBundle bundle = _FakeBundle(<String, String>{
      pathA: encode(validRegionJson()),
    });
    final RegionRepository repository = RegionRepository(
      bundle: bundle,
      assetPaths: <String>[pathA],
    );

    await repository.loadAll();
    await repository.loadAll();

    expect(bundle.requested, hasLength(1));

    repository.clearCache();
    await repository.loadAll();
    expect(bundle.requested, hasLength(2));
  });

  test('반환된 목록은 수정할 수 없다', () async {
    final RegionRepository repository = RegionRepository(
      bundle: _FakeBundle(<String, String>{pathA: encode(validRegionJson())}),
      assetPaths: <String>[pathA],
    );
    final List<Region> regions = await repository.loadAll();

    expect(() => regions.clear(), throwsUnsupportedError);
  });

  group('실패 처리', () {
    test('에셋이 없으면 경로를 담아 실패한다', () async {
      final RegionRepository repository = RegionRepository(
        bundle: _FakeBundle(<String, String>{}),
        assetPaths: <String>[pathA],
      );

      expect(
        repository.loadAll(),
        throwsA(
          isA<RegionLoadException>().having(
            (RegionLoadException e) => e.assetPath,
            'assetPath',
            pathA,
          ),
        ),
      );
    });

    test('깨진 JSON은 파싱 실패로 보고한다', () async {
      final RegionRepository repository = RegionRepository(
        bundle: _FakeBundle(<String, String>{pathA: '{ this is not json'}),
        assetPaths: <String>[pathA],
      );

      expect(
        repository.loadAll(),
        throwsA(
          isA<RegionLoadException>().having(
            (RegionLoadException e) => e.message,
            'message',
            contains('JSON 파싱 실패'),
          ),
        ),
      );
    });

    test('schemaVersion 불일치를 그대로 보고한다', () async {
      final Map<String, dynamic> old = deepCopy(validRegionJson())
        ..['schemaVersion'] = 1;
      final RegionRepository repository = RegionRepository(
        bundle: _FakeBundle(<String, String>{pathA: encode(old)}),
        assetPaths: <String>[pathA],
      );

      expect(
        repository.loadAll(),
        throwsA(
          isA<RegionLoadException>().having(
            (RegionLoadException e) => e.message,
            'message',
            contains('지원하지 않습니다'),
          ),
        ),
      );
    });

    test('검증 오류가 있으면 로드 자체를 실패시킨다', () async {
      final Map<String, dynamic> broken = deepCopy(validRegionJson());
      ((broken['checkpoints'] as List<dynamic>)
              .cast<Map<String, dynamic>>()[0]['checkin']
          as Map<String, dynamic>)['qrPayload'] = '';

      final RegionRepository repository = RegionRepository(
        bundle: _FakeBundle(<String, String>{pathA: encode(broken)}),
        assetPaths: <String>[pathA],
      );

      expect(
        repository.loadAll(),
        throwsA(
          isA<RegionLoadException>().having(
            (RegionLoadException e) => e.message,
            'message',
            contains('검증 실패'),
          ),
        ),
      );
    });

    test('지역 간 QR 충돌도 로드 단계에서 잡는다', () async {
      // b가 a의 페이로드를 그대로 복사한 상황(파일 복붙 실수).
      final Map<String, dynamic> b = deepCopy(validRegionJson())
        ..['id'] = 'othertown';

      final RegionRepository repository = RegionRepository(
        bundle: _FakeBundle(<String, String>{
          pathA: encode(validRegionJson()),
          pathB: encode(b),
        }),
        assetPaths: <String>[pathA, pathB],
      );

      expect(repository.loadAll(), throwsA(isA<RegionLoadException>()));
    });
  });

  test('validateAll은 경고까지 돌려준다', () async {
    final Map<String, dynamic> json = deepCopy(validRegionJson());
    for (final Map<String, dynamic> cp
        in (json['checkpoints'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      cp['coordSource'] = 'estimate';
    }

    final RegionRepository repository = RegionRepository(
      bundle: _FakeBundle(<String, String>{pathA: encode(json)}),
      assetPaths: <String>[pathA],
    );

    final ValidationResult result = await repository.validateAll();
    expect(result.isValid, isTrue);
    expect(result.warnings, isNotEmpty);
  });

  test('실제 번들 목록(kBundledRegionAssets)은 두 지역을 가리킨다', () {
    expect(kBundledRegionAssets, hasLength(2));
    expect(
      kBundledRegionAssets,
      containsAll(<String>[
        'assets/regions/huinnyeoul.json',
        'assets/regions/gamcheon.json',
      ]),
    );
  });

  test('AppLocale 순서는 언어 선택 화면 순서와 같다', () {
    expect(AppLocale.ordered, <AppLocale>[
      AppLocale.ko,
      AppLocale.zhHans,
      AppLocale.zhHant,
      AppLocale.en,
    ]);
  });
}
