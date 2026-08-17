# API 스펙 정리 (공식 활용가이드 기준)

출처: 사용자가 제공한 data.go.kr 활용가이드 원본 7종 (2026-08-17 판독)
- `OpenAPI활용가이드_부산시공공데이터_부산명소정보서비스.docx` (v1.0, 2020-08-13)
- `부산시 관광실태조사 통계정보 서비스.docx` (v1.0, 2019-12-31)
- `한국관광공사_개방데이터_활용매뉴얼(국문/영문/중문간체/중문번체)_v4.4.docx` (2026-02-19)
- `한국관광공사_개방데이터_활용매뉴얼(무장애여행)_v4.3.docx`

> 이 문서는 **문서에 적힌 사실**만 담는다. 실호출로 확인한 것은 docs/verification.md에 따로 남긴다.

---

## 0. 두 API 계열의 차이 (섞으면 반드시 깨진다)

| | 부산광역시 계열 (`6260000`) | 한국관광공사 TourAPI (`B551011`) |
|---|---|---|
| JSON 요청 | `resultType=json` | `_type=json` |
| 정상 resultCode | `00` (2자리) | `0000` (4자리) |
| 필수 파라미터 | serviceKey, numOfRows, pageNo | serviceKey, **MobileOS**, **MobileApp** |
| HTTPS | 가이드에 "전송 레벨 암호화: 없음"(http) — 단 포털 페이지는 https 표기 | `[O]HTTPS [O]HTTP` 양쪽 명시 |
| 검색 기능 | **없음** (UC_SEQ 단건 조회 또는 전체 페이징만) | keyword / 지역 / 위치 / 분류 |
| 갱신주기 | 명소·실태조사 **연 1회** | **일 1회** |
| 응답 크기 | 최대 4000 byte, 30 tps | 명시 없음 |

→ 어댑터는 두 계열을 **별도 클라이언트**로 분리한다. 공통 추상화를 억지로 만들면 `resultType`/`_type`과 resultCode 자릿수에서 조용히 깨진다.

Android는 기본적으로 cleartext HTTP를 차단하므로 **모든 호출은 https로 한다** (TourAPI는 공식 지원, 부산 계열은 포털 페이지 표기가 https이므로 실호출로 확인 필요 → M2 검증 항목).

---

## 1. 부산명소정보 `AttractionService` (15063481)

- Base: `https://apis.data.go.kr/6260000/AttractionService`
- 오퍼레이션: `getAttractionKr` / `getAttractionEn` / `getAttractionJa` / `getAttractionZhs` / `getAttractionZht`
- 요청: `serviceKey`(필수), `numOfRows`(필수), `pageNo`(필수), `resultType=json`(옵션), `UC_SEQ`(옵션 — 단건 조회)
- **전체 107건** (가이드 샘플의 `totalCount`)
- 제공자: 부산시 관광진흥과 051-888-5204

### 응답 필드 → WayU 매핑

| 필드 | 내용 | 우리 쪽 |
|---|---|---|
| `UC_SEQ` | 콘텐츠 ID | `sourceRefs.busanAttractionUcSeq` |
| `MAIN_TITLE` | 콘텐츠명 | **주의: 중문 응답에서도 한국어로 나온다** |
| `PLACE` / `TITLE` / `SUBTITLE` | 여행지 / 제목 / 부제목 | **로케일별 명칭은 여기서** 가져온다 |
| `LAT` / `LNG` | 위도 / 경도 | 좌표 1차 앵커 |
| `GUGUN_NM` | 구군 | `districtName` |
| `ADDR1` | 주소 | 주소 |
| `ITEMCNTNTS` | 상세내용 (최대 1000자) | `story` 원천 |
| `TRFC_INFO` | 교통정보 (버스 노선·주차) | **F7 교통 연결** — 부산버스정보 API 없이도 해결 |
| `MIDDLE_SIZE_RM1` | 편의시설 | **접근성 보강** (휠체어·장애인주차장 등) |
| `USAGE_AMOUNT` / `USAGE_DAY` / `USAGE_DAY_WEEK_AND_TIME` / `HLDY_INFO` | 요금·운영일·시간·휴무 | 운영정보 |
| `MAIN_IMG_NORMAL` / `MAIN_IMG_THUMB` | 이미지 | **상대경로**(`/uploadImgs/...`) — base URL 필요 |
| `HOMEPAGE_URL` / `CNTCT_TEL` | 홈페이지 / 전화 | 부가정보 (전화는 로케일별로 `+82-` 접두 차이) |

