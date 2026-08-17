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
}
