# WayU 실행 계획 (Master Plan)

작성 2026-08-17 · 마감 2026-09-09(D-23) · 이 문서가 세션 간 "현재 상태"의 단일 출처.

## §0 현재 상태 (2026-08-17 갱신)

| 항목 | 상태 |
|---|---|
| **M1** | ✅ 완료 (커밋 `49a0ccb`) — 스캐폴딩 + 4로케일 ARB + 지역 스키마 + 시드 + 스모크 UI |
| **M2** | ✅ 완료 (커밋 `8001004`) — 실API 8단계 검증 / 시드 좌표 9곳 공공데이터 승격 / API 클라이언트 |
| **M3** | ✅ 완료 (커밋 `d75f462`) — 오프라인 지도 렌더 (PMTiles 2.0 MB 번들) |
| **M4** | ✅ 완료 (커밋 `820d256`) — 체크인 판정·센서 폴백·권한 UX |
| **M5** | ✅ 완료 — AI 2계층 + **LLM 실측 완료**(RPM 15, 4로케일 통과) |
| **M6** | ✅ 완료 — 여권(hive_ce 영속화) + 완주 인증서(에셋 0개, PNG 캡처) + 로케일별 공유 프리셋(SNS SDK 0개). **"체크인 완료"가 실제로 저장되는 사실이 됐다** — 재시작 후에도 스탬프·언어 유지(실기 확인). B-09로 **코스 완주 인증서**까지 발급 |
| **M7** | ✅ **완료** — `docs/pitch.md`(A4 2장) + README + 문서 정합성 정리(시나리오 매트릭스·D-02/04/05/06/08/09/10 상태 확정·data-mapping 최신화) |
| 환경 | Flutter 3.41.5 stable / Dart 3.11.3 / Android SDK 36.1.0 / git 2.55 — `flutter doctor` 이슈 없음 |
| 인증키 | `.env`의 `DATA_GO_KR_KEY`(7개 데이터셋 동작 확인) + `GEMINI_API_KEY`(RPM 15 실측). 둘 다 gitignore됨 |
| 확정 결정 | D-01 = [A] 벡터 PMTiles(flutter_map 7.0.2) · **D-08 = 부산명소 앵커** · **D-09 = TourAPI 중문 표기** · **D-10 = sourceRefs 로케일별 맵** · org `kr.wayu` |
| **실기 검증** | ✅ **에뮬레이터 실행 + 결함 수정 완료 (2026-08-17)** — 4로케일 두부 0개 / 오프라인 벡터 지도 / 플래너·GPS·라이트 AR·QR 동작. 발견 결함 9건(R-01~R-09) **전부 수정** + 수정이 만든 카메라 동시점유 멈춤도 해결 → §4-b |
| 테스트 | analyze 0 issues / **385개 통과** (M5 291 → 실기수정 302 → M6 343 → B-09 347 → 부산관광공사 데이터 368 → 시티투어·페르소나 385) |
| 남은 미결 | **D-07(공고 원문)만 사람 대기.** D-01~D-06·D-08~D-10은 전부 🟢 확정 |
| 차단 이슈 | **없음.** ~~D-07 공고~~ 해소(8/18 원문) · ~~D-11 부산관광공사 데이터~~ 해소(문화관광해설사의 집 15112288 실연결) |
| **제출서류** | ✅ **hwpx 5종 생성 완료** (`python tool/submission/build.py` → `submission/`). 한글 Office 2024 COM으로 실제 열고 **PDF 전 쪽 육안 확인** — 신청서 1 / 동의서 1·1 / 서약서 1 / **기획서 11쪽**(표 12개 + 스크린샷 15장). 렌더로만 드러난 결함 3건 수정 → verification.md |
| 다음 행동 | **마감 2026-09-09 18:00 (D-22).** ① [사람] 개인정보 칸·서명·파일명(docs/submission.md §5 체크리스트) ② [사람] 현장 답사·중문 검수 ③ [선택] 실기 스크린샷 갱신(시티투어·페르소나 반영 화면) |
| 실기 필요 | 중저가·중화권 내수 단말 렌더/프레임률, 비GMS QR, 실제 GPS 오차 — 에뮬레이터로는 대체 불가 |

