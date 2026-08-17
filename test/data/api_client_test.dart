import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/data/api/api_exception.dart';
import 'package:wayu/data/api/busan_api_client.dart';
import 'package:wayu/data/api/json_transport.dart';
import 'package:wayu/data/api/response_envelope.dart';
import 'package:wayu/data/api/tour_api_client.dart';
import 'package:wayu/domain/models/region.dart' show CopyrightType;

/// 실제 API 응답을 그대로 저장한 픽스처.
/// (test/fixtures/api — 2026-08-17 실호출로 수집, 앱에 번들되지 않음)
String fixture(String name) {
  final File f = File('test/fixtures/api/$name');
  expect(f.existsSync(), isTrue, reason: '${f.path} 없음');
  return f.readAsStringSync();
}

BusanApiClient busanWith(Map<String, String> responses) => BusanApiClient(
  serviceKey: 'TEST-KEY',
  transport: FixtureTransport(responses),
);

TourApiClient tourWith(Map<String, String> responses) => TourApiClient(
  serviceKey: 'TEST-KEY',
  transport: FixtureTransport(responses),
);

void main() {
  group('ApiEnvelope — 세 가지 봉투를 구분한다', () {
    test('부산 AttractionService: 오퍼레이션 이름이 최상위 키', () {
      final ApiEnvelope e = ApiEnvelope.parse(
        fixture('busan_attraction_kr_uc255.json'),
        operationKey: 'getAttractionKr',
      );
      expect(e.code, '00');
      expect(e.items, hasLength(1));
      expect(e.items.first['MAIN_TITLE'], '흰여울문화마을');
    });

    test('BusanTourStaticService2: response/body/items/item', () {
      final ApiEnvelope e = ApiEnvelope.parse(fixture('busan_tourstat_26.json'));
      expect(e.code, '00');
      expect(e.totalCount, 26);
      expect(e.items, hasLength(26));
    });

    test('TourAPI: 정상 코드가 4자리 0000이다', () {
      final ApiEnvelope e = ApiEnvelope.parse(
        fixture('tour_kor_search_huinnyeoul.json'),
      );
      expect(e.code, '0000');
      expect(e.items, isNotEmpty);
    });

    test('결과 없음: items가 빈 문자열로 와도 빈 목록으로 읽는다', () {
      final ApiEnvelope e = ApiEnvelope.parse(
        fixture('tour_kor_search_empty.json'),
      );
      expect(e.code, '0000');
      expect(e.totalCount, 0);
      expect(e.items, isEmpty);
      expect(e.isEmpty, isTrue);
    });

    test('오퍼레이션 키를 잘못 주면 원인을 밝히며 실패한다', () {
      expect(
        () => ApiEnvelope.parse(
          fixture('busan_attraction_kr_uc255.json'),
          operationKey: 'getAttractionZht',
        ),
        throwsA(
          isA<ApiException>()
              .having(
                (ApiException e) => e.kind,
                'kind',
                ApiErrorKind.malformedResponse,
              )
              .having(
                (ApiException e) => e.message,
                'message',
                contains('getAttractionZht'),
              ),
        ),
      );
    });
  });

  group('오류 봉투', () {
    test('인증키 오류를 auth로 분류하고 코드 30을 담는다 (JSON 형태 — 실측)', () {
      expect(
        () => ApiEnvelope.parse(fixture('portal_error_bad_key.json')),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.kind, 'kind', ApiErrorKind.auth)
              .having((ApiException e) => e.code, 'code', '30')
              .having(
                (ApiException e) => e.message,
                'message',
                contains('등록되지 않은 서비스키'),
              ),
        ),
      );
    });

    test('가이드가 설명하는 XML 오류 봉투도 처리한다', () {
      const String xml = '''
<OpenAPI_ServiceResponse>
  <cmmMsgHeader>
    <errMsg>SERVICE ERROR</errMsg>
    <returnAuthMsg>LIMITED_NUMBER_OF_SERVICE_REQUESTS_EXCEEDS_ERROR</returnAuthMsg>
    <returnReasonCode>22</returnReasonCode>
  </cmmMsgHeader>
</OpenAPI_ServiceResponse>''';
      expect(
        () => ApiEnvelope.parse(xml),
        throwsA(
          isA<ApiException>()
              .having(
                (ApiException e) => e.kind,
                'kind',
                ApiErrorKind.quotaExceeded,
              )
              .having((ApiException e) => e.code, 'code', '22'),
        ),
      );
    });

    test('쿼터·인증 오류는 재시도 대상이 아니다', () {
      const ApiException quota = ApiException(
        kind: ApiErrorKind.quotaExceeded,
        message: '',
      );
      const ApiException net = ApiException(
        kind: ApiErrorKind.network,
        message: '',
      );
      expect(quota.isTransient, isFalse);
      expect(net.isTransient, isTrue);
    });

    test('코드 분류표가 가이드와 일치한다', () {
      expect(classifyPortalCode('30'), ApiErrorKind.auth);
      expect(classifyPortalCode('31'), ApiErrorKind.auth);
      expect(classifyPortalCode('32'), ApiErrorKind.auth);
      expect(classifyPortalCode('22'), ApiErrorKind.quotaExceeded);
      expect(classifyPortalCode('12'), ApiErrorKind.serviceUnavailable);
      expect(classifyPortalCode('20'), ApiErrorKind.serviceUnavailable);
      expect(classifyPortalCode('03'), ApiErrorKind.noData);
      expect(classifyPortalCode('05'), ApiErrorKind.serverTimeout);
      expect(classifyPortalCode('99'), ApiErrorKind.unknown);
    });
  });

  group('BusanApiClient', () {
    test('흰여울 단건: 좌표와 교통·편의시설 정보를 읽는다', () async {
      final BusanApiClient client = busanWith(<String, String>{
        'getAttractionKr': fixture('busan_attraction_kr_uc255.json'),
      });

      final AttractionItem it = await client.attraction(
        locale: AppLocale.ko,
        ucSeq: '255',
      );

      expect(it.ucSeq, '255');
      expect(it.localizedName, '흰여울문화마을');
      expect(it.lat, closeTo(35.07885, 1e-9));
      expect(it.lng, closeTo(129.04402, 1e-9));
      expect(it.gugunName, '영도구');
      expect(it.trafficInfo, contains('영선동 백련사'));
      expect(it.facilityInfo, contains('장애인'));
      expect(it.imageUrl, startsWith('https://'));
    });

    test('번체 응답에서 MAIN_TITLE은 한국어지만 PLACE는 번체다', () async {
      final BusanApiClient client = busanWith(<String, String>{
        'getAttractionZht': fixture('busan_attraction_zht_uc255.json'),
      });

      final AttractionItem it = await client.attraction(
        locale: AppLocale.zhHant,
        ucSeq: '255',
      );

      expect(it.mainTitle, '흰여울문화마을', reason: '중문 응답인데도 한국어로 온다(실측)');
      expect(it.place, '白淺灘文化村');
      expect(
        it.localizedName,
        '白淺灘文化村',
        reason: 'localizedName은 PLACE를 우선해야 한다',
      );
    });

    test('간체는 서버가 UC_SEQ를 무시해도 클라이언트가 걸러낸다', () async {
      // 이 픽스처는 UC_SEQ=365를 요청했는데 전체 목록 1페이지가 온 실제 응답이다.
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'getAttractionZhs': fixture('busan_attraction_zhs_ignores_ucseq.json'),
      });
      final BusanApiClient client = BusanApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      expect(BusanApiClient.ignoresUcSeq(AppLocale.zhHans), isTrue);
      expect(BusanApiClient.ignoresUcSeq(AppLocale.ko), isFalse);

      // 픽스처에 365가 없으므로(1페이지는 255~257) noData로 떨어진다 —
      // 서버 응답을 그대로 흘려보내지 않는다는 것이 요점.
      await expectLater(
        client.attraction(locale: AppLocale.zhHans, ucSeq: '365'),
        throwsA(
          isA<ApiException>().having(
            (ApiException e) => e.kind,
            'kind',
            ApiErrorKind.noData,
          ),
        ),
      );

      // 그리고 UC_SEQ를 URL에 싣지 않는다(무시되므로) + 큰 페이지를 요청한다.
      final Uri sent = transport.requested.single;
      expect(sent.queryParameters.containsKey('UC_SEQ'), isFalse);
      expect(sent.queryParameters['numOfRows'], '300');
    });

    test('간체 목록에서 원하는 항목이 있으면 정상 반환한다', () async {
      final BusanApiClient client = busanWith(<String, String>{
        'getAttractionZhs': fixture('busan_attraction_zhs_ignores_ucseq.json'),
      });

      final AttractionItem it = await client.attraction(
        locale: AppLocale.zhHans,
        ucSeq: '255',
      );
      expect(it.localizedName, '白川文化村', reason: '부산명소정보의 간체 표기(D-09 참고)');
    });

    test('국문은 UC_SEQ를 그대로 서버에 보낸다', () async {
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'getAttractionKr': fixture('busan_attraction_kr_uc365.json'),
      });
      final BusanApiClient client = BusanApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      final AttractionItem it = await client.attraction(
        locale: AppLocale.ko,
        ucSeq: '365',
      );
      expect(it.localizedName, '감천문화마을');
      expect(transport.requested.single.queryParameters['UC_SEQ'], '365');
    });

    test('오퍼레이션 매핑이 4로케일 모두 정의되어 있다', () {
      expect(BusanApiClient.operationFor(AppLocale.ko), 'getAttractionKr');
      expect(BusanApiClient.operationFor(AppLocale.zhHans), 'getAttractionZhs');
      expect(BusanApiClient.operationFor(AppLocale.zhHant), 'getAttractionZht');
      expect(BusanApiClient.operationFor(AppLocale.en), 'getAttractionEn');
    });
  });

  group('관광실태조사 (F5 플래너 근거)', () {
    late List<VisitorStat> stats;

    setUpAll(() async {
      final BusanApiClient client = busanWith(<String, String>{
        'getVisitorStatInfo2': fixture('busan_tourstat_26.json'),
      });
      stats = await client.visitorStats();
    });

    test('26개 관광지를 읽고 두 마을이 모두 포함된다', () {
      expect(stats, hasLength(26));
      final List<String> spots = stats.map((VisitorStat s) => s.spot).toList();
      expect(spots, contains('감천문화마을'));
      expect(spots, contains('흰여울문화마을'));
    });

    test('두 마을의 방문 성향이 실제로 다르다 (플래너 가중치 근거)', () {
      final VisitorStat hy = stats.firstWhere(
        (VisitorStat s) => s.spot == '흰여울문화마을',
      );
      final VisitorStat gc = stats.firstWhere(
        (VisitorStat s) => s.spot == '감천문화마을',
      );

      expect(hy.topAgeGroup, 'agetwenties', reason: '흰여울은 20대가 최다');
      expect(gc.topAgeGroup, 'ageforties', reason: '감천은 40대가 최다');
      expect(hy.topSpendCategory, 'entertainment', reason: '흰여울은 요식·유흥');
      expect(gc.topSpendCategory, 'distribution', reason: '감천은 유통');
      expect(
        hy.topAgeGroup,
        isNot(gc.topAgeGroup),
        reason: '두 지역 가중치를 다르게 줄 근거',
      );
    });

    test('총 방문객과 상위 출발지를 집계한다', () {
      final VisitorStat hy = stats.firstWhere(
        (VisitorStat s) => s.spot == '흰여울문화마을',
      );
      expect(hy.totalVisitors, greaterThan(200000));
      expect(hy.byAge, hasLength(6));
      expect(hy.byProvince.length, greaterThanOrEqualTo(15));
      expect(hy.topProvinces(3), hasLength(3));
      expect(hy.topProvinces(3).first, 'provincegyeonggi');
    });

    test('관광지명으로 통계를 찾는다', () async {
      final BusanApiClient client = busanWith(<String, String>{
        'getVisitorStatInfo2': fixture('busan_tourstat_26.json'),
      });
      expect((await client.visitorStatFor('감천문화마을'))?.spot, '감천문화마을');
      expect(await client.visitorStatFor('없는관광지'), isNull);
    });
  });

  group('TourApiClient', () {
    test('키워드 검색: 한국어 키워드로 번체 결과를 받는다', () async {
      final TourApiClient client = tourWith(<String, String>{
        'ChtService2/searchKeyword2': fixture(
          'tour_cht_search_huinnyeoul.json',
        ),
      });

      final List<TourItem> items = await client.searchKeyword(
        locale: AppLocale.zhHant,
        keyword: '흰여울',
      );

      expect(items, isNotEmpty);
      final TourItem village = items.firstWhere(
        (TourItem it) => it.contentId == '2762965',
      );
      expect(village.title, contains('白淺灘文化村'));
      expect(village.lat, isNotNull);
      expect(village.lng, isNotNull);
    });

    test('제목에 병기된 한국어 괄호를 떼어낸다', () {
      const TourItem it = TourItem(
        contentId: '1',
        contentTypeId: '76',
        title: '白淺灘文化村(흰여울문화마을)',
        addr1: '',
        lat: null,
        lng: null,
        copyright: null,
        firstImage: '',
        overview: '',
        homepage: '',
        tel: '',
        distanceM: null,
        modifiedTime: '',
      );
      expect(it.titleWithoutKoreanGloss, '白淺灘文化村');
    });

    test('한글 키워드가 UTF-8로 인코딩된다 (CP949 사고 방지)', () async {
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'searchKeyword2': fixture('tour_kor_search_huinnyeoul.json'),
      });
      final TourApiClient client = TourApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      await client.searchKeyword(locale: AppLocale.ko, keyword: '시장');

      final String sent = transport.requested.single.toString();
      expect(
        sent,
        contains('%EC%8B%9C%EC%9E%A5'),
        reason: 'UTF-8 인코딩이어야 한다',
      );
      expect(sent, isNot(contains('%BD%C3%C0%E5')), reason: 'CP949면 결과가 0건이 된다');
    });

    test('필수 파라미터 MobileOS·MobileApp을 항상 보낸다', () async {
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'searchKeyword2': fixture('tour_kor_search_huinnyeoul.json'),
      });
      final TourApiClient client = TourApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      await client.searchKeyword(locale: AppLocale.ko, keyword: '흰여울');

      final Map<String, String> q = transport.requested.single.queryParameters;
      expect(q['MobileOS'], 'AND');
      expect(q['MobileApp'], 'WayU');
      expect(q['_type'], 'json');
    });

    test('부산 필터는 lDongRegnCd=26을 쓴다 (areaCode는 v4.4에서 삭제됨)', () async {
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'searchKeyword2': fixture('tour_kor_search_huinnyeoul.json'),
      });
      final TourApiClient client = TourApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      await client.searchKeyword(
        locale: AppLocale.ko,
        keyword: '흰여울',
        busanOnly: true,
      );

      final Map<String, String> q = transport.requested.single.queryParameters;
      expect(q['lDongRegnCd'], '26');
      expect(q.containsKey('areaCode'), isFalse);
      expect(q.containsKey('contentTypeId'), isFalse);
    });

    test('빈 결과는 예외가 아니라 빈 목록이다', () async {
      final TourApiClient client = tourWith(<String, String>{
        'searchKeyword2': fixture('tour_kor_search_empty.json'),
      });
      expect(
        await client.searchKeyword(locale: AppLocale.ko, keyword: 'zzz'),
        isEmpty,
      );
    });

    test('상세정보에서 저작권 Type1/Type3을 구분한다', () async {
      final TourApiClient type1 = tourWith(<String, String>{
        'detailCommon2': fixture('tour_kor_detail_huinnyeoul_type1.json'),
      });
      final TourItem hy = await type1.detailCommon(
        locale: AppLocale.ko,
        contentId: '2684712',
      );
      expect(hy.copyright, CopyrightType.type1);
      expect(hy.allowsSummary, isTrue, reason: '흰여울은 요약 허용');
      expect(hy.overview, contains('피난민'));

      final TourApiClient type3 = tourWith(<String, String>{
        'detailCommon2': fixture('tour_kor_detail_gamcheon_type3.json'),
      });
      final TourItem gc = await type3.detailCommon(
        locale: AppLocale.ko,
        contentId: '1997221',
      );
      expect(gc.copyright, CopyrightType.type3);
      expect(gc.allowsSummary, isFalse, reason: '감천은 변경금지 — 요약 불가');
    });

    test('저작권 값이 없으면 요약을 허용하지 않는다', () async {
      final TourApiClient client = tourWith(<String, String>{
        'detailCommon2': fixture('tour_cht_detail_huinnyeoul.json'),
      });
      final TourItem it = await client.detailCommon(
        locale: AppLocale.zhHant,
        contentId: '2762965',
      );
      expect(it.copyright, isNull);
      expect(it.allowsSummary, isFalse);
    });

    test('위치기반 조회는 거리(dist)를 읽고 mapx/mapy 순서를 지킨다', () async {
      final FixtureTransport transport = FixtureTransport(<String, String>{
        'locationBasedList2': fixture('tour_kor_nearby_huinnyeoul.json'),
      });
      final TourApiClient client = TourApiClient(
        serviceKey: 'K',
        transport: transport,
      );

      final List<TourItem> items = await client.nearby(
        locale: AppLocale.ko,
        lat: 35.07885,
        lng: 129.04402,
      );

      expect(items, isNotEmpty);
      expect(items.first.distanceM, isNotNull);
      final TourItem tunnel = items.firstWhere(
        (TourItem it) => it.contentId == '2606221',
      );
      expect(tunnel.title, contains('흰여울해안터널'));
      expect(tunnel.distanceM! < 300, isTrue);

      final Map<String, String> q = transport.requested.single.queryParameters;
      expect(q['mapX'], '129.04402', reason: 'mapX는 경도');
      expect(q['mapY'], '35.07885', reason: 'mapY는 위도');
    });

    test('무장애여행 검색이 흰여울해안터널을 찾는다', () async {
      final TourApiClient client = tourWith(<String, String>{
        'KorWithService2': fixture('tour_with_search_huinnyeoul.json'),
      });
      final List<TourItem> items = await client.searchBarrierFree(
        keyword: '흰여울',
      );
      expect(items, hasLength(1));
      expect(items.single.contentId, '2606221');
    });

    test('로케일별 엔드포인트가 서로 다르다', () {
      final Set<String> endpoints = <String>{
        for (final AppLocale l in AppLocale.ordered)
          TourApiClient.endpointFor(l),
      };
      expect(endpoints, hasLength(4));
      expect(
        TourApiClient.endpointFor(AppLocale.zhHant),
        endsWith('ChtService2'),
      );
    });
  });

  group('FixtureTransport', () {
    test('없는 요청은 인증키를 가린 메시지로 실패한다', () async {
      final FixtureTransport t = FixtureTransport(<String, String>{});
      await expectLater(
        t.get(Uri.parse('https://x/y?serviceKey=SUPER-SECRET&keyword=a')),
        throwsA(
          isA<ApiException>().having(
            (ApiException e) => e.message,
            'message',
            isNot(contains('SUPER-SECRET')),
          ),
        ),
      );
    });
  });
}
