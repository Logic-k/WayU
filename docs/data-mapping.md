# Data Mapping — 기능 ← 공공데이터 1:1 표

> 심사 핵심("공공데이터가 기능의 엔진"). 모든 기능은 최소 1개의 공공데이터에 매핑되어야 하며, 매핑이 없는 기능은 backlog로 내린다.
> 상태: 🟢 실호출 확인 · 🟡 스펙 확인(mock) · ⚪ 미착수 · 🔴 매핑 불가

| # | 기능 | 사용 데이터(제공기관 / ID) | 필드 → 앱 필드 | 사용 시점 | 상태 |
|---|---|---|---|---|---|
| F1 | 지역·체크포인트 기본정보(국문) | 부산광역시_부산명소정보 / 15063481 `getAttractionKr` | MAIN_TITLE→names.ko, ADDR1→address, LAT/LNG→coord(앵커), ITEMCNTNTS→story.ko(요약), MAIN_IMG_THUMB→imageUrl | 빌드타임 시드 보강 + 온라인 갱신 | 🟡 |
| F2 | 간체 명칭·설명 | 부산명소정보 `getAttractionZhs` / TourAPI ChsService2 15101764 `searchKeyword2`·`detailCommon2` | title/overview→names.zh-Hans, story.zh-Hans | 시드 보강(오프라인 번들) | 🟡 |
| F3 | 번체 명칭·설명 | 부산명소정보 `getAttractionZht` / TourAPI **ChtService2 15101769** | →names.zh-Hant, story.zh-Hant (간체 자형 변환 금지) | 시드 보강 | 🟡 |
| F4 | 영문 명칭·설명 | 부산명소정보 `getAttractionEn` / TourAPI EngService2 15101753 | →names.en, story.en | 시드 보강 | 🟡 |
| F5 | 코스 플래너 — 관심사·연령 가중치 | 부산광역시_관광실태조사 **15056572** (`getVisitorStatInfo2`) | byAge→youthShare, bySpend→관심사 가중치 | 온디바이스 규칙 기반 (`assets/planner/visitor_stats.json` 번들) | 🟢 실호출·번들 |
| F6 | 혼잡 힌트(crowdHint) | 부산 빅데이터포털 유동인구(시간대별) | peak 시간대→crowdHint.peak, source | 시드에 정적 반영 + 플래너 회피 가중 | 🟡 **현재 값은 추정치** — 실태조사에 시간대별 혼잡도가 없다 |
| F7 | 코스 연결 교통 | 부산명소정보 `TRFC_INFO` | 버스 노선·주차 정보 | 시드 보강 (부산버스정보 API 불필요) | 🟢 |
| F8 | 오프라인 지도 | OpenStreetMap(Protomaps 추출, ODbL) — 공공데이터 아님, 보조 | 벡터 타일 2.0 MB | 항상 | 🟢 번들·실기 렌더 확인 |
| F9 | 무장애 정보(accessibility 보강) | TourAPI 무장애 KorWithService2 **15101897** | 경사·계단·휠체어→accessibility | 시드 보강 | 🟢 등재 확인 (자동 반영은 미구현) |
| F10 | 체크인 반경 산정 | (자체) + 골목 GPS 오차 실측 | gpsRadiusM + 정확도 가드 `min(75, 반경×2)` | M4 구현 | 🟢 |
| F11 | 스탬프 여권·완주 인증서 | F1~F4 (지점 목록·코스 구성) + 출처 표기 | checkpointIds→완주 판정, dataAttribution→인증서 이미지에 각인 | M6 구현 | 🟢 |
| **F12** | **문화관광해설 안내(내 언어로 해설 가능한지)** | **부산관광공사_문화관광해설사의 집 / 15112288** | 위도·경도→지도 마커, **중국어/영어안내가능여부→로케일별 해설 가능 표시**, 운영시간·휴무일→지역 화면, 운영기관명→출처 | 지역 화면·지도 (에셋 번들, 오프라인) | 🟢 **실데이터 번들·구현 완료** |

