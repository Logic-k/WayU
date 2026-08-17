# Known Unknowns — 검증 대장

> 규칙 7(Live-State-Truth) 이행 기록. 각 항목은 "확인일 / 방법 / 결과 / 남은 불확실성"을 남긴다.
> 상태: ✅ 확인 · ⚠️ 부분 확인 · ❓ 미확인 · ⛔ 차단 이슈

## 킥오프 필수 5항목 (2026-08-17 실검증)

### ① pmtiles 계열 flutter_map 플러그인 — ⚠️ 부분 확인 (스택 분기 발견)
| 패키지 | 최신 | 게시 | 라이선스 | 핵심 제약 |
|---|---|---|---|---|
| `flutter_map` | 8.3.1 | 47일 전 | BSD-3 | 최신 안정판 |
| `flutter_map` | 7.0.2 | ~2년 전 | BSD-3 | 벡터 스택이 요구 |
| `pmtiles` (dart) | 2.2.0 (해소 시 1.3.0) | 48일 전 | BSD-2 | 로컬 파일/HTTP 아카이브 읽기. Flutter 에셋 직접 읽기 불가 → 앱 문서폴더로 복사 후 open |
| `flutter_map_pmtiles` (래스터) | 1.0.5 | 18개월 전 | MIT | `flutter_map >=6 <9`, `pmtiles ^1.2` → flutter_map 8.3.1과 호환 |
| `flutter_map_mbtiles` (래스터) | 1.0.4 | 18개월 전 | MIT | `flutter_map >=6 <9`, sqlite3. "에셋 불가, 파일시스템 필요" |
| `vector_map_tiles` (벡터) | 8.0.0 안정 / 9.0.0-beta.11(24일 전) / 10.0.0-beta.2 | 24개월 전 | BSD-3 | **`flutter_map ^7.0.2` 고정** |
| `vector_map_tiles_pmtiles` (벡터) | 1.5.0 | 22개월 전 | MIT | `vector_map_tiles ^8.0.0`, `pmtiles ^1.2` → flutter_map 7.x에 묶임. Protomaps 테마 v3/v4 내장(CC0) |

**해소 스파이크(스크래치패드, Flutter 3.41.5)**
- Path A(벡터): `flutter_map 7.0.2 + vector_map_tiles 8.0.0 + vector_map_tiles_pmtiles 1.5.0 + pmtiles 1.3.0` → `pub get` ✅, 최소 지도 코드(`FlutterMap` + `VectorTileLayer` + `PmTilesVectorTileProvider.fromSource` + `ProtomapsThemes.lightV4()`) `flutter analyze` ✅, `flutter build apk --debug` ✅ (Gradle 379.5s, Java 8 obsolete 경고만)
- Path B(래스터): `flutter_map 8.3.1 + flutter_map_pmtiles 1.0.5 + pmtiles 1.3.0` → `pub get` ✅
- 공통 패키지(둘 다 동일 해소): riverpod 3.3.2, hive_ce 2.19.3, hive_ce_flutter 2.3.4, geolocator 14.0.2, flutter_compass 0.8.1, sensors_plus 7.1.0, camera 0.11.4, mobile_scanner 7.4.0, share_plus 12.0.2, latlong2 0.9.1, path_provider 2.1.6, intl 0.20.2

**남은 불확실성**: 실기(중저가 Android)에서 벡터 렌더 성능; Protomaps v4 테마의 라벨 언어 전환(`name:zh-Hant` 등) 방법 → M3에서 검증. 결정은 docs/decisions.md D-01.

### ② hive_ce 최신 버전 — ✅
- `hive_ce` **2.19.3** (6개월 전, Apache-2.0/BSD-3, verified publisher iodesignteam.com, min Dart 3.4)
- `hive_ce_flutter` **2.3.4** (7개월 전, `hive_ce ^2.16.0`)
- 원본 `hive` 사용 금지 유지.

