# WayU — 부산 골목여행 AR 스탬프 앱

부산관광공사 「2026 공공데이터·AI 활용 아이디어 공모전」(1차 서류, 마감 2026-09-09) 출품 MVP.
<!-- TODO(verify): 2026-08-17 웹 검색으로는 위 공고(9/9 마감)를 확인하지 못함. 검색된 것은
     "2026 부산광역시 공공데이터·AI 활용 창업경진대회"(접수 4/29~6/25, 종료). bto.or.kr 원문 확인 필수 (docs/plan.md §0) -->
심사 최대 배점(유사 대회 기준): 공공데이터 활용도 ~30% + 발전 가능성 ~20%.
→ 모든 결정 기준: "공공데이터가 기능의 엔진임을 코드·문서로 증명".

## 제품
- 대상 지역: 흰여울문화마을(영도구)·감천문화마을(사하구), 지역 비종속 JSON으로 확장 가능
- 타깃: 1차 중화권 FIT(간체 zh-Hans / 번체 zh-Hant — 대만·홍콩), 2차 국내 여행객
- 핵심 플로우: 언어 선택 → 조건 입력 → 코스 생성 → 지도 → 체크포인트 체크인(라이트 AR 또는 QR) → 스탬프 여권 → 완주 인증서 공유

## 불변 규칙 (위반 = 작업 중단 후 보고)
1. ZERO-COST: 유료 SDK·API·에셋 금지. 새 의존성은 라이선스·무료조건을 docs/cost-audit.md에 기록 후 추가.
   - GPL 계열 의존성 금지 (예: flutter_map_tile_caching — 확인됨 GPL-v3)
2. AR 제약: ARCore/ARKit/ar_flutter_plugin 계열 금지 (중국 내수 단말 GMS 미탑재).
   라이트 AR = camera 프리뷰 + GPS 거리 + 방위각 오버레이 자체 구현만 허용.
3. 타일 정책: OSM 공식 타일서버에서 사전/대량 다운로드 절대 금지 (사용정책 위반, 차단 사유).
   오프라인 지도 = 합법 추출본(Geofabrik/Protomaps)으로 생성한 PMTiles/MBTiles를 assets로 번들.
4. LLM 프라이버시: 무료 티어 LLM에 사용자 개인정보·정밀 위치이력 전송 금지. 익명화된 조건값만 전송.
5. 체크인 신뢰성: GPS 단독 판정 금지. 항상 QR 경로를 동급으로 제공 (골목 GPS 오차 수십~수백 m).
6. 오프라인 필수: 비행기 모드에서 LLM 보강 제외 전 기능 동작이 P0 완료 조건.
7. Live-State-Truth: 패키지 버전·API 응답은 실확인 후 사용. 불가 시 mock + `// TODO(verify):`.
8. Scope-Fence: 명세 밖 기능은 구현 금지, docs/backlog.md에 제안만.
9. 마일스톤마다 빌드 가능 상태로 커밋 + docs/verification.md에 자체 반박 검증 기록.
   필수 시나리오: 위치권한 거부 / GPS 오차 100m+ / 완전 오프라인 / 카메라권한 거부 /
   나침반 센서 없음(null) / 간체·번체 폰트 렌더링 / LLM 쿼터 소진 폴백.

## 기술 스택 (확정 — 버전은 2026-08-17 pub.dev 실확인, docs/cost-audit.md 참조)
- Flutter 3.41.5 / Dart 3.11.3, Android 우선 / flutter_riverpod 3.x / hive_ce 2.19.x + hive_ce_flutter 2.3.x
  (원본 hive는 미유지보수 — 사용 금지)
- 지도(D-01 확정 = [A] 벡터): flutter_map **7.0.2** + vector_map_tiles 8.0.0 + vector_map_tiles_pmtiles 1.5.0 + pmtiles 1.3.0
  - PMTiles는 에셋 → 앱 문서폴더 복사 후 로컬 파일로 연다(에셋 직접 읽기 불가). 지역 bounds가 곧 추출 bbox
  - flutter_map 8.x로 올리지 말 것 — vector_map_tiles 안정판이 ^7.0.2에 묶여 있다 (backlog B-02)
