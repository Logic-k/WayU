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

## D-03 CJK 폰트 번들 — 🟡 M6 전 결정 (M1은 시스템 폰트 + fontFamilyFallback으로 진행 — 승인됨)
- [A] Noto Sans KR/SC/TC 전체 번들(OFL, ≈20~30 MB): 오프라인·비GMS 단말에서 간체·번체·한글 렌더 보장(규칙 6·9)
- [B] 시스템 폰트 + `fontFamilyFallback`: APK 작음, 단말 의존(중국 내수 단말에 한글 글리프 누락 가능)
- 권장 [A]. 폰트 파일 다운로드는 사람이 수행(체크리스트) → `assets/fonts/`.

## D-04 영속화 방식 — ⚪ 기본값: hive_ce 박스에 JSON Map 저장(코드 생성 없음)
- `GenerateAdapters`/build_runner는 M6 여권 모델이 복잡해지면 도입 검토. M1~M5는 `Box<Map>` + 수기 fromJson.

## D-05 모델 코드 — ⚪ 기본값: 수기 immutable 클래스 + fromJson/toJson + validator
- freezed/json_serializable 미도입(의존성·빌드 단계 최소화). 스키마 테스트로 정합성 담보.

## D-06 LLM 공급자 — ⚪ 기본값: Gemini 무료 티어(AI Studio, 카드 불요), M5에서 실측
- 대안: Groq / OpenRouter free / Cerebras. 앱은 공급자 무관 인터페이스(`LlmClient`)로 추상화, 응답 JSON 스키마 강제, 실패 시 규칙 기반 결과 그대로 출력.
- 규칙 4: 전송 payload = {locale, durationBucket, mobility, interests[], regionId, courseSummary(익명)} 만. 좌표·기기ID·체크인 이력 금지.

## D-07 출품 대상 공고 — 🔴 **미확정(사람)**: bto.or.kr 원문 확인 전까지 M6/M7 산출물 형식 유동
- 확인 항목: 자격(개인/대학생), 배점, 제출물(서류·영상·앱), 필수 데이터(부산관광공사 데이터 1건 이상?), 마감.
- 병행 후보: 한국관광공사 「2026 한국관광 데이터랩 활용 경진대회」(체크리스트).