### ③ 번체 ChtService의 data.go.kr 서비스 ID — ✅
- **15101769** 「한국관광공사_중문 번체 관광정보서비스_GW」, 엔드포인트 `http://apis.data.go.kr/B551011/ChtService2`
- 2025-05-12 공지: 10개 서비스 모두 `*Service1 → *Service2` (구 URL 90일 후 중지). 오퍼레이션 접미사 2: `searchKeyword2`, `areaBasedList2`, `detailCommon2`, `locationBasedList2` 등
- 개발계정 1,000건/일, 무료, 이용허락범위 제한 없음, 최종 갱신 2026-02-26
- 함께 확인된 ID: 국문 15101578(KorService2) / 영문 15101753 / 일문 15101760 / 간체 15101764(ChsService2) / 불어 15101808 / 독어 15101805 / 서어 15101811 / 노어 15101831 / 무장애 15101897(KorWithService2)
- ❓ 흰여울·감천 등재 여부 → M2에서 `searchKeyword2?keyword=...` 실호출 (키 발급 필요: 체크리스트)

### ③-b 부산명소정보(15063481) — ✅ (보너스 발견)
- 엔드포인트 `https://apis.data.go.kr/6260000/AttractionService/` + `getAttractionKr / getAttractionEn / getAttractionJa / getAttractionZhs / getAttractionZht`
- 파라미터 `ServiceKey, pageNo, numOfRows, resultType=json, UC_SEQ(옵션)` / 응답 `MAIN_TITLE, TITLE, SUBTITLE, ADDR1, LAT, LNG, GUGUN_NM, ITEMCNTNTS, MAIN_IMG_NORMAL, MAIN_IMG_THUMB`
- 개발계정 10,000/일, 이용허락 제한 없음, 최종 갱신 2025-05-26
- 의미: **부산 자체 데이터로 4로케일 중 3개(ko/zh-Hans/zh-Hant)+en 텍스트·좌표 확보 가능** → 데이터 매핑의 1순위 엔진.

### ④ 무료 LLM 쿼터 — ✅ **실측 확정** (2026-08-17, 실제 키로 호출)

**모델 선택이 문서만으로는 틀렸다.** 처음 고른 `gemini-2.5-flash-lite`는
`404 ... no longer available to new users`를 돌려줬다. 키로 직접 쳐서 확인한 결과:

| 모델 | 결과 |
|---|---|
| `gemini-3.5-flash-lite` | ✅ 동작 — **채택** (버전 고정) |
| `gemini-3.1-flash-lite` | ✅ 동작 |
| `gemini-flash-lite-latest` | ✅ 동작 (알리아스 — 재현성 때문에 미채택) |
| `gemini-2.5-flash-lite` | ❌ 404, 신규 사용자 차단 |
| `gemini-2.5-flash`, `gemini-3.7-flash` | ⚠️ HTTP 200이지만 **본문이 빈다** — 사고(thinking) 토큰이 `maxOutputTokens`를 다 소모해 `finishReason=MAX_TOKENS`. 짧은 문장 용도에는 lite 계열이 맞다 |

**쿼터 (API가 429 본문에 직접 알려준 값)**

```
quotaId    : GenerateRequestsPerMinutePerProjectPerModel-FreeTier
quotaValue : 15          → RPM = 15
retryDelay : 17s
quotaMetric: generativelanguage.googleapis.com/generate_content_free_tier_requests
```

연속 호출 실측: **~22초에 17회 성공 후 429**. 슬라이딩 윈도우라 공표값 15를 살짝 넘겨 통과한다.
RPD는 RPM에 먼저 걸려 측정하지 못했다 — 2차 출처들의 1,000~1,500 주장은 **여전히 미확인**이다.
다만 우리 사용 패턴(코스 생성 시 1회)에서 RPM 15는 넉넉하다.

**응답 품질 실측 (4로케일 각 1회, 평균 1.4초)**

| 로케일 | 언어검사 | 비고 |
|---|---|---|
| ko | ✅ | "영도 흰여울문화마을 골목을 걷는 이 코스는…" |
| zh-Hans | ✅ | `文艺气息`, `拍下美照` — 간체 어휘 |
| zh-Hant | ✅ | **`健行路線`, `無敵海景`, `愜意`** — 대만 어휘. 간체 자형 변환이 아니다 |
| en | ✅ | 자연스러운 영문 |

→ 번체 지시가 실제로 지켜진다는 것을 확인했다. 제품의 핵심 주장(간체≠번체)이
데이터·UI·LLM 세 층에서 모두 성립한다.

**약관**: 무료 티어 입출력은 Google 제품 개선에 사용될 수 있다 → 규칙 4(익명 값만 전송) 유지.

