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
| `sourceRefs` | object? | `busanAttractionUcSeq`(15063481의 UC_SEQ), `tourApiContentId` — M2 보강 도구가 사용 |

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

## 현재 시드 현황 (2026-08-17, M1)

| 지역 | 체크포인트 | 코스 | 좌표 상태 |
|---|---|---|---|
| `huinnyeoul` 흰여울문화마을 (영도구) | 10 | 3 (hard 90분 / normal 60분 / easy 45분) | 전부 `estimate` — 현장 답사 대기 |
| `gamcheon` 감천문화마을 (사하구) | 12 | 3 (hard 90분 / normal 60분 / easy 40분) | 전부 `estimate` — 공식 스탬프 지도 대조 대기 |

코스 실측 거리(테스트 출력): 흰여울 full 893m / essential 776m / easy 889m, 감천 classic 903m / short 599m / accessible 242m.

**승격 절차**: 부산명소정보 `getAttractionKr`의 LAT/LNG → TourAPI `searchKeyword2`의 mapx/mapy → 현장 답사 순으로 덮어쓰고 `coordSource`를 올린다. 승격 후에는 `test/data/region_seed_test.dart`의 "M1 시점에는 모든 좌표가 estimate이다" 테스트를 갱신할 것.
