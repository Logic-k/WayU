# 지역 데이터 스키마 (schemaVersion 2)

파일: `assets/regions/<regionId>.json` · 형식 정의: [schemas/region.schema.json](../schemas/region.schema.json)
코드: [lib/domain/models/region.dart](../lib/domain/models/region.dart) · 검증: [lib/data/regions/region_validator.dart](../lib/data/regions/region_validator.dart)

지역을 추가하려면 JSON 파일 하나와 `kBundledRegionAssets` 한 줄만 늘리면 된다 — 코드 수정 없음(지역 비종속 설계).

## 최상위

| 필드 | 타입 | 설명 |
|---|---|---|
| `schemaVersion` | int | **2 고정.** 다르면 앱이 로드를 거부한다(조용한 오독 방지) |
| `id` | slug | 소문자·숫자·하이픈 2~32자. QR 페이로드에 들어간다 |
| `name` / `description` / `districtName` | LocalizedText | 4로케일 필수 |
| `bounds` | object | `minLat/minLng/maxLat/maxLng`. 모든 체크포인트가 이 안에 있어야 하며, **M3의 PMTiles 추출 bbox로 그대로 재사용**한다 (`RegionBounds.toPmTilesBbox()`) |
| `dataSources` | string[] | 공공데이터 출처 식별자. 비면 오류 |
| `checkpoints` | Checkpoint[] | |
| `courses` | Course[] | |

## LocalizedText

```json
{ "ko": "...", "zh-Hans": "...", "zh-Hant": "...", "en": "..." }
```

- **4키 전부 필수**, 공백만 있는 값도 누락으로 본다.
- 번체(zh-Hant)는 간체의 자형 변환본이 아니다. 어휘가 다르다 — 예: 자료 `数据`(Hans) vs `資料`(Hant), 혼잡 `高峰`(Hans) vs `尖峰`(Hant), 네트워크 `网络`(Hans) vs `網路`(Hant).
- 자동 생성분에는 `TODO(native-review)` 주석을 남기고 원어민 검토 후 제거한다. **현재 시드의 중문은 전부 미검토 상태다.**
- 런타임 폴백(요청 → en → ko)은 데이터 누락 시의 최후 안전장치일 뿐이며, 번체 자리에 간체를 넣지 않는다.

## Checkpoint

| 필드 | 타입 | 규칙 |
|---|---|---|
| `id` | slug | 지역 안에서 유일 |
| `name` / `story` / `qrLocationHint` | LocalizedText | 4로케일 필수. `qrLocationHint`는 "QR이 현장 어디에 붙어 있는지" — 규칙 5의 사용자 대면 절반 |
| `coord` | `{lat, lng}` | 지역 `bounds` 안 |
| `coordSource` | enum | `estimate` / `busan-attraction-api` / `tourapi` / `survey`. **estimate는 미검증**이며 검증기가 경고를 낸다 |
| `checkin.gpsRadiusM` | int | 15~150. 골목 폭·GPS 수신에 따라 지점마다 다르게 |
| `checkin.qrPayload` | string | `wayu:v1:<regionId>:<checkpointId>` 정확히 일치, 전 지역에서 유일 |
| `accessibility` | `{stairs, steepGrade, wheelchair}` | `wheelchair: true`인데 계단·급경사가 있으면 오류 |
| `crowdHint` | `{peak, source}` | `peak`는 `HH:MM-HH:MM`. `source`가 공공데이터가 아니면 경고 |
| `arStampAsset` | string | 스탬프 이미지 경로. **파일 자체는 M6에서 생성**(현재는 경로 예약만) |
| `tags` | string[] | 플래너 가중치용 |
| `sourceRefs` | object? | 아래 참조 |

### sourceRefs (M2에서 확장 — docs/decisions.md D-10)

```json
"sourceRefs": {
  "busanAttractionUcSeq": "255",
  "tourApiContentId": { "ko": "2684712", "zh-Hans": "2949382", "zh-Hant": "2762965" },
  "cpyrhtDivCd": { "ko": "Type1", "zh-Hans": "Type1" }
}
```

- `busanAttractionUcSeq` — 부산명소정보(15063481)의 `UC_SEQ`. 로케일 무관하게 하나다.
- `tourApiContentId` — **로케일별 맵.** TourAPI의 `contentid`는 서비스마다 다르다(실측: 흰여울문화마을이 KorService2 `2684712`, ChsService2 `2949382`, ChtService2 `2762965`). 하위 호환으로 문자열 하나가 오면 국문 id로 읽는다.
- `cpyrhtDivCd` — 로케일별 저작권 유형. `Type1`(변경 허용) / `Type3`(**변경금지**). **값이 없으면 요약 금지로 취급**한다. docs/cost-audit.md §1-b 참조.

