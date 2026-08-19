# Cost & License Audit (규칙 1 ZERO-COST)

> 새 의존성·데이터·서비스는 **추가 전** 여기에 행을 만든다. 라이선스는 pub cache의 LICENSE 원문 1~2행을 확인해 기록(2026-08-17).
> 허용: MIT / BSD / Apache-2.0 / OFL / CC0 / ODbL(데이터, 저작자표시). 금지: GPL/AGPL/LGPL(정적 링크), 유료·카드 필수 서비스.

## 1. Flutter 패키지 (해소 버전 = 스크래치패드 spike, Flutter 3.41.5)

| 패키지 | 버전 | 라이선스(원문 확인) | 용도 | 비용 | 비고 |
|---|---|---|---|---|---|
| flutter_riverpod / riverpod | 3.3.2 | MIT (Remi Rousselet) | 상태관리 | 0 | |
| hive_ce | 2.19.3 | BSD-3 (Aaron DeLory 2025) + Apache-2.0 | 로컬 DB(여권·설정) | 0 | 원본 hive 금지 |
| hive_ce_flutter | 2.3.4 | BSD-3/Apache-2.0 | Flutter 초기화 | 0 | |
| geolocator | 14.0.2 | MIT (Baseflow) | 위치 | 0 | |
| flutter_compass | 0.8.1 | MIT (Hemanth Raj) | 방위각 1차 | 0 | 21개월 미갱신, Android null 가능 |
| sensors_plus | 7.1.0 | BSD-3 (Chromium Authors) | magnetometer 폴백 | 0 | |
| camera | 0.11.4 | BSD-3 (Flutter Authors) | 라이트 AR 프리뷰 | 0 | |
| mobile_scanner | 7.4.0 | BSD-3 (Julian Steenbakker) | QR | 0 | bundled ML Kit(무료, Google ML Kit 약관) — D-02 |
| share_plus | 12.0.2 | BSD-3 (Flutter project authors) | 시스템 공유 시트 | 0 | 개별 SNS SDK 금지 |
| latlong2 | 0.9.1 | Apache-2.0 (Michael Mitterer) | 좌표/거리 | 0 | |
| path_provider | 2.1.6 | BSD-3 | PMTiles 에셋 복사 경로 | 0 | |
| intl / flutter_localizations | 0.20.2 / SDK | BSD-3 | i18n | 0 | |
| flutter_map | **7.0.2 (D-01 A 확정)** | BSD-3 | 지도 | 0 | pubspec에 반영됨 |
| vector_map_tiles | 8.0.0 | BSD-3 (David Green) | 벡터 렌더 (A) | 0 | flutter_map ^7.0.2 |
| vector_map_tiles_pmtiles | 1.5.0 | MIT (Joscha Eckert) | PMTiles 벡터 프로바이더 (A) | 0 | Protomaps 테마 CC0 내장 |
| vector_tile_renderer / vector_tile | 5.2.1 / 2.0.1 | BSD-3 / MIT | (A 전이) | 0 | |
| pmtiles | 1.3.0 | BSD-2 (Andrew Brampton) | PMTiles 읽기 | 0 | |
| flutter_map_pmtiles | 1.0.5 | MIT (Joscha Eckert) | 래스터 프로바이더 (B) | 0 | |
| flutter_lints | 6.0.0 | BSD-3 | dev | 0 | |

**금지·제외 목록**: flutter_map_tile_caching(GPL-3), ar_flutter_plugin·arcore_flutter_plugin(규칙 2), google_maps_flutter(GMS·빌링 계정), 원본 hive(미유지보수), 유료 지도 SDK 전부.

## 1-b. 콘텐츠 저작권 제약 (2026-08-17 실측 — 중요)

TourAPI는 콘텐츠마다 `cpyrhtDivCd`를 준다. **Type3 = 제1유형 + 변경금지**로, 원문의 요약·재편집이 **금지**된다.

| 대상 | 로케일 | cpyrhtDivCd | 요약 가능? |
|---|---|---|---|
| 흰여울문화마을 (2684712 / 2949382 / 2762965) | ko / zh-Hans | **Type1** | ✅ 가능 |
| 흰여울문화마을 | zh-Hant | 없음 | ❌ (보수적으로 금지) |
| 영도 흰여울해안터널 (2606221 / 3002801 / 3006197) | zh-Hans | **Type3** | ❌ |
| 부산 감천문화마을 (1997221 / 2000720 / 1999371) | ko / zh-Hans / zh-Hant | **Type3** | ❌ |
| 감천문화마을 어린왕자 전시관 (4039289 / 4039465) | ko / zh-Hans | **Type3** | ❌ |
| 감천문화마을기념품숍 (3110783 / 4015617 / 4016434) | ko / zh-Hans / zh-Hant | **Type3** | ❌ |

**구현 규칙**
- `SourceRefs.allowsSummaryFor(locale)`가 `false`면 API 원문을 손대지 않는다. 저작권 값이 **없으면 보수적으로 금지**로 취급한다(모르면 손대지 않는다).
- 현재 시드의 `story`는 **전부 자체 작성 문구**다. API `overview`를 붙여넣거나 요약한 것이 아니므로 Type3 제약과 무관하다.
- `tool/enrich_seed.dart`가 Type3 콘텐츠에 `⛔` 표시를 내므로, 보강 작업에서 실수로 요약하지 않는다.
- 부산명소정보(6260000)는 `cpyrhtDivCd`를 제공하지 않고 "이용허락범위 제한 없음"이다.

