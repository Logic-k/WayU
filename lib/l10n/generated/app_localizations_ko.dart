// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppL10nKo extends AppL10n {
  AppL10nKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => 'WayU';

  @override
  String get appTagline => '부산 골목여행 스탬프';

  @override
  String get languageSelectTitle => '언어를 선택하세요';

  @override
  String get languageNameKo => '한국어';

  @override
  String get languageNameZhHans => '简体中文';

  @override
  String get languageNameZhHant => '繁體中文';

  @override
  String get languageNameEn => 'English';

  @override
  String get continueLabel => '계속';

  @override
  String get regionListTitle => '여행지 선택';

  @override
  String checkpointCount(int count) {
    return '$count개 체크포인트';
  }

  @override
  String courseCount(int count) {
    return '$count개 코스';
  }

  @override
  String durationMinutes(int minutes) {
    return '약 $minutes분';
  }

  @override
  String get coursesSectionTitle => '추천 코스';

  @override
  String get checkpointsSectionTitle => '체크포인트';

  @override
  String get mapSectionTitle => '지도';

  @override
  String get mapBasemapMissing => '지도 배경을 불러올 수 없어 지점 위치만 표시합니다';

  @override
  String get difficultyEasy => '쉬움';

  @override
  String get difficultyNormal => '보통';

  @override
  String get difficultyHard => '어려움';

  @override
  String get accessibilityStairs => '계단';

  @override
  String get accessibilitySteep => '급경사';

  @override
  String get accessibilityWheelchair => '휠체어 접근 가능';

  @override
  String crowdPeakLabel(String peak) {
    return '혼잡 시간대 $peak';
  }

  @override
  String get offlineReadyNotice => '네트워크 없이 사용할 수 있습니다';

  @override
  String get dataAttribution => '출처: 부산광역시 부산명소정보, 한국관광공사 TourAPI';

  @override
  String get seedCoordNotice => '좌표는 현장 검증 전 추정값입니다';

  @override
  String get checkinTitle => '체크인';

  @override
  String get checkinCameraPlaceholder => '카메라를 체크포인트 방향으로 비춰 주세요';

  @override
  String checkinDistanceMeters(int meters) {
    return '${meters}m';
  }

  @override
  String checkinAccuracyMeters(int meters) {
    return '위치 정확도 ±${meters}m';
  }

  @override
  String get checkinConfirmedGps => '체크인 완료';

  @override
  String get checkinConfirmedQr => 'QR로 체크인 완료';

  @override
  String checkinTooFar(int radius) {
    return '${radius}m 안까지 다가가 주세요';
  }

  @override
  String checkinGpsUnreliable(int meters) {
    return 'GPS 오차가 ±${meters}m로 커서 확인할 수 없습니다. QR로 체크인해 주세요';
  }

  @override
  String get checkinNoFix => '위치를 찾는 중입니다. QR로도 체크인할 수 있습니다';

  @override
  String get checkinQrUnrecognized => 'WayU 체크인 QR이 아닙니다';

  @override
  String get checkinQrMismatch => '다른 체크포인트의 QR입니다';

  @override
  String checkinQrIsForOther(String name) {
    return '$name의 QR입니다';
  }

  @override
  String get checkinQrTitle => 'QR 체크인';

  @override
  String get checkinQrScanButton => 'QR 스캔하기';

  @override
  String get checkinLocationDenied => '위치 권한이 없어도 QR로 체크인할 수 있습니다';

  @override
  String get checkinLocationDeniedForever =>
      '위치 권한이 차단되어 있습니다. 설정에서 허용하거나 QR로 체크인해 주세요';

  @override
  String get checkinLocationServiceOff =>
      '기기의 위치 서비스가 꺼져 있습니다. QR로 체크인할 수 있습니다';

  @override
  String get checkinNoCompass => '이 기기에서는 방향을 읽을 수 없어 거리만 안내합니다';

  @override
  String get checkinCameraDenied => '카메라 권한이 없습니다. 설정에서 허용해 주세요';

  @override
  String get checkinCameraUnsupported => '이 기기에서는 QR 스캔을 지원하지 않습니다';

  @override
  String get checkinCameraError => '카메라를 열 수 없습니다';

  @override
  String get checkinCameraPreparing => '카메라를 준비하고 있습니다…';

  @override
  String get checkinCameraUnavailable => '카메라를 쓸 수 없어 거리와 방향만 안내합니다';

  @override
  String get checkinQrAimHint => 'QR을 사각형 안에 맞춰 주세요';

  @override
  String get checkinArrived => '도착했습니다';

  @override
  String get mapTapMarkerHint => '지점을 누르면 이름이 보입니다';

  @override
  String get mapCloseLabel => '닫기';

  @override
  String get stampCollected => '스탬프를 획득했습니다';

  @override
  String get stampAlreadyHad => '이미 획득한 스탬프입니다';

  @override
  String get stampSaveFailed => '스탬프를 저장하지 못했습니다. 잠시 후 다시 시도해 주세요';

  @override
  String get passportTitle => '스탬프 여권';

  @override
  String get passportEmpty => '아직 스탬프가 없습니다. 체크포인트에서 체크인하면 여기에 쌓입니다';

  @override
  String get passportCompletedBadge => '완주';

  @override
  String get certificateTitle => '완주 인증서';

  @override
  String get certificateOpen => '완주 인증서 보기';

  @override
  String get certificateOpenAll => '지역 전체 완주 인증서';

  @override
  String get certificateNotYet => '모든 지점을 모으면 인증서가 열립니다';

  @override
  String get certificateShare => '공유하기';

  @override
  String get certificateCopyCaption => '캡션 복사';

  @override
  String get certificateCaptionCopied => '캡션을 복사했습니다';

  @override
  String get certificateShareFailed => '공유하지 못했습니다. 캡션 복사를 써 주세요';

  @override
  String get certificateIssuer => 'WayU · 부산 골목여행 스탬프';

  @override
  String passportProgress(int collected, int total) {
    return '$collected/$total 획득';
  }

  @override
  String certificateStampCount(int count) {
    return '스탬프 $count개 완주';
  }

  @override
  String certificateIssuedOn(String date) {
    return '$date 완주';
  }

  @override
  String shareCaptionBody(String region, int count) {
    return '부산 $region에서 스탬프 $count개를 모두 모았습니다!';
  }

  @override
  String shareCaptionCourseBody(String region, String course, int count) {
    return '부산 $region의 $course를 완주하고 스탬프 $count개를 모았습니다!';
  }

  @override
  String shareChannelHint(String channels) {
    return '공유 시트에서 $channels를 골라 보세요';
  }

  @override
  String get guideSectionTitle => '문화관광해설';

  @override
  String get guideLangOk => '내 언어로 해설을 받을 수 있습니다';

  @override
  String get guideLangNo => '이 언어의 해설은 제공되지 않습니다. 앱의 4개 언어 해설을 이용해 주세요';

  @override
  String get guideNone => '이 지역에는 문화관광해설사의 집이 없습니다. 앱이 4개 언어 해설을 제공합니다';

  @override
  String get guideSourceNote => '출처: 부산관광공사 문화관광해설사의 집';

  @override
  String guideDistance(int metres) {
    return '${metres}m 거리';
  }

  @override
  String guideHours(String start, String end) {
    return '운영 $start~$end';
  }

  @override
  String guideClosed(String days) {
    return '휴무 $days';
  }

  @override
  String get plannerTitle => '코스 만들기';

  @override
  String get plannerGenerate => '코스 만들기';

  @override
  String get plannerTimeLabel => '쓸 수 있는 시간';

  @override
  String get plannerMobilityLabel => '보행 조건';

  @override
  String get plannerMobilityAny => '계단 괜찮아요';

  @override
  String get plannerMobilityAvoidStairs => '계단은 적게';

  @override
  String get plannerMobilityWheelchair => '휠체어로 갈 수 있는 곳';

  @override
  String get plannerInterestLabel => '관심사';

  @override
  String get plannerInterestPhoto => '사진·전망';

  @override
  String get plannerInterestFood => '먹거리·카페';

  @override
  String get plannerInterestHistory => '역사·예술';

  @override
  String get plannerInterestSea => '바다·산책';

  @override
  String get plannerInterestRest => '쉼터';

  @override
  String plannerResultSummary(int stops, int minutes, int metres) {
    return '$stops곳 · 약 $minutes분 · 걷는 거리 ${metres}m';
  }

  @override
  String get plannerNoResult => '조건에 맞는 지점이 없습니다. 보행 조건이나 시간을 조정해 보세요';

  @override
  String get plannerNarrativeByAi => 'AI가 붙인 설명입니다. 코스 자체는 공공데이터와 규칙으로 정해집니다';

  @override
  String get plannerNarrativeOff => 'AI 설명문 없이 공공데이터와 규칙만으로 만든 코스입니다';

  @override
  String get plannerNarrativeFailed => 'AI 설명문을 받지 못했습니다. 코스는 그대로 쓸 수 있습니다';

  @override
  String plannerReasonMobility(int count) {
    return '보행 조건에 맞지 않는 $count곳을 제외했습니다';
  }

  @override
  String get plannerReasonInterest => '선택한 관심사에 맞는 지점을 앞세웠습니다';

  @override
  String get plannerReasonVisitorProfile => '부산 관광실태조사의 방문 성향을 반영했습니다';

  @override
  String plannerReasonCrowd(int count) {
    return '지금 혼잡한 $count곳의 순서를 낮췄습니다';
  }

  @override
  String plannerReasonPersona(String persona) {
    return '부산관광공사 페르소나 분석의 \'$persona\' 성향을 반영했습니다';
  }

  @override
  String plannerReasonCityTourFree(String route, int minutes) {
    return '부산관광공사 시티투어 $route 자유시간 $minutes분에 맞췄습니다';
  }

  @override
  String plannerReasonCityTourClosed(String days) {
    return '오늘은 시티투어가 쉽니다 (휴무 $days)';
  }

  @override
  String plannerExcludedTitle(int count) {
    return '제외된 $count곳 보기';
  }

  @override
  String plannerExcludedMobility(int stairs) {
    return '계단 $stairs개 또는 급경사';
  }
}
