// 개발기 전용 도구 — 앱에 포함되지 않는다.
//
// 시드 JSON의 sourceRefs를 따라 공공데이터를 조회하고, **현재 시드와 무엇이
// 다른지만 출력한다.** 자동으로 덮어쓰지 않는다 — 번체/간체 문구는 사람이
// 검토해야 하고(TODO(native-review)), Type3 콘텐츠는 요약 자체가 금지다.
//
// 실행:
//   dart run tool/enrich_seed.dart              (mock: 저장된 픽스처)
//   dart run tool/enrich_seed.dart --live       (.env의 인증키로 실호출)
//   dart run tool/enrich_seed.dart --live --region gamcheon
//
// ignore_for_file: avoid_print — CLI 도구이므로 stdout이 출력 수단이다.

import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/api/api_exception.dart';
import 'package:wayu/data/api/busan_api_client.dart';
import 'package:wayu/data/api/json_transport.dart';
import 'package:wayu/data/api/tour_api_client.dart';
import 'package:wayu/domain/models/region.dart';

const String _envPath = '.env';
const String _fixtureDir = 'test/fixtures/api';

void main(List<String> args) async {
  final bool live = args.contains('--live');
  final int regionIdx = args.indexOf('--region');
  final String? onlyRegion = regionIdx >= 0 && regionIdx + 1 < args.length
      ? args[regionIdx + 1]
      : null;

  print('=' * 76);
  print('WayU 시드 보강 진단  (${live ? "LIVE — 실API 호출" : "MOCK — 저장된 픽스처"})');
  print('=' * 76);

  final String key = live ? _loadKey() : 'MOCK-KEY';
  final JsonTransport transport = live
      ? HttpJsonTransport()
      : FixtureTransport(_loadFixtures());

  final BusanApiClient busan = BusanApiClient(
    serviceKey: key,
    transport: transport,
  );
  final TourApiClient tour = TourApiClient(
    serviceKey: key,
    transport: transport,
  );

  final List<File> seeds = Directory('assets/regions')
      .listSync()
      .whereType<File>()
      .where((File f) => f.path.endsWith('.json'))
      .toList();

  int diffCount = 0;
  int restricted = 0;

  for (final File seed in seeds) {
    final Region region = Region.fromJson(
      json.decode(seed.readAsStringSync()) as Map<String, dynamic>,
    );
    if (onlyRegion != null && region.id != onlyRegion) {
      continue;
    }

    print('');
    print('── ${region.id} (${region.name.rawFor(AppLocale.ko)}) '
        '체크포인트 ${region.checkpoints.length}곳 ──');

    for (final Checkpoint cp in region.checkpoints) {
      final SourceRefs refs = cp.sourceRefs;
      if (refs.isEmpty) {
        print('  ${cp.id}  (출처 참조 없음 — 보강 대상 아님)');
        continue;
      }

      print('  ${cp.id}  ${cp.name.rawFor(AppLocale.ko)}');

      // 1) 부산명소정보
      final String? ucSeq = refs.busanAttractionUcSeq;
      if (ucSeq != null) {
        for (final AppLocale locale in AppLocale.ordered) {
          try {
            final AttractionItem item = await busan.attraction(
              locale: locale,
              ucSeq: ucSeq,
            );
            diffCount += _report(
              '부산명소[${locale.jsonKey}]',
              seedValue: cp.name.rawFor(locale),
              apiValue: item.localizedName,
            );
            if (locale == AppLocale.ko) {
              diffCount += _reportCoord(cp, item.lat, item.lng, '부산명소');
              if (item.trafficInfo.isNotEmpty) {
                print('      · 교통정보 있음 (${item.trafficInfo.length}자) → F7 활용 가능');
              }
              if (item.facilityInfo.isNotEmpty) {
                print('      · 편의시설: ${_clip(item.facilityInfo, 60)}');
              }
            }
          } on ApiException catch (e) {
            print('      ! 부산명소[${locale.jsonKey}] ${e.kind.name}: ${e.message}');
          }
        }
      }

      // 2) TourAPI (로케일별 contentId)
      for (final AppLocale locale in AppLocale.ordered) {
        final String? cid = refs.tourApiContentIdFor(locale);
        if (cid == null) {
          continue;
        }
        try {
          final TourItem item = await tour.detailCommon(
            locale: locale,
            contentId: cid,
          );
          diffCount += _report(
            'TourAPI[${locale.jsonKey}]',
            seedValue: cp.name.rawFor(locale),
            apiValue: item.titleWithoutKoreanGloss,
          );
          if (!item.allowsSummary) {
            restricted++;
            print(
              '      ⛔ ${locale.jsonKey}: cpyrhtDivCd='
              '${item.copyright?.jsonKey ?? "없음"} — 원문 요약 금지, 자체 문구 유지',
            );
          } else if (item.overview.isNotEmpty) {
            print(
              '      ✎ ${locale.jsonKey}: 요약 가능 (overview ${item.overview.length}자)',
            );
          }
        } on ApiException catch (e) {
          print('      ! TourAPI[${locale.jsonKey}] ${e.kind.name}: ${e.message}');
        }
      }
    }
  }

  print('');
  print('=' * 76);
  print('차이 $diffCount건 · 변경금지(Type3 등) $restricted건');
  print('');
  print('다음 할 일:');
  print('  1. 위 차이 중 반영할 것을 assets/regions/*.json 에 직접 수정');
  print('  2. 중문 수정분에는 // TODO(native-review) 를 남기고 원어민 검토');
  print('  3. 좌표를 옮겼으면 coordSource 를 승격 (estimate → busan-attraction-api/tourapi/survey)');
  print('  4. flutter test 로 시드 검증 통과 확인');
  print('=' * 76);
}