- Path A debug APK: **✅ 성공** (`flutter build apk --debug`, Gradle 379.5s, 경고: 일부 플러그인의 Java source/target 8 obsolete — 빌드 영향 없음). 즉 flutter_map 7.0.2 + vector_map_tiles 8.0.0 + vector_map_tiles_pmtiles 1.5.0 조합이 Flutter 3.41.5에서 컴파일됨.

## §1 불변 규칙 복창 (CLAUDE.md 9개)
1. **ZERO-COST** — 유료 SDK/API/에셋 금지, GPL 금지, 새 의존성은 cost-audit.md 선기록.
2. **AR 제약** — ARCore/ARKit/ar_flutter_plugin 금지. camera 프리뷰 + GPS 거리 + 방위각 오버레이 자체 구현만.
3. **타일 정책** — OSM 공식 타일서버 사전/대량 다운로드 금지. 합법 추출본(Geofabrik/Protomaps) PMTiles/MBTiles 에셋 번들.
4. **LLM 프라이버시** — 개인정보·정밀 위치이력 전송 금지, 익명화 조건값만.
5. **체크인 신뢰성** — GPS 단독 판정 금지, QR 경로 항상 동급 제공.
6. **오프라인 필수** — 비행기 모드에서 LLM 보강 제외 전 기능 동작 = P0.
7. **Live-State-Truth** — 버전/API 실확인, 불가 시 mock + `TODO(verify)`.
8. **Scope-Fence** — 명세 밖 기능은 backlog.md 제안만.
9. **마일스톤 커밋 + verification.md** — 7개 필수 시나리오 자체 반박 검증.

## §2 Known Unknowns 요약 (상세: docs/known-unknowns.md)
| # | 항목 | 결과 |
|---|---|---|
| ① | pmtiles 계열 플러그인 | 벡터 스택(vector_map_tiles 8.0.0)이 flutter_map **7.0.2** 고정. **D-01 = [A] 벡터 확정**, 실기 렌더까지 확인 |
| ② | hive_ce | 2.19.3 + hive_ce_flutter 2.3.4 (Apache/BSD) ✅ |
| ③ | ChtService ID | **15101769**, `ChtService2`, `searchKeyword2` 등, 1,000/일 ✅ (+ 부산명소정보 `getAttractionZht` 발견) |
| ④ | 무료 LLM 쿼터 | **실측 확정: RPM 15** (`gemini-3.5-flash-lite`, API가 429 본문에 명시). RPD는 RPM에 먼저 걸려 미측정 |
| ⑤ | 시드 좌표 검증 | 부산명소정보 LAT/LNG 앵커 → TourAPI mapx/mapy → 자동 bounds/거리 테스트 → 현장 답사 승격. 시드에 `coordSource` 필드 |

## §3 프롬프트(v4) 점검 결과
| 구분 | 발견 | 조치 |
|---|---|---|
| ✅ 타당 | OSM 타일 정책·FMTC GPL·hive_ce 교체·ChtService 존재·나침반 이중화 — 모두 재확인됨 | 그대로 채택 |
| ⚠️ 보완 | "flutter_map + PMTiles"를 단일 스택으로 가정했으나 **벡터/래스터에 따라 flutter_map 메이저가 갈림**(7 vs 8) | D-01로 명시, 권장 A(벡터·Protomaps 추출) |
| ⚠️ 보완 | 부산명소정보가 5개 언어(Kr/En/Ja/Zhs/Zht) 오퍼레이션 제공 — v4는 국문만 상정 | data-mapping F1~F4를 부산명소정보 1순위로 재배치(부산 데이터 활용도↑) |
| ⚠️ 보완 | TourAPI가 2025-05에 `*Service2`로 전환됨(오퍼레이션명 접미사 2) — v4 미반영 | data-sources/adapter에 v2 엔드포인트 사용 |
| ⚠️ 보완 | QR(mobile_scanner)의 ML Kit 의존이 규칙 2의 취지(비GMS 단말)와 맞닿음 — v4 미언급 | D-02 기본값+대안 문서화, M4 실기 확인 |
| ⚠️ 보완 | 폰트 번들 전략(용량 20~30MB vs 시스템 폰트) 미결 | D-03 |
| ⛔ 위험 | **공고(9/9 마감) 원문 미확인** — 검색된 인접 대회는 이미 종료(6/25, 5/6) | 사람 체크리스트 1순위 유지. 진행은 계속하되 M6/M7 산출물 형식은 공고 확인 후 확정 |
| ℹ️ 구조 | CLAUDE.md + 킥오프 2분할은 적절. 여기에 `docs/plan.md §0`를 세션 시작 시 읽도록 CLAUDE.md "작업 규약"에 추가함 | 완료 |