## Course

| 필드 | 규칙 |
|---|---|
| `checkpointIds` | 방문 순서. 2개 이상, 중복 불가, 존재하는 id만 |
| `durationMin` | 도보 1.5~4 km/h + 지점당 체류 1~15분 범위 안이어야 함(벗어나면 오류) |
| `difficulty` | `easy` / `normal` / `hard`. `easy`에 급경사·60계단 초과 지점이 섞이면 경고 |

## 검증기가 잡는 것 (JSON Schema로는 표현 불가한 항목)

- 좌표가 지역 bounds 안인지 / 위경도가 뒤바뀌지 않았는지(부산 범위 밖이면 오류)
- 인접 체크포인트 거리: 5m 미만 = 오류(좌표 중복), 400m 초과 = 경고, **600m 초과 = 오류**
  (400m 상한을 그대로 오류로 두지 않은 이유: 절영해안산책로처럼 실제로 긴 구간이 존재)
- 코스 소요시간의 물리적 타당성(위 표)
- QR 페이로드의 형식·전역 유일성 — 지역 파일을 복사해 만들 때 가장 흔한 실수
- 지역 id 중복

## 현재 시드 현황 (2026-08-17, M2 실API 반영 후)

| 지역 | 체크포인트 | 코스 | 공식 좌표 | 추정 좌표 |
|---|---|---|---|---|
| `huinnyeoul` 흰여울문화마을 (영도구) | 10 | 3 (hard 90분 / normal 60분 / easy 45분) | **5곳** | 5곳 |
| `gamcheon` 감천문화마을 (사하구) | 12 | 3 (hard 90분 / normal 60분 / easy 40분) | **4곳** | 8곳 |

### 공공데이터로 승격된 좌표

| 체크포인트 | 좌표 | 출처 |
|---|---|---|
| hy-01 절영해안산책로 북측 입구 | 35.08125, 129.04119 | TourAPI `252561` |
| hy-05 흰여울문화마을 안내소·〈변호인〉 담벼락 | 35.07885, 129.04402 | 부산명소 `UC_SEQ 255` |
| hy-06 씨씨윗북 북스토어 | 35.07905, 129.04463 | 부산명소 `UC_SEQ 2140` |
| hy-08 영도 흰여울해안터널 | 35.07796, 129.04532 | TourAPI `2606221` |
| hy-10 흰여울길 남단 출구 | 35.07728, 129.04637 | TourAPI `2684712` (마을 남단 대표점) |
| gc-01 감천문화마을 안내센터 | 35.09746, 129.01060 | TourAPI `1997221` (감내2로 203) |
| gc-04 리틀 프린스 하우스 | 35.09775, 129.00851 | 부산명소 `UC_SEQ 2678` |
| gc-09 감천문화마을 어린왕자 전시관 | 35.09626, 129.00943 | TourAPI `4039289` (감내1로 200) |
| gc-12 감천문화마을기념품숍 | 35.09759, 129.01057 | TourAPI `3110783` (감내2로 201) |

코스 실측 거리(테스트 출력): 흰여울 full 691m / essential 689m / easy 315m, 감천 classic 627m / short 584m / accessible 219m.

**bounds 앵커 (D-08)**: 부산명소정보의 마을 대표점을 bounds가 반드시 포함하도록 유지한다 — 흰여울 `35.07885, 129.04402`, 감천 `35.095787, 129.00926`. TourAPI 대표점은 약 250 m 떨어져 있으며(두 기관이 다른 지점을 대표점으로 잡음) 개별 체크포인트 좌표로만 쓴다.

**중문 표기 (D-09)**: 흰여울은 간체 `白浅滩` / 번체 `白淺灘` (TourAPI 계열). 부산명소정보의 간체 `白川`은 쓰지 않는다 — 간체·번체가 서로 대응하지 않기 때문. 감천은 두 기관 모두 `甘川文化村`으로 일치.

**남은 승격 대상**: 추정 좌표 13곳(계단·전망·집 등 개별 골목 지점). 이 지점들은 공공데이터에 개별 레코드가 없어 **현장 답사만이 승격 경로**다. 진단은 `dart run tool/enrich_seed.dart --live`.

**미번역 데이터 (실측)**: 씨씨윗북 북스토어(UC_SEQ 2140)는 부산명소정보의 중문·영문 응답에서도 한국어("씨씨윗북 북스토어")로 온다. 시드의 중문·영문 명칭은 **자체 작성분**이며 원어민 검토 대상이다.
