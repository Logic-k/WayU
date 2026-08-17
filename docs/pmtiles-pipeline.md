# 오프라인 지도 타일 파이프라인 (PMTiles)

규칙 3 이행 문서. **OSM 공식 타일서버(tile.openstreetmap.org)는 건드리지 않는다** — 사전/대량 다운로드가 사용정책 위반이며 차단 사유다. 대신 Protomaps의 일일 플래닛 빌드에서 필요한 영역만 잘라낸다.

## 결과물

| | |
|---|---|
| 파일 | `assets/tiles/wayu-busan.pmtiles` |
| 크기 | **2.0 MB** (1,991,000 바이트) |
| 타일 | 64개, MVT 벡터, z0–15, gzip |
| bbox | `129.000, 35.070 ~ 129.055, 35.105` (약 5.0 × 3.9 km) |
| 원본 데이터 | OSM 2026-08-16 04:00 UTC (osmosis seq 122061) |
| 베이스맵 | Protomaps Basemap v4.15.2 (planetiler 0.10.2) |

두 마을과 그 사이 이동 구간을 모두 포함한다. 지역 `bounds`는 이 안에 들어 있어야 한다 — `test/data/tile_archive_test.dart`가 검사한다.

## 재현 절차

### 1. go-pmtiles 설치 (개발기, 앱에 포함되지 않음)

[릴리스](https://github.com/protomaps/go-pmtiles/releases)에서 OS·아키텍처에 맞는 파일을 받는다. Windows x64는 `go-pmtiles_<버전>_Windows_x86_64.zip`.

압축을 풀면 `pmtiles.exe` 하나뿐이다. **더블클릭하면 아무 일도 일어나지 않는다** — 콘솔 도구라 인자 없이 실행되면 도움말만 출력하고 닫힌다. 터미널에서 호출해야 한다.

```bash
pmtiles version
```

### 2. 최신 빌드 날짜 확인 — 보존 기간이 약 1주다

`build.protomaps.com`은 최근 약 5일치만 유지한다 (실측 2026-08-17: `20260812`~`20260816` 존재, `20260809` 404). 당일 빌드는 아직 없을 수 있다. **날짜를 하드코딩하지 말고 실행 시점에 확인한다.**

```bash
curl -sI https://build.protomaps.com/20260816.pmtiles | head -1
```

`HTTP/2 200`이면 사용 가능하다.

### 3. 추출

플래닛 파일은 **127.9 GB**지만 받을 필요가 없다. `extract`가 HTTP Range 요청으로 필요한 타일만 가져온다 (실측: **38번 요청, 2.2 MB 전송, 8초**).

```bash
pmtiles extract https://build.protomaps.com/20260816.pmtiles wayu-busan.pmtiles --bbox=129.000,35.070,129.055,35.105 --download-threads=8
```

- `--bbox` 순서는 `minLon,minLat,maxLon,maxLat`. 코드의 `RegionBounds.toPmTilesBbox()`가 이 순서로 문자열을 만든다.
- 원본 아카이브는 clustered여야 한다. Protomaps 빌드는 clustered (헤더 오프셋 96에서 확인).
- `--maxzoom`은 주지 않는다. 플래닛 빌드 자체가 z15까지이고, 벡터라 렌더러가 z18~19로 확대해도 형상이 깨지지 않는다.

### 4. 검증 후 프로젝트에 복사

```bash
pmtiles verify wayu-busan.pmtiles
```

```bash
pmtiles show wayu-busan.pmtiles
```

`clustered: true`, `tile type: mvt`, `bounds`가 요청과 일치하는지 확인하고 `assets/tiles/wayu-busan.pmtiles`로 복사한다. pubspec의 assets 목록에 이미 등재되어 있다.

**바이너리 출력에 PowerShell `>` 리다이렉션을 쓰지 말 것** — 인코딩 변환이 끼어들어 파일이 손상된다(실제로 겪음). `pmtiles tile` 같은 stdout 바이너리는 Bash에서 받는다.

## 다국어 라벨 (백로그 B-01의 근거 — 실측 확인)

Protomaps 베이스맵의 `places`·`pois`·`roads`·`water`·`earth` 레이어에 **`name:ko`, `name:zh-Hans`, `name:zh-Hant`, `name:en`이 모두 존재**한다. 우리 4로케일과 정확히 일치한다.

추출한 실제 타일에서 확인한 값:

| 타일 | 한국어 | 중문 |
|---|---|---|
| 감천 z15 (28126/12968) | 감천문화마을, 감내1로, 감내2로, 감정초등학교, **계단**, 계단 위 푸른집, **어린왕자상** | **甘川文化村**, 甘川2洞, 甘川初等学校, 甘川洞下車處, 沃川路 |
| 흰여울 z15 (28129/12970) | 흰여울문화마을, 절영로, 갈맷길, 남항대교 | 南港大橋, 瀛仙洞, 瀛仙洞4街, 文化村 |

### ⚠️ 커버리지가 고르지 않다
**감천문화마을은 OSM에 중문 이름(`甘川文化村`)이 있지만, 흰여울문화마을은 없다.** 즉 지도 라벨을 번체로 전환하면 감천은 중문으로 뜨고 흰여울은 한국어로 남는다.

→ 대응: 베이스맵 라벨은 OSM이 주는 만큼만 쓰고, **우리 체크포인트는 시드 JSON의 4로케일 이름을 마커 라벨로 직접 그린다.** 시드는 4키가 전부 채워져 있으므로(검증기가 강제) 어느 언어에서도 빈 라벨이 없다. 오히려 이 조합이 "공공데이터 + 자체 데이터"의 역할 분담을 보여준다.

부수 발견: 감천의 **계단이 OSM에 개별 피처로 들어 있다**(`계단`, `계단 위 푸른집`). 접근성(급경사·계단) 스토리를 지도에서 시각적으로 받칠 수 있다.

## 저작자 표시 (ODbL 의무)

아카이브 메타데이터의 `attribution`이 그대로 요구사항이다:

> `© OpenStreetMap`

앱에서는 지도 화면에 다음을 항상 노출한다 (구현: `MapAttribution` 위젯).

```
© OpenStreetMap contributors · Protomaps
```

Protomaps 테마는 CC0, go-pmtiles와 Protomaps 코드는 BSD, OSM 데이터는 ODbL이다. docs/cost-audit.md §2 참조.

## 갱신 정책

OSM 데이터는 계속 바뀌지만 두 마을의 골목 형상은 거의 변하지 않는다. **출품 전 1회 재추출**로 충분하다. 재추출 시 `docs/verification.md`에 새 osmosis 시각을 기록한다.
