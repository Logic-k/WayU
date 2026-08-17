# WayU — 부산 골목여행 AR 스탬프

부산 공공데이터로 만든 **오프라인 골목 스탬프 여권** 앱. 흰여울문화마을(영도구)·
감천문화마을(사하구)을 대상으로, 네트워크 없이 지도·코스 생성·체크인·여권·인증서가 모두 동작한다.

- **제안서**: [`docs/pitch.md`](docs/pitch.md) ← 먼저 읽을 문서
- **검증 기록**: [`docs/verification.md`](docs/verification.md) (마일스톤별 자체 반박)
- **기능←데이터 1:1 표**: [`docs/data-mapping.md`](docs/data-mapping.md)

## 무엇이 특별한가

| | |
|---|---|
| **오프라인 우선** | 지도(벡터 PMTiles 2.0 MB 번들)·지역 데이터·코스 생성이 전부 온디바이스. LLM 보강만 온라인이고 없어도 완결된다 |
| **골목 GPS를 믿지 않는다** | 정확도가 `min(75 m, 반경×2)`를 넘으면 확정하지 않고 QR 경로를 권한다. QR은 항상 동급으로 제공된다 |
| **간체 ≠ 번체** | 자형 변환이 아니라 다른 언어로 취급한다. 공공데이터·UI·LLM 출력·공유 채널 4층에서 분리 |
| **AI 2계층** | 규칙 기반 플래너가 코스를 **결정**하고 무료 LLM은 설명문만 붙인다. LLM이 죽어도 제품이 산다 |
| **ZERO-COST** | 유료 SDK·에셋·서버 0건. 모든 의존성 라이선스를 원문 확인해 기록([`docs/cost-audit.md`](docs/cost-audit.md)) |

## 사용 공공데이터

| 데이터 | ID |
|---|---|
| 부산광역시_부산명소정보 (`getAttractionKr/En/Ja/Zhs/Zht`) | 15063481 |
| 한국관광공사 TourAPI 국문 KorService2 | 15101578 |
| 한국관광공사 TourAPI 중문간체 ChsService2 | 15101764 |
| 한국관광공사 TourAPI 중문번체 ChtService2 | 15101769 |
| 한국관광공사 TourAPI 무장애 KorWithService2 | 15101897 |
| 부산광역시_관광실태조사 (`getVisitorStatInfo2`) | 15056572 |
| 지도 배경: OpenStreetMap / Protomaps 추출 (ODbL) | — |

출처는 앱 화면과 **공유되는 인증서 이미지에도** 항상 표기된다.

## 기술 스택

Flutter 3.41.5 / Dart 3.11.3 · Android 우선 · `flutter_riverpod` 3.x · `hive_ce`(원본 `hive` 미사용) ·
`flutter_map` **7.0.2** + `vector_map_tiles` 8.0.0 + `vector_map_tiles_pmtiles` 1.5.0 ·
`geolocator` · `flutter_compass` + `sensors_plus`(자력계 폴백) · `camera` · `mobile_scanner` · `share_plus`

**ARCore/ARKit을 쓰지 않는다** — 중국 내수 단말은 GMS를 탑재하지 않는다.
"라이트 AR"은 카메라 프리뷰 + GPS 거리 + 방위각 오버레이 자체 구현이다.

## 실행

```bash
flutter pub get
```

```bash
flutter gen-l10n
```

```bash
flutter test
```

```bash
flutter run -d <device-id>
```

LLM 보강(선택)을 켜려면 키를 주입한다. **키는 `--dart-define`으로만 전달하며 코드·저장소에 넣지 않는다.**

```bash
flutter run --dart-define=GEMINI_API_KEY=<your-key>
```

키가 없으면 규칙 기반 플래너만으로 코스가 완성되고, 화면이 "AI 설명문 없이 만든 코스"임을 밝힌다.

### 실기 확인 시 주의

`flutter install`은 **재빌드하지 않는다.** 코드를 바꿨으면 먼저 빌드해야 한다.
또 uninstall 후 install이라 **앱 데이터(여권·언어)가 지워진다.**

```bash
flutter build apk --debug
```

## 프로젝트 구조

```
lib/core/        locale(4로케일 + 폴백) · ui/async_view.dart(foldAsync)
lib/domain/      models · checkin(판정·방위) · planner(규칙 기반) · passport · share
lib/data/        regions(에셋) · api(부산 6260000 / TourAPI B551011 분리) · tiles
                 sensors · llm · passport(hive) · settings(hive)
lib/features/    language · regions · map · checkin · planner · passport · share
assets/regions/  huinnyeoul.json(10곳) · gamcheon.json(12곳)   ← 지역 추가 = JSON 1개 + 한 줄
assets/tiles/    wayu-busan.pmtiles (2.0 MB)  ※ 생성 절차: docs/pmtiles-pipeline.md
assets/planner/  visitor_stats.json (관광실태조사 실측 발췌)
tool/            enrich_seed.dart · measure_llm.dart · make_launcher_icon.py
```

**지역 추가는 코드 수정이 없다** — JSON 1개를 넣고 `kBundledRegionAssets`에 한 줄을 더한다.

## 개발 규약

작업 규칙·함정 목록은 [`CLAUDE.md`](CLAUDE.md)에 있다. 특히:

- `AsyncValue.when()` 금지 → `foldAsync` 사용 (Riverpod 3은 실패를 `AsyncLoading(error:)`로 준다)
- 도메인·데이터 레이어에 Flutter 임포트 금지 (`tool/` CLI가 `dart run`으로 돌아야 한다)
- 카메라는 앱 전체에서 한 번에 하나만 — AR 프리뷰와 QR 스캐너 동시 점유는 앱을 멈춘다
- 한글이 든 파일에 PowerShell 텍스트 치환 금지 (인코딩 손상)

## 현재 상태

`flutter analyze` 0 issues · **테스트 347개 통과** · M1~M7 완료.
남은 미확인 항목은 [`docs/known-unknowns.md`](docs/known-unknowns.md), 명세 밖 제안은
[`docs/backlog.md`](docs/backlog.md)에 있다.

## 라이선스·저작자표시

- 지도 데이터 © OpenStreetMap contributors (ODbL) · 타일 빌드 Protomaps · 테마 CC0
- 공공데이터: 위 표의 각 제공기관 (이용허락범위 제한 없음)
- 인증서·도장·런처 아이콘: 자체 제작 (에셋 파일 없이 도형으로 생성 — 유료 스톡 미사용)