## §4 마일스톤 로드맵 (D-23 기준 제안)
| 마일스톤 | 기간(제안) | 완료 기준(요지) | 산출물 |
|---|---|---|---|
| M1 스캐폴딩+스키마+시드 | 8/18–8/19 | analyze/test/apk 통과, 4로케일 언어선택→지역·체크포인트 목록 표시(오프라인) | §5 |
| M2 데이터 레이어 | 8/20–8/21 | mock-first 어댑터 4종 + `data_source.dart` 1줄 토글, 실키로 searchKeyword2·getAttractionZht 1회 실호출 로그 | data-sources.md, enrich 도구 |
| M3 지도 | 8/22–8/23 | PMTiles 파이프라인 문서+에셋 번들, 비행기 모드 렌더, 체크포인트 마커/코스 폴리라인 | pmtiles-pipeline.md |
| M4 체크인 | 8/24–8/27 | 라이트 AR(camera+거리+방위각) + QR, 센서 null 폴백, 권한 거부 UX, 단위테스트 | checkin_logic/bearing 테스트 |
| M5 플래너 | 8/28–8/30 | 규칙 기반 완성 → Gemini 무료 실측 → JSON 강제·폴백 | rule_based_planner 테스트 |
| M6 여권·인증서·공유·ARB | 8/31–9/2 | 스탬프 여권(hive_ce), 인증서 이미지, 로케일별 공유 프리셋, ARB 4종 완성 | |
| M7 문서·피치 | 9/3–9/5 | pitch.md(A4 2장), 데모 영상 스토리보드 지원, verification 완결 | pitch.md |
| 버퍼 | 9/6–9/8 | 공고 요건 맞춤 수정, 제출 | — |

## §4-b 실기 검증 발견 결함 (2026-08-17, 자동 테스트 291개 전부 통과 상태에서 발견)

> 근거·자체반박: docs/verification.md「실기 검증 — 에뮬레이터 실제 실행」.
> 이들은 **명세 내부 결함**이므로 backlog(규칙 8)가 아니라 여기서 처리한다.
> 우선순위는 "출품 스크린샷·심사 데모에 그대로 노출되는가"로 정했다.

**상태: ✅ 9건 전부 수정 완료 (2026-08-17). analyze 0 / test 302개 / 에뮬레이터 재확인.**
상세·자체반박: docs/verification.md「실기 결함 수정 — R-01~R-09」.

| ID | 결함 | 조치 결과 |
|---|---|---|
| **R-01** | 지도 마커 라벨 겹침 — 판독 불가 | ✅ 기본 숨김 + 탭 선택 + 하단 전체이름 카드 |
| **R-02** | 지도 카메라가 마커에 fit되지 않음 | ✅ `CameraFit.coordinates` + 대칭 padding. **단 아래 여백은 부분 개선**(주1) |
| **R-03** | QR 시트가 프리뷰 준비 전 빈 흰 화면 | ✅ `placeholderBuilder`에 스피너 + 안내 |
| **R-04** | QR 프리뷰 fit·조준 가이드 없음 | ✅ `scanWindow` + 동일 사각형 조준 프레임 |
| **R-05** | AR 카메라 프리뷰 미연결 + 문구 겹침 | ✅ `LiveCameraPreview` 신규 연결, 안내를 상단으로 |
| **R-06** | `llmEnabledProvider` 미사용 | ✅ 설명문 부재 이유를 구분 표시(규칙 7) |
| **R-07** | `android:label="wayu"` | ✅ `WayU` |
| **R-08** | 기본 Flutter 아이콘 | ✅ 자체 아이콘 5종(`tool/make_launcher_icon.py`) |
| **R-09** | 0 m에서도 방위 화살표 | ✅ 화살표 대신 "도착했습니다" 배지 |