/// 시드 값과 API 값이 다르면 출력하고 1을 반환한다.
int _report(String label, {required String seedValue, required String apiValue}) {
  if (apiValue.isEmpty || seedValue == apiValue) {
    return 0;
  }
  // 시드가 API 값을 포함하면(부제·수식어를 덧붙인 경우) 차이로 보지 않는다.
  if (seedValue.contains(apiValue)) {
    return 0;
  }
  print('      ≠ $label');
  print('          시드: $seedValue');
  print('          API : $apiValue');
  return 1;
}

const Distance _distance = Distance();

/// 좌표 차이가 30m를 넘으면 보고한다. 그 아래는 대표점 선정 차이로 본다.
int _reportCoord(Checkpoint cp, double? lat, double? lng, String label) {
  if (lat == null || lng == null) {
    return 0;
  }
  final double metres = _distance.as(
    LengthUnit.Meter,
    cp.coord,
    LatLng(lat, lng),
  );
  if (metres < 30) {
    return 0;
  }
  print(
    '      ≠ $label 좌표: 시드 (${cp.coord.latitude}, ${cp.coord.longitude}) '
    'vs API ($lat, $lng) — 약 ${metres.toStringAsFixed(0)}m 차이',
  );
  return 1;
}

String _clip(String s, int n) {
  final String flat = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return flat.length <= n ? flat : '${flat.substring(0, n)}…';
}

String _loadKey() {
  final File env = File(_envPath);
  if (!env.existsSync()) {
    stderr.writeln('$_envPath 가 없습니다. DATA_GO_KR_KEY=... 한 줄을 넣어주세요.');
    exit(2);
  }
  for (final String line in env.readAsLinesSync()) {
    if (line.startsWith('DATA_GO_KR_KEY=')) {
      final String key = line.split('=').skip(1).join('=').trim();
      if (key.isEmpty) {
        stderr.writeln('DATA_GO_KR_KEY 값이 비어 있습니다.');
        exit(2);
      }
      return key;
    }
  }
  stderr.writeln('$_envPath 에 DATA_GO_KR_KEY 가 없습니다.');
  exit(2);
}

/// 저장된 실응답을 요청 URL 조각 → 본문으로 매핑한다.
Map<String, String> _loadFixtures() {
  final Directory dir = Directory(_fixtureDir);
  if (!dir.existsSync()) {
    return <String, String>{};
  }
  // 파일 이름에서 어떤 요청인지 유추할 수 없으므로 명시 매핑을 쓴다.
  const Map<String, String> map = <String, String>{
    'getAttractionKr': 'busan_attraction_kr_uc255.json',
    'getAttractionZht': 'busan_attraction_zht_uc255.json',
    'getAttractionZhs': 'busan_attraction_zhs_ignores_ucseq.json',
    'getVisitorStatInfo2': 'busan_tourstat_26.json',
    'KorService2/detailCommon2': 'tour_kor_detail_huinnyeoul_type1.json',
    'ChtService2/detailCommon2': 'tour_cht_detail_huinnyeoul.json',
    'KorService2/searchKeyword2': 'tour_kor_search_huinnyeoul.json',
    'ChtService2/searchKeyword2': 'tour_cht_search_huinnyeoul.json',
    'KorWithService2/searchKeyword2': 'tour_with_search_huinnyeoul.json',
    'locationBasedList2': 'tour_kor_nearby_huinnyeoul.json',
  };
  final Map<String, String> out = <String, String>{};
  map.forEach((String pattern, String file) {
    final File f = File('$_fixtureDir/$file');
    if (f.existsSync()) {
      out[pattern] = f.readAsStringSync();
    }
  });
  return out;
}
