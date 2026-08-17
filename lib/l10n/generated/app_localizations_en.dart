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
  String get mapBasemapMissing =>
      'Basemap could not be loaded — showing checkpoint positions only';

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

  @override
  String get checkinTitle => 'Check in';

  @override
  String get checkinCameraPlaceholder =>
      'Point the camera toward the checkpoint';

  @override
  String checkinDistanceMeters(int meters) {
    return '$meters m';
  }

  @override
  String checkinAccuracyMeters(int meters) {
    return 'Location accuracy ±$meters m';
  }

  @override
  String get checkinConfirmedGps => 'Checked in';

  @override
  String get checkinConfirmedQr => 'Checked in with QR';

  @override
  String checkinTooFar(int radius) {
    return 'Get within $radius m';
  }

  @override
  String checkinGpsUnreliable(int meters) {
    return 'GPS accuracy is ±$meters m — too rough to confirm. Please check in with the QR code';
  }

  @override
  String get checkinNoFix =>
      'Looking for your location. You can also check in with QR';

  @override
  String get checkinQrUnrecognized => 'Not a WayU check-in QR code';

  @override
  String get checkinQrMismatch => 'This QR belongs to a different checkpoint';

  @override
  String checkinQrIsForOther(String name) {
    return 'That is the QR for $name';
  }

  @override
  String get checkinQrTitle => 'QR check-in';

  @override
  String get checkinQrScanButton => 'Scan QR code';

  @override
  String get checkinLocationDenied =>
      'You can still check in with QR without location access';

  @override
  String get checkinLocationDeniedForever =>
      'Location access is blocked. Allow it in Settings, or check in with QR';

  @override
  String get checkinLocationServiceOff =>
      'Location services are off. You can check in with QR';

  @override
  String get checkinNoCompass =>
      'This device cannot read direction, so only distance is shown';

  @override
  String get checkinCameraDenied =>
      'Camera access is denied. Please allow it in Settings';

  @override
  String get checkinCameraUnsupported =>
      'QR scanning is not supported on this device';

  @override
  String get checkinCameraError => 'Could not open the camera';
}