- 센서: geolocator 14.x + flutter_compass 0.8.1(1차) + sensors_plus 7.x magnetometer(폴백 — Android null 대비)
- QR: mobile_scanner 7.x (bundled ML Kit — GMS 불필요 여부 M4에서 실기 검증; 대안 zxing2 순수 Dart)
- i18n: ARB 4종(ko, zh-Hans, zh-Hant, en) + Noto Sans KR/SC/TC(OFL)
- AI 2계층: rule_based_planner(온디바이스, 항상 동작) + llm_planner(무료 티어, 설명문만 보강,
  JSON 강제, 실패·쿼터소진·오프라인 시 규칙 기반 결과로 완결)

## 공공데이터 (docs/data-mapping.md에 기능←데이터 1:1 표 유지)
- 부산광역시_부산명소정보 (data.go.kr/15063481) — 흰여울 포함, 부산 데이터 요건 충족
  - 확인됨(2026-08-17): 엔드포인트 https://apis.data.go.kr/6260000/AttractionService/
    오퍼레이션 getAttractionKr / getAttractionEn / getAttractionJa / getAttractionZhs / getAttractionZht,
    응답에 LAT·LNG·MAIN_TITLE·ADDR1·ITEMCNTNTS·MAIN_IMG_* 포함, 개발계정 10,000/일, 이용허락 제한 없음
- TourAPI 국문 KorService2(15101578) / 중문간체 ChsService2(15101764) / 중문번체 **ChtService2(15101769)**
  - 확인됨(2026-08-17): 2025-05-12 공지로 *Service1 → *Service2 전환(오퍼레이션 접미사 2: searchKeyword2,
    areaBasedList2, detailCommon2, locationBasedList2). 개발계정 1,000/일. 흰여울·감천 등재 여부는 searchKeyword2 실호출로 검증(M2)
- 부산 빅데이터포털 유동인구 → crowdHint / 부산 관광실태조사 → 플래너 가중치 / 부산버스정보 → 코스 연결
- 원칙: mock-first, data_source.dart 설정 한 줄로 mock↔실API 교체

## 스키마 요지 (assets/regions/*.json, schemaVersion 2)
names·story·qrLocationHint는 {ko, zh-Hans, zh-Hant, en} 4키 필수.
checkpoint = coord + checkin{gpsRadiusM 가변, qrPayload} + accessibility{stairs, steepGrade, wheelchair}
+ crowdHint{peak, source} + arStampAsset + tags. courses = checkpointIds 순서 + durationMin + difficulty.
번체는 간체 자형 변환 금지(어휘 상이) — 자동 생성분은 `// TODO(native-review)`.

## 마일스톤
M1 스캐폴딩+스키마+시드 JSON(흰여울 8~10, 감천 10~12: 공식 스탬프코스 동선 참조)+스키마/로케일 테스트
M2 데이터 레이어(mock-first 어댑터: 국문·간체·번체·부산명소)+data-sources.md+cost-audit.md
M3 지도: PMTiles 에셋 파이프라인 문서화(합법 추출→변환→번들)+오프라인 렌더 확인
M4 체크인(라이트 AR+QR)+bearing_overlay·checkin_logic 단위테스트+센서 null 폴백
M5 플래너 2계층(규칙 기반 완성→무료 LLM 실측 채택)+rule_based_planner 테스트
M6 여권·완주 인증서·로케일별 공유 프리셋(ko: 인스타/카톡, zh-Hans: 위챗/샤오홍슈,
   zh-Hant: 인스타/스레드, 개별 SNS SDK 금지 — 시스템 공유 시트+캡션 복사)+ARB 4종
M7 docs 완성+pitch.md(문제정의→이중타깃→데이터 매핑→AI 2계층→차별화 매트릭스→확장 로드맵, A4 2장)

