# WayU — 부산 골목여행 AR 스탬프 앱

흰여울문화마을·감천문화마을을 4개 언어(한국어 / 简体中文 / 繁體中文 / English)로 걷는 오프라인 우선 스탬프 여행 앱.
부산관광공사 공공데이터·AI 활용 공모전 출품 MVP.

- 프로젝트 규칙: [CLAUDE.md](CLAUDE.md)
- 실행 계획·현재 상태: [docs/plan.md](docs/plan.md)
- 데이터 스키마: [docs/schema.md](docs/schema.md)
- 검증 기록: [docs/verification.md](docs/verification.md)

## 개발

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
flutter run
```

ARB(`lib/l10n/*.arb`)를 고치면 `flutter gen-l10n`을 다시 돌려야 합니다.

## 현재 상태 (M1 완료)

| | |
|---|---|
| 지역 | 흰여울문화마을 10곳 · 감천문화마을 12곳, 각 3개 코스 |
| 언어 | ko / zh-Hans / zh-Hant / en — 지역 데이터와 UI 문자열 모두 4로케일 |
| 오프라인 | 지역 데이터는 번들 에셋만 사용, 네트워크 의존성 없음 |
| 검증 | `flutter analyze` 0 issues, 테스트 93개 통과 |

**좌표는 전부 추정치입니다** (`coordSource: "estimate"`). 현장 답사 또는 공공데이터로 승격이 필요합니다 — [docs/schema.md](docs/schema.md) 참조.

## 데이터 출처

부산광역시 부산명소정보(15063481), 한국관광공사 TourAPI 국문(15101578)·중문간체(15101764)·중문번체(15101769).
지도 데이터 © OpenStreetMap contributors, Protomaps (ODbL).