**수정이 만든 회귀 1건도 함께 잡았다** — R-05로 AR 프리뷰가 카메라를 잡게 되자
**AR과 QR 스캐너가 카메라를 동시에 열어 앱이 통째로 멈췄다.** 스캐너가 뜰 때 프리뷰가
카메라를 양보하고(+재획득 3회 재시도) 위젯 테스트로 배선을 고정했다. 상세: verification.md.

> **주1** R-02는 "빈 바다를 없앴다"가 아니다. 흰여울 지점들이 가로로 더 넓게 퍼져 있어
> 세로 화면에서는 폭이 제약이 되고, 남는 아래 여백은 기하학적으로 불가피하다.
> 테스트는 `모든 지점이 visibleBounds 안` + `max(usedLat,usedLng) > 0.5`로만 단정한다.

**~~남은 문구 문제~~ → M6에서 해소**: "체크인 완료"는 이제 실제로 저장된다. 화면이 아래에
"스탬프를 획득했습니다 / 이미 획득한 스탬프입니다 / 저장하지 못했습니다"를 구분해 말한다.

## §5 M1 상세 실행 계획 (✅ 완료 — 착수 당시 계획 원문을 이력으로 보존)

### 5.1 생성 파일 목록
```
E:\Project_WayU\
├─ pubspec.yaml                        # D-01 결정에 따른 deps, assets/regions, fonts(주석 TODO)
├─ analysis_options.yaml               # flutter_lints + 추가 strict 규칙
├─ l10n.yaml                           # arb-dir lib/l10n, output AppLocalizations
├─ .gitignore
├─ android/…                           # flutter create 산출(minSdk 24, 권한은 M4에서)
├─ lib/
│  ├─ main.dart                        # ProviderScope + WayUApp
│  ├─ app.dart                         # MaterialApp: supportedLocales 4종, delegates, 라우팅
│  ├─ core/locale/app_locale.dart      # enum AppLocale{ko,zhHans,zhHant,en} ↔ Locale(scriptCode) 매핑
│  ├─ core/locale/localized_text.dart  # LocalizedText{ko,zhHans,zhHant,en} + resolve(locale) 폴백(요청→en→ko)
│  ├─ domain/models/region.dart        # Region, RegionBounds, Checkpoint, Coord, CheckinSpec, Accessibility, CrowdHint, Course
│  ├─ domain/models/schema_version.dart# kSchemaVersion = 2
│  ├─ data/regions/region_validator.dart # 4키 필수/ID 유일/bounds/코스 참조/qrPayload 형식/반경 범위
│  ├─ data/regions/region_repository.dart# rootBundle에서 assets/regions/*.json 로드+검증
│  ├─ data/regions/region_providers.dart # Riverpod: regionsProvider, selectedLocaleProvider
│  ├─ features/language/language_select_screen.dart
│  ├─ features/regions/region_list_screen.dart   # 지역→체크포인트 목록(로케일 반영, 스모크 UI)
│  └─ l10n/app_ko.arb, app_zh.arb(zh-Hans), app_zh_Hant.arb, app_en.arb  # M1은 최소 키(앱명·언어명·지역명 라벨)
├─ assets/regions/huinnyeoul.json      # 흰여울 8~10 checkpoint + 코스 3
├─ assets/regions/gamcheon.json        # 감천 10~12 checkpoint + 코스 3
├─ schemas/region.schema.json          # JSON Schema(draft-07) — 문서·외부 검증용
├─ docs/schema.md                      # schemaVersion 2 필드 정의·예시
├─ test/core/app_locale_test.dart
├─ test/core/localized_text_test.dart
├─ test/domain/region_model_test.dart  # fromJson/toJson 라운드트립
├─ test/data/region_seed_test.dart     # 두 시드 파일 실로드→validator 전항목 통과, 좌표 bounds/거리 정합
└─ test/data/region_repository_test.dart
```

