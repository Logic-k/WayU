/// assets/regions/*.json 스키마 버전.
///
/// 2 = WayU v4 기준(4로케일 필수, checkin/accessibility/crowdHint 분리).
/// 앱은 이 버전과 다른 파일을 거부한다(조용한 오독 방지).
const int kRegionSchemaVersion = 2;

/// QR 페이로드 형식: `wayu:v1:<regionId>:<checkpointId>`
const String kQrPayloadPrefix = 'wayu:v1';

/// 체크인 GPS 반경 허용 범위(m). 골목 GPS 오차를 고려한 상·하한.
/// 규칙 5에 따라 GPS 단독 판정은 금지이며, 이 값은 "후보 판정"에만 쓰인다.
const int kMinGpsRadiusM = 15;
const int kMaxGpsRadiusM = 150;