## 프로젝트 구조 (M2 기준)
```
lib/core/locale/      app_locale.dart(순수 Dart — Flutter 금지) · app_locale_flutter.dart(Locale 변환)
                      localized_text.dart(4키 + 폴백)
lib/domain/models/    Region · Checkpoint · Course · SourceRefs · CopyrightType · schema_version.dart(=2)
lib/data/regions/     region_validator(정합성) · region_repository(에셋 전용) · region_providers(Riverpod)
lib/core/ui/          async_view.dart(foldAsync — AsyncValue 분기는 반드시 이걸 쓴다)
lib/data/api/         data_source_config(mock↔live 한 줄) · busan_api_client(6260000)
                      tour_api_client(B551011) · response_envelope(봉투 3종) · api_exception · json_transport
lib/data/tiles/       tile_archive_service(에셋→파일) · tile_providers · tile_cache(캐시 폴더 주입)
lib/features/map/     map_screen(FlutterMap + PMTiles 벡터 + 마커/폴리라인 + 저작자표시)
lib/domain/checkin/   checkin_logic(판정) · bearing_math(방위+기울기보정) · qr_payload
lib/data/sensors/     heading_source(나침반→자력계 폴백) · location_source(권한 상태)
lib/features/checkin/ checkin_controller · checkin_screen(라이트 AR) · qr_scan_sheet
lib/domain/planner/    rule_based_planner(1계층 — 코스를 결정) · planner_service(2계층 합성)
                       planner_request · planned_course · visitor_profile
lib/data/llm/          llm_client(LlmPromptPayload = 프라이버시 경계) · gemini_llm_client
lib/features/planner/  planner_screen(조건 입력 → 코스) · planner_providers
assets/planner/        visitor_stats.json (관광실태조사 15056572 실측 발췌 — 플래너 가중치)
tool/measure_llm.dart  무료 LLM 실측 (dart run, --burst N)
assets/tiles/         wayu-busan.pmtiles (2.0 MB) ※ 생성 절차: docs/pmtiles-pipeline.md
lib/features/         language(언어 선택) · regions(지역·체크포인트 목록)
lib/l10n/             app_ko/app_zh(간체)/app_zh_Hant/app_en .arb → generated/
assets/regions/       huinnyeoul.json(10곳) · gamcheon.json(12곳)  ※ 스키마: docs/schema.md
test/fixtures/api/    실제 API 응답 픽스처(번들 안 됨) — API 테스트는 전부 이걸로 돈다
tool/enrich_seed.dart 시드 보강 진단 (dart run, --live로 실호출)
```
- 지역 추가 = JSON 1개 + `kBundledRegionAssets` 한 줄. 코드 수정 불필요.
- ARB 수정 후 `flutter gen-l10n` 필요. `Locale('zh', 'Hans')`는 app_zh.arb(간체)로 해석된다.
- **`lib/core/locale/app_locale.dart`와 도메인·데이터 레이어에 Flutter 임포트를 넣지 말 것** — `tool/` CLI가 `dart run`으로 돌지 않게 된다.
- **한글이 든 파일은 PowerShell 텍스트 치환 금지** (인코딩 손상). Edit/Write 도구만 사용.
- **바이너리 출력에 PowerShell `>` 리다이렉션 금지** (인코딩 변환으로 손상). Bash에서 받는다.

## UI 규약 (M3 실측 반영 — 하드하게 물린 함정)
- **`AsyncValue.when()` 사용 금지. `foldAsync`(lib/core/ui/async_view.dart)를 쓴다.**
  Riverpod 3은 실패를 `AsyncError`가 아니라 `AsyncLoading(error: …)`로 주기 때문에
  `when(loading:)`이 오류를 영구히 가리고 스피너만 돈다. 실제로 지도가 이 증상으로 죽었다.
- 상위 프로바이더가 실패할 수 있으면 하위에서 `ref.watch(상위.future)`를 await하지 말 것 —
  오류가 전파되지 않는다. 서비스를 직접 호출해 본문에서 던지게 한다.
- 지도 위젯 테스트: `pumpAndSettle`은 **반드시 타임아웃**한다(렌더러가 계속 프레임 요청).
  실제 파일 I/O는 `tester.runAsync` 안에서만 완료된다. `VectorTileLayer`에는 `cacheFolder`를
  반드시 주입한다(안 주면 path_provider를 직접 호출해 테스트에서 MissingPluginException).
  **스피너(CircularProgressIndicator)가 떠 있는 화면에서도 `pumpAndSettle`은 영구 대기한다** —
  QR 시트에서 실제로 걸렸다. 고정 횟수 `pump`를 쓴다.