### 5.2 단계 순서 (각 단계 종료 시 `flutter analyze` 0 issues 유지)
1. `flutter create --org kr.wayu --project-name wayu --platforms android --empty .` (기존 CLAUDE.md/docs 보존)
2. pubspec(D-01 반영)·analysis_options·l10n.yaml·ARB 4종 최소키 → `flutter pub get` → `flutter gen-l10n` → analyze
3. `core/locale` + 테스트 2종 → `flutter test`
4. `domain/models` + validator + 라운드트립 테스트
5. 시드 JSON 2종 + `schemas/region.schema.json` + `docs/schema.md` + seed 테스트 (좌표는 `coordSource: "estimate"` + `TODO(verify)`)
6. RegionRepository + Riverpod providers + 테스트
7. 스모크 UI(언어 선택 → 지역/체크포인트 목록) → `flutter build apk --debug` → 실기 또는 에뮬레이터 비행기 모드 확인
8. docs/verification.md M1 절 기록, cost-audit 갱신, `git commit -m "M1: scaffold + region schema + seed json"`

### 5.3 성공 기준 (전부 충족 시 M1 종료)
- [ ] `flutter analyze` 0 issues, `flutter test` 전체 통과, `flutter build apk --debug` 성공
- [ ] 두 시드 파일이 validator 전 규칙 통과: names/story/qrLocationHint 4키 비어있지 않음, id 유일, 좌표 bounds 내, 코스 참조 유효, `qrPayload` = `wayu:v1:<regionId>:<checkpointId>` 유일, gpsRadiusM 15~150
- [ ] 흰여울 8~10 / 감천 10~12 체크포인트, 각 지역 코스 ≥3(essential/full/easy)
- [ ] 언어 선택 4종(ko/zh-Hans/zh-Hant/en) → 목록 텍스트가 로케일별로 바뀜, `Locale('zh', scriptCode: 'Hant')` 정상 매핑
- [ ] 네트워크 없이(에뮬레이터 비행기 모드) 앱 기동·목록 표시
- [ ] verification.md M1 절: "간체·번체 렌더링(시스템 폰트)" 스크린샷 또는 실기 확인 기록, 반박 시도 1건 이상

### 5.4 시드 체크포인트 후보 (전부 `TODO(verify)`; 답사·API로 승격)
**흰여울문화마을 (regionId `huinnyeoul`, 영도구 영선동4가)** — 북→남 동선
hy-01 흰여울문화마을 입구·안내소 / hy-02 피아노계단 / hy-03 맏머리계단·전망 포인트 / hy-04 영화 〈변호인〉 촬영지 / hy-05 흰여울점빵(마을기업) / hy-06 무지개계단 / hy-07 흰여울해안터널 / hy-08 절영해안산책로(파도 전망) / hy-09 이송도전망대 / (hy-10 남단 출구·75광장 방향, 선택)
코스: essential(60분, 6곳) · full(90분, 전부) · easy(45분, 계단 최소 4곳)

**감천문화마을 (regionId `gamcheon`, 사하구 감천동)** — 공식 스탬프 지도 동선 참조
gc-01 안내센터(스탬프 지도) / gc-02 하늘마루 전망대 / gc-03 어린왕자와 사막여우 포토존 / gc-04 작은박물관 / gc-05 감내어울터 / gc-06 빛의 집 / gc-07 평화의 집 / gc-08 북카페·감내카페 / gc-09 별보러가는 계단(148계단) / gc-10 등대 포토존 / gc-11 감천 어울마당 / gc-12 감정초 앞 입구(버스 연결점)
코스: stamp-classic(90분) · short(60분) · accessible(40분, 급경사·계단 회피)

### 5.5 M1에서 하지 않는 것(Scope-Fence)
지도 렌더(M3), 위치/카메라 권한(M4), 실API 호출(M2), 폰트 번들(D-03/M6), 여권 저장(M6). 단, 스키마는 이들 필드를 모두 포함해 이후 마일스톤에서 스키마 변경이 없도록 한다.

