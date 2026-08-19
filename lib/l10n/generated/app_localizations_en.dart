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

  @override
  String get checkinCameraPreparing => 'Starting the camera…';

  @override
  String get checkinCameraUnavailable =>
      'The camera is unavailable — showing distance and direction only';

  @override
  String get checkinQrAimHint => 'Line the QR code up inside the frame';

  @override
  String get checkinArrived => 'You\'ve arrived';

  @override
  String get mapTapMarkerHint => 'Tap a stop to see its name';

  @override
  String get mapCloseLabel => 'Close';

  @override
  String get stampCollected => 'Stamp collected';

  @override
  String get stampAlreadyHad => 'You already have this stamp';

  @override
  String get stampSaveFailed =>
      'Couldn\'t save the stamp. Please try again shortly';

  @override
  String get passportTitle => 'Stamp passport';

  @override
  String get passportEmpty =>
      'No stamps yet. Check in at a checkpoint and they will collect here';

  @override
  String get passportCompletedBadge => 'Completed';

  @override
  String get certificateTitle => 'Completion certificate';

  @override
  String get certificateOpen => 'View completion certificate';

  @override
  String get certificateOpenAll => 'Full-region certificate';

  @override
  String get certificateNotYet =>
      'Collect every checkpoint to unlock the certificate';

  @override
  String get certificateShare => 'Share';

  @override
  String get certificateCopyCaption => 'Copy caption';

  @override
  String get certificateCaptionCopied => 'Caption copied';

  @override
  String get certificateShareFailed =>
      'Couldn\'t share. Please use Copy caption instead';

  @override
  String get certificateIssuer => 'WayU · Busan Alley Stamp Trail';

  @override
  String passportProgress(int collected, int total) {
    return '$collected/$total collected';
  }

  @override
  String certificateStampCount(int count) {
    return '$count stamps collected';
  }

  @override
  String certificateIssuedOn(String date) {
    return 'Completed $date';
  }

  @override
  String shareCaptionBody(String region, int count) {
    return 'Collected all $count stamps in $region, Busan!';
  }

  @override
  String shareCaptionCourseBody(String region, String course, int count) {
    return 'Finished the $course in $region, Busan — $count stamps!';
  }

  @override
  String shareChannelHint(String channels) {
    return 'Look for $channels in the share sheet';
  }

  @override
  String get guideSectionTitle => 'Cultural tour guides';

  @override
  String get guideLangOk => 'On-site commentary is available in your language';

  @override
  String get guideLangNo =>
      'No commentary in your language here — use the in-app commentary (4 languages)';

  @override
  String get guideNone =>
      'No cultural tour guide house in this area. The app provides commentary in 4 languages';

  @override
  String get guideSourceNote =>
      'Source: Busan Tourism Organization — Cultural Tour Guide Houses';

  @override
  String guideDistance(int metres) {
    return '$metres m away';
  }

  @override
  String guideHours(String start, String end) {
    return 'Open $start–$end';
  }

  @override
  String guideClosed(String days) {
    return 'Closed $days';
  }

  @override
  String get plannerTitle => 'Build a course';

  @override
  String get plannerGenerate => 'Build course';

  @override
  String get plannerTimeLabel => 'Time available';

  @override
  String get plannerMobilityLabel => 'Walking conditions';

  @override
  String get plannerMobilityAny => 'Stairs are fine';

  @override
  String get plannerMobilityAvoidStairs => 'Fewer stairs';

  @override
  String get plannerMobilityWheelchair => 'Wheelchair accessible only';

  @override
  String get plannerInterestLabel => 'Interests';

  @override
  String get plannerInterestPhoto => 'Photos & views';

  @override
  String get plannerInterestFood => 'Food & cafes';

  @override
  String get plannerInterestHistory => 'History & art';

  @override
  String get plannerInterestSea => 'Sea & walking';

  @override
  String get plannerInterestRest => 'Rest stops';

  @override
  String plannerResultSummary(int stops, int minutes, int metres) {
    return '$stops stops · about $minutes min · $metres m on foot';
  }

  @override
  String get plannerNoResult =>
      'No stops match these conditions. Try adjusting mobility or time';

  @override
  String get plannerNarrativeByAi =>
      'Written by AI. The course itself is decided by public data and rules';

  @override
  String get plannerNarrativeOff =>
      'Built from public data and rules only — no AI text used';

  @override
  String get plannerNarrativeFailed =>
      'Couldn\'t fetch the AI text. The course is ready to use as is';

  @override
  String plannerReasonMobility(int count) {
    return 'Excluded $count stops that do not match your walking conditions';
  }

  @override
  String get plannerReasonInterest =>
      'Prioritised stops matching your interests';

  @override
  String get plannerReasonVisitorProfile =>
      'Weighted by Busan tourism survey visitor patterns';

  @override
  String plannerReasonCrowd(int count) {
    return 'Lowered $count stops that are busy right now';
  }

  @override
  String plannerReasonPersona(String persona) {
    return 'Matched the \"$persona\" profile from the Busan Tourism Organization persona study';
  }

  @override
  String plannerReasonCityTourFree(String route, int minutes) {
    return 'Fitted to the $minutes-minute stop on the City Tour $route line';
  }

  @override
  String plannerReasonCityTourClosed(String days) {
    return 'The City Tour does not run today (closed $days)';
  }

  @override
  String plannerExcludedTitle(int count) {
    return 'See $count excluded stops';
  }

  @override
  String plannerExcludedMobility(int stairs) {
    return '$stairs stairs or a steep slope';
  }
}