### 흰여울문화마을 실제 값 (가이드 샘플에서 확인)

```
UC_SEQ 255 · LAT 35.07885 · LNG 129.04402
MAIN_TITLE 흰여울문화마을 · GUGUN_NM 영도구
ADDR1 부산광역시 영도구 흰여울길 · HOMEPAGE_URL http://huinnyeoul.co.kr
TITLE 가파른 절벽 끝에 흰여울문화마을
SUBTITLE 흰여울길에서 만난 느림의 미학
TRFC_INFO 도시철도 1호선 남포역 6번 출구 → 7, 71, 508 버스 환승 → 영선동 백련사 하차 …
MIDDLE_SIZE_RM1 점보버스 휠체어 리프트 장착 차량 운행, 요금 할인 50%, 장애인 주차장(절영해안산책로 공영주차장, 유료)
```

### ⚠️ 공식 중문 표기 (우리 시드와 다름)

`getAttractionZhs` 샘플에서 확인된 **공식 간체 표기**:

| 한국어 | 공식 간체 | 우리 시드(M1) |
|---|---|---|
| 흰여울문화마을 | **白川文化村** | ~~白浪文化村~~ ❌ |
| 흰여울길 | 白川街 | — |
| 흰여울점빵 | 白川店铺 | ~~白浪小卖部~~ ❌ |
| 흰여울 전망대 | 白川观景台 | — |
| 절영해안산책로 | 绝影海岸散步路 | ✅ 일치 |
| 영선동 백련사 | 瀛仙洞白莲寺 | — |
| 영화 〈변호인〉 | 《辩护人》 | ✅ 일치 |
| 진우네 담벼락 | 镇宇家的围墙 | — |
| 태종대 / 봉래산 | 太宗台 / 蓬莱山 | — |

→ **시드의 중문 명칭을 공식 표기로 교체해야 한다** (M2 첫 작업).

### ⚠️ 번체(getAttractionZht) 위험 신호

가이드의 `getAttractionZht` **샘플 응답이 전부 한국어**다 (`PLACE`=흰여울문화마을, `ITEMCNTNTS`=한국어 원문). 간체(`getAttractionZhs`) 샘플은 제대로 중국어였다.

두 가지 가능성:
1. 가이드 작성자가 국문 샘플을 잘못 복사 (문서 오류)
2. **실제로 번체 콘텐츠가 비어 있고 국문으로 폴백**

2번이면 "번체 FIT 타깃"이라는 제품의 핵심 주장이 부산명소정보만으로는 성립하지 않고, TourAPI `ChtService2`에 의존해야 한다. **실호출 최우선 검증 항목.**

---

## 2. TourAPI 다국어 — `KorService2` / `ChsService2` / `ChtService2` / `EngService2`

- Base: `https://apis.data.go.kr/B551011/<서비스ID>`
- 가이드 버전 **v4.4 (2026-02-19)**, 서비스 버전 4.0, 갱신주기 일 1회
- 개발계정 **일 1,000건**, 자동승인 — **활용신청 후 약 10분 뒤 사용 가능**
- 제공자: 개방데이터운영팀 070-4287-3219 / tourapi@knto.or.kr

### 오퍼레이션 (12종, 다국어 공통)

`areaBasedList2` · `locationBasedList2` · **`searchKeyword2`** · `searchFestival2` · `searchStay2` · **`detailCommon2`** · `detailIntro2` · `detailInfo2` · `detailImage2` · `areaBasedSyncList2` · `ldongCode2` · `lclsSystmCode2`