## §6 승인 결과 (2026-08-17 "그대로 다 진행" 승인)
1. **D-01 지도 스택**: ✅ [A] 벡터 확정 — flutter_map 7.0.2 + vector_map_tiles 8.0.0 + vector_map_tiles_pmtiles 1.5.0 + pmtiles 1.3.0
2. **시드 후보(5.4)**: ✅ 그대로 채택 — 흰여울 10곳(hy-01~10), 감천 12곳(gc-01~12)
3. **D-03 폰트**: ✅ M1은 시스템 폰트 + `fontFamilyFallback`으로 진행, 번들 여부는 M6 전 재검토
4. **org**: ✅ `kr.wayu` — Android applicationId/namespace는 `kr.wayu.wayu`로 생성됨

### M1 실제 산출물 (5.1 계획 대비)
계획대로 생성 + 아래가 추가됨:
- `lib/features/regions/checkpoint_list_screen.dart` (코스·체크포인트 상세 — 스모크 UI 분리)
- `test/support/region_fixtures.dart` (검증 테스트용 픽스처)
- `test/data/region_validator_test.dart` (22개 — 규칙별 반박 테스트)
- `test/features/language_flow_test.dart` (8개 — 4로케일 전환 위젯 테스트)
- `docs/schema.md`, `schemas/region.schema.json`

## §6-A 다음 승인이 필요한 지점 (M2 진행 중 결정)
- data.go.kr 키 발급 여부에 따라 M2를 **mock만으로 완결**할지, **실호출 검증까지** 갈지 갈림 (키 없으면 mock으로 진행 후 키 확보 시 재검증)
- 흰여울·감천이 TourAPI `searchKeyword2`에 등재되어 있지 않을 경우: 부산명소정보 단독 매핑으로 축소할지, 인근 콘텐츠로 대체할지

## §7 사람이 할 일 체크리스트 (2026-08-17 갱신 — 코드는 M1~M7 완료)

### 🔴 차단 — 이것부터
- [ ] **bto.or.kr 공고 원문 확인** — 자격 / 배점 / **제출물 형식** / 필수 데이터 / 마감.
      8/17 웹 검색으로 찾지 못했다. 검색된 인접 대회는 이미 종료(4/29~6/25, 3/30~5/6).
      **제출물이 서류인지 영상인지 앱인지에 따라 남은 작업이 달라진다.** → D-07

### 🟠 출품물 품질에 직접 영향
- [ ] **현장 답사** — 좌표 13곳을 추정치에서 실측치로. 기록지: `docs/field-survey.md`
      (흰여울 5곳 / 감천 8곳. **GPS 정확도 실측이 가장 중요**하다 — 반경이 전부 추정이다)
- [ ] **중문 원어민 검수** — 간체·번체 전체. 넘길 것: `lib/l10n/app_zh.arb`,
      `lib/l10n/app_zh_Hant.arb`, `assets/regions/*.json`의 `names`·`story`·`qrLocationHint`
- [ ] **실기(중저가 Android) 확인** — 벡터 지도 프레임률 / 카메라 프리뷰 지연 /
      **비GMS 단말 QR**(D-02 미확인) / 비행기 모드 P0 조건. 답사와 같은 방문에서 하면 된다

### 🟡 데모·제출 준비
- [ ] 데모 영상 스토리보드 60~90초 — 언어 선택 4로케일 장면 필수.
      **인증서 화면을 찍으려면 코스 하나(예: 흰여울 평탄 4곳)를 실제로 완주해야 한다**
- [ ] 병행 출품 검토: 한국관광공사 「2026 한국관광 데이터랩 활용 경진대회」

### ✅ 완료된 것 (참고)
- [x] data.go.kr 활용신청 7종 — 전부 실호출 확인
- [x] Google AI Studio 키 — RPM 15 실측 완료
- [x] go-pmtiles CLI — 타일 추출·번들 완료 (2.0 MB)
- [x] ~~Noto 폰트 다운로드~~ → **불필요.** D-03이 [B] 시스템 폰트로 확정(실기 두부 0개)
