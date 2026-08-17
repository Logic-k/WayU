# Kickoff 프롬프트 (원문 보존 · 이행 상태)

> 2026-08-17 첫 세션에서 아래 1·2번을 이행했고, 3번(M1 착수)은 승인 대기.

```
CLAUDE.md를 읽고 다음을 순서대로 수행하세요.

1. CLAUDE.md의 불변 규칙 9개를 요약 복창하고, 현재 시점의 Known Unknowns를 나열하세요.
   최소 포함: ① pmtiles 계열 flutter_map 플러그인의 현재 pub.dev 상태(이름·버전·라이선스)
   ② hive_ce 최신 버전 ③ 번체 ChtService의 data.go.kr 서비스 ID
   ④ 무료 LLM 후보의 오늘 기준 쿼터 ⑤ 시드 좌표 검증 방법
2. M1의 실행 계획(생성할 파일 목록, 성공 기준, 단계 순서)을 출력하고 내 승인을 기다리세요.
3. 승인 후 M1을 시작하되, 각 파일 생성 직후 flutter analyze가 통과하는 상태를 유지하세요.

주의: 계획 없이 코드부터 작성하지 마세요. 규칙 1~3(Zero-Cost, AR 제약, 타일 정책)과
충돌하는 선택지가 나오면 구현하지 말고 먼저 보고하세요.
```

| 단계 | 상태 | 산출물 |
|---|---|---|
| 1. 규칙 복창 + Known Unknowns | ✅ | docs/plan.md §1·§2, docs/known-unknowns.md |
| 2. M1 실행 계획 | ✅ (승인 대기) | docs/plan.md §5·§6 |
| 3. M1 착수 | ⏸ | 승인 후 |

## 다음 세션 재개용 한 줄 프롬프트
```
CLAUDE.md와 docs/plan.md §0·§6, docs/decisions.md를 읽고, 승인된 결정(D-01 등)을 반영해 M1을 5.2 단계 순서대로 시작하세요.
```