### ⚠️ v4.3/v4.4에서 사라진 파라미터 (구 예제 그대로 쓰면 실패)

- **`areaCode` / `sigunguCode` 삭제** → `lDongRegnCd`(법정동 시도) / `lDongSignguCd`(법정동 시군구)로 대체. **부산 = `26`**
- **`contentTypeId` 삭제** (searchKeyword2 요청항목에서 제거, v4.3)
- `areaCode2` / `categoryCode2` 오퍼레이션 삭제 (v4.4) → `ldongCode2` / `lclsSystmCode2`
- 서비스 대/중/소분류 → `lclsSystm1/2/3`

### `searchKeyword2` 명세

```
GET https://apis.data.go.kr/B551011/ChtService2/searchKeyword2
  serviceKey  (필수)  URL 인코딩된 인증키
  MobileOS    (필수)  AND | IOS | WIN | ETC
  MobileApp   (필수)  앱 이름 — 활용 통계 산출용, 반드시 기재
  keyword     (필수)  영문 외에는 URL 인코딩 필요
  _type       (옵션)  json (기본은 XML)
  numOfRows / pageNo (옵션)
  arrange     (옵션)  A=제목순 C=수정일순 D=생성일순 / O,Q,R=대표이미지 필수
  lDongRegnCd (옵션)  26 = 부산
  lDongSignguCd, lclsSystm1/2/3 (옵션)
```

**중요**: 가이드 예제는 `keyword=시장`(한국어)로 `ChtService2`를 호출해 **번체 결과**를 받는다. 즉 **한국어 키워드로 번체 서비스를 검색할 수 있다** → `keyword=흰여울`, `keyword=감천문화마을`로 바로 검증 가능.

### 응답 필드 → WayU 매핑

| 필드 | 내용 | 우리 쪽 |
|---|---|---|
| `contentid` | 콘텐츠 ID | `sourceRefs.tourApiContentId` |
| `title` | 제목 (로케일별) | `names.<locale>` — 샘플은 `国际市场국제시장`처럼 **중문+한국어 혼재** 형태도 있음 |
| `addr1` / `addr2` | 주소 (로케일별) | 주소 |
| `mapx` / `mapy` | **경도 / 위도** (WGS84) | 좌표 2차 앵커 — x=lng, y=lat 순서 주의 |
| `contenttypeid` | 76=관광지 78=문화시설 79=쇼핑 82=음식점 85=축제 (다국어 코드) | 필터 |
| `firstimage` / `firstimage2` | 원본(500×333) / 썸네일(150×100) | 이미지 |
| **`cpyrhtDivCd`** | **Type1=출처표시(권장) / Type3=제1유형+변경금지** | **아래 참조** |
| `modifiedtime` / `createdtime` | 수정·등록일 | 갱신 판단 |
| `mlevel`, `zipcode`, `tel` | 지도레벨·우편번호·전화 | 부가 |

### ⚠️ `cpyrhtDivCd = Type3` = 변경금지

콘텐츠별로 저작권 유형이 다르다. **Type3은 "제1유형 + 변경금지"** — 요약·재편집이 금지된다. 즉 `overview`를 우리 `story`로 줄여 쓰는 것이 콘텐츠에 따라 **불가능**하다.

→ 시드 보강 도구는 `cpyrhtDivCd`를 반드시 함께 저장하고, Type3이면 **원문 그대로 + 출처 표기**로만 쓰거나 자체 작성 문구를 유지해야 한다. (cost-audit.md 반영 필요)

### 에러 코드

포털 레벨(XML만 반환): `30 SERVICE_KEY_IS_NOT_REGISTERED_ERROR` · `22 요청제한초과` · `31 활용기간만료` · `32 미등록IP` · `20 접근거부` · `12 서비스없음`
제공기관 레벨: `00 NORMAL_CODE` · `03 NODATA_ERROR` · `05 SERVICETIMEOUT_ERROR` · `10 INVALID_REQUEST_PARAMETER`