### ⑤ 시드 좌표 검증 방법 — ✅ (방법 확정, 실행은 M1~M2)
1. **1차 앵커**: 부산명소정보 `getAttractionKr`의 `LAT/LNG` (흰여울문화마을·감천문화마을 항목) → 각 지역 `bounds` 중심 검증
2. **2차 앵커**: TourAPI `searchKeyword2` → `mapx/mapy` (KorService2; 좌표계 WGS84)
3. **3차**: OSM 데이터(Protomaps 추출본 안의 POI 이름/좌표; 라이선스 ODbL, 앱 내 표시만) — Nominatim/Overpass 대량 호출 금지(사용정책)
4. **자동 테스트(M1)**: 모든 checkpoint 좌표가 region.bounds 안 / 인접 체크포인트 간 거리 5~400 m / 코스 총거리 = durationMin과 정합(도보 3 km/h ± 여유)
5. **현장 답사(사람)**: 흰여울 8곳 실측 → seed 좌표 교체, `// TODO(verify)` 제거. 감천은 공식 스탬프 지도 동선 기준 + 답사 가능 시 교체
- 시드 JSON의 초기 좌표는 **추정치**로 `"coordSource": "estimate"` 필드로 표기, 검증 후 `"survey"|"busan-attraction-api"|"tourapi"`로 승격.

## 기타 검증 항목

| 항목 | 상태 | 내용 |
|---|---|---|
| 공모전 공고(9/9 마감) | ⛔ **미확인** | 웹 검색으로 「부산관광공사 2026 공공데이터·AI 활용 아이디어 공모전(9/9)」을 찾지 못함. 검색된 인접 대회: 「2026 부산광역시 공공데이터·AI 활용 창업경진대회」(4/29~6/25 종료, 부산관광공사 사장상 별도), 「2026 관광데이터 활용 공모전(웹·앱)」(3/30~5/6 종료). **bto.or.kr 원문 확인이 최우선** — 자격/배점/제출물/필수데이터에 따라 M6·M7 우선순위 조정 |
| OSM 타일 정책 | ✅ | tile.openstreetmap.org 사전/대량 다운로드 금지 → 사용 안 함 |
| Protomaps 추출 | ✅ | `pmtiles extract https://build.protomaps.com/<YYYYMMDD>.pmtiles out.pmtiles --bbox=minLon,minLat,maxLon,maxLat` (일일 플래닛 빌드, BSD/ODbL, 무료 다운로드). 테마 CC0. 라벨 다국어(`name:*`) 포함 |
| flutter_map_tile_caching | ✅ 제외 | GPL-3 |
| flutter_compass | ⚠️ | 0.8.1(21개월 전), 정체. Android 센서 없으면 `null` → sensors_plus 7.1.0 magnetometer 폴백 필수 |
| mobile_scanner GMS 의존 | ⚠️ 부분 확인 | **2026-08-17 에뮬레이터 실행**: 카메라 오픈 성공(logcat `Opened CameraId-1 in 353ms`) → 프리뷰 표시 → bundled ML Kit 경로가 실제로 동작. **단 에뮬레이터 이미지에는 Play Services가 있으므로 비GMS 단말 검증은 아니다** → B-03(zxing2) 유지. 부수 발견: 프리뷰 표시까지 빈 화면이 길다(R-03) |
| Noto Sans KR/SC/TC | ✅ **불필요로 확정** | **2026-08-17 에뮬레이터 실행**: ko/zh-Hans/zh-Hant/en 4로케일 전부 **두부(tofu) 0개**로 렌더(스크린샷 01~05). 20~30 MB 번들 회피 → D-03 = [B]. **조건**: 검증 단말(Android 16 Pixel 이미지)에는 Noto CJK 3종이 내장돼 있다. 중화권 내수 단말에서 두부가 확인되면 **해당 스크립트 1종만** 서브셋 번들 |
| 실기 렌더(에뮬레이터) | ⚠️ 부분 확인 | 벡터 지도·CJK·플래너·GPS 판정·방위 전부 에뮬레이터에서 동작 확인. **프레임률과 프리뷰 지연 폭은 에뮬레이터 특성이 섞여 중저가 실기 확인 필요**. 상세: docs/verification.md「실기 검증」 |
| Flutter 환경 | ✅ | Flutter 3.41.5 stable / Dart 3.11.3 / Android SDK 36.1.0 / `flutter doctor` 이슈 없음 / git 2.55 |
