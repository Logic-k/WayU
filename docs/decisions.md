# Decisions Log (ADR-lite)

> 상태: 🟡 승인 대기 · 🟢 확정 · 🔴 기각 · ⚪ 기본값(이의 없으면 확정)
> 규칙 1~3과 충돌 가능성이 있는 선택지는 구현 전 반드시 여기서 승인.

## D-01 오프라인 지도 스택 — 🟢 **확정: [A] 벡터** (2026-08-17 승인, pubspec 반영 완료)

| | **[A] 벡터 PMTiles (권장)** | [B] 래스터 PMTiles |
|---|---|---|
| 앱 스택 | flutter_map **7.0.2** + vector_map_tiles 8.0.0 + vector_map_tiles_pmtiles 1.5.0 + pmtiles 1.3.0 | flutter_map **8.3.1** + flutter_map_pmtiles 1.0.5 + pmtiles 1.3.0 |
| 라이선스 | BSD-3 / BSD-3 / MIT / BSD-2 | BSD-3 / MIT / BSD-2 |
| 에셋 생성 파이프라인 | **CLI 1줄**: `pmtiles extract https://build.protomaps.com/<날짜>.pmtiles wayu.pmtiles --bbox=…` (Protomaps 일일 빌드, ODbL·무료) | QGIS(GPL 도구, 앱에 링크 안 되므로 OK)로 Geofabrik .osm.pbf 로드→스타일링→"XYZ 타일(MBTiles) 생성"→`pmtiles convert` (수작업 1~2h, 재현성 낮음) |
| 라벨 다국어 | 타일에 `name:ko / name:zh-Hans / name:zh-Hant / name:en` 포함 → **로케일별 지도 라벨 가능** (M3 검증) | 렌더 시점 언어 고정(1개) |
| 용량(두 마을+여유) | 수 MB | z14~18 소구역 수 MB (스타일 품질에 따라) |
| 리스크 | flutter_map 7.x(2년 전) 고정, 벡터 렌더 CPU(소구역이라 낮음), vector_map_tiles 9/10 베타 진행 중(안정화 시 마이그레이션) | 파이프라인 재현성·심미성, 라벨 언어 단일 |
| 검증 | pub get ✅ / analyze ✅ / debug APK ✅ (Flutter 3.41.5) | pub get ✅ |

**권장: [A].** 근거: 규칙 3을 가장 단순·재현 가능하게 충족하고, 4로케일 지도 라벨이 "중화권 FIT 타깃" 스토리를 지도 자체에서 증명. [B]는 [A]가 실기 렌더 실패 시 폴백(스택 교체 비용: pubspec 3줄 + 타일 레이어 위젯 1개).

## D-02 QR 디코더 — ⚪ 기본값: mobile_scanner 7.4.0 (bundled ML Kit)
- 대안: `zxing2`(순수 Dart, Apache-2.0) + camera 프레임 직접 디코딩 (GMS 완전 무관, CPU 부담↑)
- 조건: M4에서 비GMS 단말 확인 불가하면 문서에 "bundled ML Kit는 Play Services 런타임 불요(TODO(verify))" 남기고, zxing2 전환 절차를 backlog에 기록.

## D-03 CJK 폰트 번들 — 🟢 **[B] 시스템 폰트 기본 + 조건부 번들** (2026-08-17 실기 근거로 확정)
- [A] Noto Sans KR/SC/TC 전체 번들(OFL, ≈20~30 MB): 렌더 보장. 단 APK가 10배 이상 커진다
- [B] 시스템 폰트 + `fontFamilyFallback`: APK 작음, 단말 의존
- **결정: [B].** 근거 — 에뮬레이터 실행에서 4로케일 전부 **두부(tofu) 0개**로 렌더됐다
  (docs/verification.md「실기 검증」①, 스크린샷 01~05). 한글·간체·번체·영문이 한 화면에
  섞인 언어 선택 화면도 정상. 권장을 [A]에서 [B]로 **뒤집은 것은 실측 결과 때문**이다.
- **단, 무조건 [B]가 아니다.** 검증 단말은 Android 16 Pixel 계열 이미지로 Noto CJK 3종이
  시스템에 포함돼 있다. **중국·대만 내수 단말은 번체 또는 한글 글리프가 빠질 수 있다.**
  따라서 운용 규칙은:
  1. 기본은 시스템 폰트 + `fontFamilyFallback`(번들 0 MB)
  2. 두부가 **실제로 확인된 단말**이 나오면 그 스크립트 1종만 서브셋 번들 (전체 3종 번들 금지)
  3. 폰트 다운로드는 사람이 수행 → `assets/fonts/` (체크리스트에 조건부 항목으로 유지)
- 남은 불확실성: 중저가·중화권 내수 실기 미확인. 이 조건이 해소되면 상태를 재검토한다.

## D-04 영속화 방식 — ⚪ 기본값: hive_ce 박스에 JSON Map 저장(코드 생성 없음)
- `GenerateAdapters`/build_runner는 M6 여권 모델이 복잡해지면 도입 검토. M1~M5는 `Box<Map>` + 수기 fromJson.