- **카메라는 앱 전체에서 한 번에 하나만 연다.** 라이트 AR 프리뷰와 QR 스캐너가 동시에
  열리면 **앱이 통째로 멈춘다**(실기 확인 — 탭·BACK 무반응, logcat 무음, CPU는 idle).
  스캐너를 띄우기 전에 `LiveCameraPreview.enabled=false`로 양보하고, 닫으면 다시 잡는다.
  재획득은 **실패할 수 있으므로 재시도**한다(스캐너가 아직 카메라를 놓지 않았을 수 있다).
- `CameraController.initialize()` 완료는 **첫 프레임 도착이 아니다.** 그 사이 상자가 비어
  보이므로 안내를 프리뷰 **뒤에** 깔아둔다(프레임이 오면 자연히 덮인다).
- **지도 마커 라벨을 전부 그리지 말 것** — 흰여울 10곳이 600 m 안에 몰려 있어 판독 불가가 된다.
  기본 숨김 + 탭 선택 + 하단 카드에 전체 이름.
- `CameraFit`에 **비대칭 padding을 주지 말 것** — flutter_map이 `(paddingBR-paddingTL)/2`만큼
  중심을 옮겨 최상단 지점이 화면 밖으로 밀린다. fit 쪽 `maxZoom`도 같은 방향으로 작용한다.
- 지도 위 안내 배너를 **상단에 두지 말 것** — 마커를 덮어 누를 수 없게 된다. 하단에 모은다.
- 화면 검증은 `flutter install`만으로 부족하다 — **`flutter build apk --debug`를 먼저 돌려야
  한다**(install은 재빌드하지 않아 이전 APK가 설치된다).

## 실API 사용 규칙 (M2 실측 반영 — docs/data-sources.md 필독)
- 부산 계열(`6260000`)과 TourAPI(`B551011`)는 **별도 클라이언트**다. `resultType=json` vs `_type=json`,
  정상코드 `00` vs `0000`, 응답 봉투 3종이 다르다. 합치면 조용히 깨진다.
- TourAPI는 `MobileOS`·`MobileApp` 필수. 지역 필터는 `lDongRegnCd=26`(부산) — `areaCode`는 v4.4에서 삭제됨.
- `getAttractionZhs`는 `UC_SEQ`를 **무시**한다 → 목록 받아 클라이언트에서 필터링(구현됨).
- 오류는 `{"OpenAPI_ServiceResponse":{"cmmMsgHeader":...}}` JSON 또는 XML로 온다. 둘 다 처리(구현됨).
- **`cpyrhtDivCd=Type3`은 변경금지** — overview 요약 금지. 값이 없으면 보수적으로 금지. docs/cost-audit.md §1-b

## AI 2계층 규약 (M5)
- **LLM은 코스를 바꾸지 못한다.** `RuleBasedPlanner`가 코스를 결정하고 LLM은 `narrative`만 채운다.
  이 경계를 넘는 코드를 쓰지 말 것 — 무료 티어가 죽어도 제품이 살아야 한다(규칙 6·9).
- **LLM에 나가는 것은 `LlmPromptPayload`에 담긴 것뿐이다**(규칙 4). 좌표·기기ID·체크인 이력 금지.
  시간은 `short/medium/long` 구간값으로만. 필드를 늘리면 화이트리스트 테스트가 깨진다.
- `privacyViolations()`가 전송 전 자체 점검하며 위반이면 **네트워크를 타지 않는다.**
- 모델이 언어 지시를 무시하는 일이 흔하다 → `NarrativeLanguageCheck`로 걸러 설명문을 버린다.
- API 키는 `--dart-define=GEMINI_API_KEY=...` 로만 주입. 헤더(`x-goog-api-key`)로 보내고 URL에 넣지 않는다.

## 작업 규약 (Claude Code)
- 세션 시작 시 docs/plan.md §0 "현재 상태"와 docs/decisions.md의 미결 항목을 먼저 확인.
- 파일 생성 직후 `flutter analyze` 통과 유지. 마일스톤 종료 시 `flutter test` 전체 통과 + docs/verification.md 갱신.
- 커밋 메시지: `M<n>: <요약>` (예: `M1: scaffold + region schema + seed json`).
