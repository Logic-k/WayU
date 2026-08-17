// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'WayU';

  @override
  String get appTagline => 'Busan Alley Stamp Trail';

  @override
  String get languageSelectTitle => 'Choose your language';

  @override
  String get languageNameKo => '한국어';

  @override
  String get languageNameZhHans => '简体中文';

  @override
  String get languageNameZhHant => '繁體中文';

  @override
  String get languageNameEn => 'English';

  @override
  String get continueLabel => 'Continue';

  @override
  String get regionListTitle => 'Choose a destination';

  @override
  String checkpointCount(int count) {
    return '$count checkpoints';
  }

  @override
  String courseCount(int count) {
    return '$count courses';
  }

  @override
  String durationMinutes(int minutes) {
    return 'About $minutes min';
  }

  @override
  String get coursesSectionTitle => 'Suggested courses';

  @override
  String get checkpointsSectionTitle => 'Checkpoints';

  @override
  String get mapSectionTitle => 'Map';

  @override
  String get difficultyEasy => 'Easy';

  @override
  String get difficultyNormal => 'Moderate';

  @override
  String get difficultyHard => 'Hard';

  @override
  String get accessibilityStairs => 'Stairs';

  @override
  String get accessibilitySteep => 'Steep slope';

  @override
  String get accessibilityWheelchair => 'Wheelchair accessible';

  @override
  String crowdPeakLabel(String peak) {
    return 'Busiest around $peak';
  }

  @override
  String get offlineReadyNotice => 'Works without a network connection';

  @override
  String get dataAttribution =>
      'Data: Busan Attractions Info (Busan Metropolitan City), KTO TourAPI';

  @override
  String get seedCoordNotice =>
      'Coordinates are estimates pending field verification';
}