## D-05 모델 코드 — ⚪ 기본값: 수기 immutable 클래스 + fromJson/toJson + validator
- freezed/json_serializable 미도입(의존성·빌드 단계 최소화). 스키마 테스트로 정합성 담보.

## D-06 LLM 공급자 — ⚪ 기본값: Gemini 무료 티어(AI Studio, 카드 불요), M5에서 실측
- 대안: Groq / OpenRouter free / Cerebras. 앱은 공급자 무관 인터페이스(`LlmClient`)로 추상화, 응답 JSON 스키마 강제, 실패 시 규칙 기반 결과 그대로 출력.
- 규칙 4: 전송 payload = {locale, durationBucket, mobility, interests[], regionId, courseSummary(익명)} 만. 좌표·기기ID·체크인 이력 금지.

## D-08 좌표 앵커: 부산명소정보 vs TourAPI — 🟡 승인 대기 (M2 시드 재배치에 필요)

두 공공데이터가 같은 마을에 대해 **약 250 m 떨어진 대표점**을 준다 (docs/verification.md M2 참조).

| | 부산명소정보 (6260000) | TourAPI (B551011) |
|---|---|---|
| 흰여울 | 35.07885, 129.04402 | 35.0772758, 129.0463700 |
| 감천 | 35.095787, 129.00926 | 35.0974607, 129.0105970 |
| 주소 표기 | 흰여울: "영도구 흰여울길" / 감천: "사하구 감내2로 203" | 흰여울: "영선동4가" / 감천: "감내2로 203" |
| 소수점 자리 | 5자리 (약 1 m 정밀도) | 10자리 (과잉 정밀도, 실측 아님) |

**권장: [A] 부산명소정보를 마을 대표점(bounds 중심) 앵커로, TourAPI는 개별 체크포인트 좌표로 병용.**
근거: ① 공모전이 부산 데이터 활용을 보는 만큼 부산 소스를 1차로 세우는 것이 스토리에 맞고 ② TourAPI는 `locationBasedList2`로 **개별 지점**(해안터널·절영해안산책로 등) 좌표를 주므로 역할이 다르다. 두 값의 250 m 차이는 "마을 어디를 대표점으로 볼지"의 차이일 뿐 오류가 아니다.
어느 쪽을 쓰든 개별 체크포인트는 현장 답사로 승격해야 하므로 이 결정은 **bounds와 초기 지도 중심**에만 영향한다.

## D-09 중문 표기: 부산명소 vs TourAPI 불일치 — 🟡 승인 대기

흰여울문화마을의 공식 중문 명칭이 기관마다 다르다:

| | 부산명소정보 | TourAPI | 일치? |
|---|---|---|---|
| 간체 | **白川**文化村 | **白浅滩**文化村 | ❌ 불일치 |
| 번체 | **白淺灘**文化村 | **白淺灘**文化村 | ✅ 일치 |

**권장: [A] 번체 `白淺灘文化村` + 간체 `白浅滩文化村` (TourAPI 계열)**
근거: ① 번체는 두 기관이 일치하고 ② `白浅滩`은 `白淺灘`의 정규 간체형이라 두 로케일이 **서로 대응**한다. 부산의 `白川`만 이례적(음역 방식이 다름)이라 간체·번체가 짝이 맞지 않는다.
대안 [B] 부산명소정보 표기(`白川` + `白淺灘`)를 쓰면 부산 데이터 일관성은 높아지지만 간체/번체가 서로 다른 이름이 되어 사용자 혼란.

감천은 두 기관 모두 `甘川文化村`으로 일치 — 쟁점 없음.

## D-10 `sourceRefs` 스키마 확장 — ⚪ 기본값: 로케일별 contentId 맵으로 변경

TourAPI `contentid`가 로케일마다 다르다 (흰여울: Kor 2684712 / Chs 2949382 / Cht 2762965). 현재 스키마의 `sourceRefs.tourApiContentId`(단일 문자열)로는 표현할 수 없다.

```json
"sourceRefs": {
  "busanAttractionUcSeq": "255",
  "tourApiContentId": { "ko": "2684712", "zh-Hans": "2949382", "zh-Hant": "2762965", "en": "..." },
  "cpyrhtDivCd": { "ko": "Type1", "zh-Hans": "Type1", "zh-Hant": null }
}
```
`cpyrhtDivCd`를 함께 저장해야 보강 도구가 Type3(변경금지) 콘텐츠의 자동 요약을 건너뛸 수 있다.
→ schemaVersion은 2를 유지(하위 호환: 기존 문자열도 받아들이도록 파서에서 흡수).

## D-07 출품 대상 공고 — 🔴 **미확정(사람)**: bto.or.kr 원문 확인 전까지 M6/M7 산출물 형식 유동
- 확인 항목: 자격(개인/대학생), 배점, 제출물(서류·영상·앱), 필수 데이터(부산관광공사 데이터 1건 이상?), 마감.
- 병행 후보: 한국관광공사 「2026 한국관광 데이터랩 활용 경진대회」(체크리스트).