## 2. 데이터·에셋

| 항목 | 라이선스/조건 | 비용 | 비고 |
|---|---|---|---|
| Protomaps 일일 플래닛 빌드 추출본(.pmtiles) — **번들 완료 2.0 MB** | ODbL(OSM) — 앱 내 저작자표시 "© OpenStreetMap contributors · Protomaps" 필수 (`MapScreen`에 상시 노출, 테스트로 강제) | 0 | `pmtiles extract`로 원격 Range 요청, **OSM 타일서버 미접촉**. 절차: docs/pmtiles-pipeline.md |
| go-pmtiles CLI 1.31.2 (개발기) | BSD-3 | 0 | 앱에 포함되지 않음 |
| Protomaps basemap 테마 | CC0 | 0 | vector_map_tiles_pmtiles 내장 |
| Noto Sans KR / SC / TC | SIL OFL 1.1 | 0 | **D-03 = [B] 시스템 폰트로 확정 → 번들하지 않는다**(실기 두부 0개). 중화권 내수 단말에서 두부 확인 시 해당 스크립트 1종만 서브셋 |
| 스탬프/AR 오버레이 이미지 | **에셋 없음** | 0 | M6 인증서·도장 문양을 **Flutter 도형으로만** 그린다(`certificate_view.dart`). 유료 스톡·폰트 파일 불필요 |
| 런처 아이콘 mipmap 5종 | 자체 제작(PIL 생성 스크립트 `tool/make_launcher_icon.py`) | 0 | 도형만 사용 — 폰트·스톡 미사용. 재현 가능 |
| 공공데이터(아래 3절) | 이용허락범위 제한 없음 | 0 | 출처 표기 |

## 3. 외부 서비스 / API

| 서비스 | 무료 조건 | 한도 | 카드 | 비고 |
|---|---|---|---|---|
| **data.go.kr 부산관광공사_문화관광해설사의 집 15112288** | **무료, 이용허락범위 제한 없음** | 파일데이터(로그인 없이 CSV 다운로드) | 불요 | **제공기관 = 부산관광공사.** 공모전 자격 요건 충족 데이터. 연 1회 갱신이라 번들 |
| **data.go.kr 부산관광공사_시티투어 노선안내·이용안내 15139527·15139526** | **무료, 공공저작물 제1유형(출처표시)** | 파일데이터(XLSX·CSV) | 불요 | **제공기관 = 부산관광공사**(시티투어팀). 두 대상 지역이 실제 정류장이라 코스 시간 예산의 근거가 된다 |
| **data.go.kr 부산관광공사_관광객 페르소나 분석 15152102** | **무료, 이용허락범위 제한 없음** | 파일데이터(PDF 120쪽) | 불요 | **제공기관 = 부산관광공사**(마케팅전략팀). 유형별 대중교통 이용률이 플래너 가중치의 근거 |
| data.go.kr 부산명소정보 15063481 | 무료, 제한 없음 | 개발 10,000/일 | 불요 | Kr/En/Ja/Zhs/Zht |
| data.go.kr TourAPI KorService2 15101578 | 무료 | 개발 1,000/일 | 불요 | |
| data.go.kr TourAPI ChsService2 15101764 | 무료 | 개발 1,000/일 | 불요 | |
| data.go.kr TourAPI ChtService2 15101769 | 무료 | 개발 1,000/일 | 불요 | |
| 부산 빅데이터포털 유동인구 / 관광실태조사 / 버스정보 | 파일·API 확인 M2 | — | 불요 | TODO(verify) |
| Gemini API 무료 티어(AI Studio) | 무료, 학습 활용 가능(약관) | **RPM 15 실측 확정** (`gemini-3.5-flash-lite`, API가 429 본문에 quotaValue=15로 명시). RPD는 RPM에 먼저 걸려 미측정 | 불요 | 규칙 4 준수. 키는 `--dart-define`만 |
| Groq / OpenRouter free / Cerebras (대안) | 무료 티어 | 미실측 | 불요 | M5 |

## 4. 도구(개발기, 앱에 미포함)
| 도구 | 라이선스 | 용도 |
|---|---|---|
| go-pmtiles CLI | BSD-3 | extract/convert |
| QGIS (B 경로만) | GPL-2+ | 데스크톱 렌더 — 산출 데이터만 사용, 앱 링크 없음 |
| Google AI Studio | 무료 | 쿼터 실측 |
| Pillow (Python) | MIT-CMU | 런처 아이콘 생성 · 제출서류 스크린샷 축소. **앱에 포함되지 않음** |
| 한글 Office 2024 (사용자 PC 기설치) | 사용자 보유 라이선스 | 제출 hwpx **실제 열림·PDF 렌더 검증**. 프로젝트가 새로 구매한 것이 아니며 산출물에도 포함되지 않음 |
| 주최측 신청서식 `tool/submission/form.hwpx` | 공모 공고 첨부물(제출 목적 사용) | 제출서류 생성 원본. 로컬 저장소에만 둔다 |