에러는 `<OpenAPI_ServiceResponse><cmmMsgHeader><returnAuthMsg>` 형태로 오므로, **`_type=json`을 줘도 에러는 XML로 온다**. 파서가 이 케이스를 다뤄야 한다.

---

## 3. 부산 관광실태조사 `BusanTourStaticService2` (15056572)

- Base: `https://apis.data.go.kr/6260000/BusanTourStaticService2`
- 오퍼레이션: `getVisitorStatInfo2` (단일)
- 요청: `serviceKey`, `numOfRows`, `pageNo` (필수) + `resultType=json`
- **전체 26건** — 관광지별 1행. 갱신 연 1회. 개발계정 10,000/일

### 🎯 감천문화마을이 26개 관광지에 포함됨 (가이드 샘플에서 확인)

샘플 10건: BIFF광장·용두산공원,보수동책방골목 / **감천문화마을** / 광안리 해수욕장 / 국립해양박물관 / 다대포 해수욕장 / 달맞이고개 / 동백섬&누리마루APEC하우스 / 렛츠런파크 / 마린시티 카페거리 / 민락수변공원
→ 나머지 16건에 흰여울이 있는지는 `numOfRows=26` 실호출로 확인.

### 필드

- `spot` 관광지명
- 연령: `teens`, `agetwenties`, `agethirties`, `ageforties`, `agefifties`, `agesixties` (방문객 수)
- 출발지 17개: `provinceseoul`, `provincegyeonggi`, `provincegyeongnam`, … (방문객 수)
- 소비 14개: `entertainment`(요식/유흥), `sports`(스포츠/문화/레저), `clothing`, `distribution`, `travel`(여행/교통), `beauty`, `medical`, `grocery`, `edu`, `electronic`, `service`, `oiling`, `car`, `online` (금액)

→ **F5 플래너 가중치의 실데이터**. 감천의 연령 분포·소비 성향으로 코스 추천 가중치를 정당화할 수 있다. "공공데이터가 기능의 엔진"을 숫자로 증명하는 가장 강한 카드.
→ 단, 이 데이터는 **내국인 방문객**이며 갱신이 연 1회다. 중화권 FIT 타깃과 직접 연결되지 않으므로 "국내 여행객 2차 타깃"의 근거로 쓰는 것이 정확하다.

---

## 4. 무장애 여행 `KorWithService2` (15101897)

- 오퍼레이션 13종. 다른 서비스에 없는 **`detailWithTour2` (무장애여행 조회, 상세정보5)** 보유
- 국문 콘텐츠타입: 관광지 12 / 문화시설 14 / 행사 15 / 레포츠 28 / 숙박 32 / 쇼핑 38 / 음식점 39
  (**다국어 코드 76/78/85…와 다르다** — 국문 서비스는 12/14/15 계열)
- `areaCode2` / `categoryCode2`가 아직 남아 있음 (v4.3 기준, 다국어보다 한 버전 뒤)

→ `accessibility{stairs, steepGrade, wheelchair}` 보강 + backlog B-04(무장애 코스 자동 생성)의 데이터 원천.

---

## 5. M2 실호출 검증 순서 (키 확보 후)

1. `getAttractionKr?UC_SEQ=255` — https 동작 확인 + 흰여울 좌표/필드 실측
2. `getAttractionZht?UC_SEQ=255` — **번체가 실제로 번체인지** (최우선 리스크)
3. `getAttractionKr?numOfRows=100` — 107건에서 **감천문화마을 UC_SEQ 확보**
4. `ChtService2/searchKeyword2?keyword=흰여울&lDongRegnCd=26` — 등재 여부 + contentid + 번체 title
5. 같은 요청을 `ChsService2` / `KorService2`로 — 3개 로케일 대조
6. `detailCommon2?contentId=…` — overview + `cpyrhtDivCd` 확인
7. `getVisitorStatInfo2?numOfRows=26` — 흰여울 포함 여부 + 감천 통계 확보
8. `KorWithService2/searchKeyword2?keyword=감천` — 무장애 정보 유무

각 단계의 결과는 docs/verification.md M2 절에 원문 응답 요약과 함께 기록한다.