> 위 표는 **2026-08-17 최종 상태**다(M2 실호출 + M5/M6 구현 반영). 아래 절들은 검증 경과 기록이다.

## M2 실호출 검증 결과 (2026-08-17) — 상태 갱신

| # | 기능 | 상태 | 확보한 것 |
|---|---|---|---|
| F1 | 지역·체크포인트 국문 | 🟢 | 부산명소 UC_SEQ 255/365 + TourAPI Kor 2684712/1997221 |
| F2 | 간체 | 🟢 | `getAttractionZhs` + `ChsService2` 2949382/2000720 |
| F3 | 번체 | 🟢 | `getAttractionZht` + `ChtService2` 2762965/1999371 — **위험 해소** |
| F4 | 영문 | 🟢 | `getAttractionEn` + EngService2 |
| F5 | 플래너 가중치 | 🟢 | 관광실태조사 26곳에 **두 마을 모두 포함**. 흰여울=20대·요식유흥 / 감천=40대·유통 |
| F6 | crowdHint | 🟡 | 실태조사로 **연령·출발지·소비**는 확보. 단 **시간대별 혼잡도는 없음** → 유동인구 데이터 여전히 필요 |
| F7 | 교통 연결 | 🟢 | 부산명소 `TRFC_INFO`에 버스 노선·주차 정보 포함 (부산버스정보 API 불필요) |
| F9 | 무장애 | 🟢 | `KorWithService2`에 흰여울해안터널(2606221)·감천문화마을(1997221) 등재 |

**저작권 제약 (신규 발견)**: 감천은 `cpyrhtDivCd=Type3`(변경금지)이라 `overview` 요약이 **불가**. 흰여울은 Type1(변경 허용). 보강 도구는 이를 분기해야 한다.

## M1 시점 실제 연결 상태 (2026-08-17)
- 시드 JSON의 `dataSources`에 `busan-attraction:15063481`, `tourapi-kor:15101578`, `tourapi-chs:15101764`, `tourapi-cht:15101769`를 **선언**했고, 두 지역 모두 부산명소정보와 번체 서비스를 포함하는지 테스트로 강제한다(`region_seed_test.dart`).
- 다만 **실 API 호출은 아직 0건**이다. F1~F4의 4로케일 텍스트는 현재 수기 작성분이며, `sourceRefs.busanAttractionUcSeq`는 흰여울(`255`) 한 건만 채워져 있다.
- 앱 하단에 `dataAttribution` 문자열(4로케일)로 출처를 항상 노출한다.
- **M2의 첫 작업**: 키 발급 후 `getAttractionKr/Zhs/Zht` + `searchKeyword2`를 실호출해 위 표의 상태를 🟡 → 🟢으로 올리고, 응답 필드를 시드에 반영한다.

## 시드 보강 파이프라인 (M2 구현 완료)
`tool/enrich_seed.dart` — 개발기 전용, 앱에 포함되지 않음.

```bash
dart run tool/enrich_seed.dart --live
```

시드 JSON의 `sourceRefs`를 따라 4로케일을 조회하고 **차이만 출력한다. 자동으로 덮어쓰지 않는다** — 중문 문구는 원어민 검토가 필요하고, Type3 콘텐츠는 요약 자체가 금지이기 때문. 좌표 차이는 30 m 초과만 보고한다.

옵션: `--region <id>` 로 한 지역만, 옵션 없이 실행하면 저장된 픽스처(mock)로 돈다.

앱 런타임은 이 경로를 타지 않는다 — `RegionRepository`는 번들 에셋만 읽어 오프라인을 보장한다(규칙 6).

## 데이터 출처 표기(앱 내 About + pitch.md)
"본 앱은 부산광역시 부산명소정보, 한국관광공사 TourAPI(국문·중문간체·중문번체·영문), 부산 빅데이터포털, 부산버스정보를 활용합니다. 지도 © OpenStreetMap contributors · Protomaps."
