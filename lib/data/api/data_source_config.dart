/// 데이터 소스 전환 — **이 파일 한 줄로 mock ↔ 실API를 바꾼다.**
///
/// 앱 런타임(규칙 6: 오프라인 필수)은 번들 에셋만 읽으므로, 여기서 켜는 실API는
/// **개발기 시드 보강 도구**(tool/enrich_seed.dart)와 검증 테스트에서만 쓰인다.
/// 사용자 기기에서 이 경로를 타지 않는 것이 설계 의도다.
library;

enum DataSourceMode {
  /// 번들 픽스처(assets/fixtures)를 읽는다. 키 불필요, 오프라인 동작, 기본값.
  mock,

  /// data.go.kr에 실제 호출. 인증키가 필요하다.
  live,
}

/// ⬇⬇⬇ 이 한 줄만 바꾸면 된다 ⬇⬇⬇
const DataSourceMode kDataSourceMode = DataSourceMode.mock;

/// 인증키 주입 경로.
///
/// 키를 소스에 넣지 않는다(규칙: `.env`·`--dart-define`만). 실행 예:
/// `dart run tool/enrich_seed.dart --dart-define=DATA_GO_KR_KEY=...`
/// 또는 개발기에서 `.env`를 읽는 도구 쪽 로더를 쓴다.
const String kServiceKeyDefine = String.fromEnvironment(
  'DATA_GO_KR_KEY',
  defaultValue: '',
);

/// 공공데이터포털 엔드포인트 (2026-08-17 실호출 확인, 전부 https).
class Endpoints {
  const Endpoints._();

  /// 부산광역시 계열 — `resultType=json`, resultCode 2자리(`00`)
  static const String busanAttraction =
      'https://apis.data.go.kr/6260000/AttractionService';
  static const String busanTourStat =
      'https://apis.data.go.kr/6260000/BusanTourStaticService2';

  /// 한국관광공사 TourAPI 계열 — `_type=json`, resultCode 4자리(`0000`),
  /// MobileOS·MobileApp 필수
  static const String tourKor = 'https://apis.data.go.kr/B551011/KorService2';
  static const String tourChs = 'https://apis.data.go.kr/B551011/ChsService2';
  static const String tourCht = 'https://apis.data.go.kr/B551011/ChtService2';
  static const String tourEng = 'https://apis.data.go.kr/B551011/EngService2';
  static const String tourWith =
      'https://apis.data.go.kr/B551011/KorWithService2';
}

/// TourAPI가 요구하는 앱 식별자. 활용 통계 산출용이라 반드시 보낸다(가이드 명시).
const String kTourApiMobileApp = 'WayU';

/// 법정동 시도 코드 — 부산 (v4.3에서 areaCode를 대체)
const String kLDongRegnCdBusan = '26';
