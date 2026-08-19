import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// 앱 이름. 모든 로케일에서 동일하게 유지한다.
  ///
  /// In ko, this message translates to:
  /// **'WayU'**
  String get appName;

  /// 언어 선택 화면의 부제
  ///
  /// In ko, this message translates to:
  /// **'부산 골목여행 스탬프'**
  String get appTagline;

  /// 첫 화면 제목. 각 로케일 자국어로 표기
  ///
  /// In ko, this message translates to:
  /// **'언어를 선택하세요'**
  String get languageSelectTitle;

  /// 언어 이름은 로케일과 무관하게 항상 자국어 표기(endonym) — 번역하지 않는다.
  ///
  /// In ko, this message translates to:
  /// **'한국어'**
  String get languageNameKo;

  /// No description provided for @languageNameZhHans.
  ///
  /// In ko, this message translates to:
  /// **'简体中文'**
  String get languageNameZhHans;

  /// No description provided for @languageNameZhHant.
  ///
  /// In ko, this message translates to:
  /// **'繁體中文'**
  String get languageNameZhHant;

  /// No description provided for @languageNameEn.
  ///
  /// In ko, this message translates to:
  /// **'English'**
  String get languageNameEn;

  /// No description provided for @continueLabel.
  ///
  /// In ko, this message translates to:
  /// **'계속'**
  String get continueLabel;

  /// 지역 목록 화면 제목
  ///
  /// In ko, this message translates to:
  /// **'여행지 선택'**
  String get regionListTitle;

  /// 지역 카드의 체크포인트 수
  ///
  /// In ko, this message translates to:
  /// **'{count}개 체크포인트'**
  String checkpointCount(int count);

  /// No description provided for @courseCount.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 코스'**
  String courseCount(int count);

  /// No description provided for @durationMinutes.
  ///
  /// In ko, this message translates to:
  /// **'약 {minutes}분'**
  String durationMinutes(int minutes);

  /// No description provided for @coursesSectionTitle.
  ///
  /// In ko, this message translates to:
  /// **'추천 코스'**
  String get coursesSectionTitle;

  /// No description provided for @checkpointsSectionTitle.
  ///
  /// In ko, this message translates to:
  /// **'체크포인트'**
  String get checkpointsSectionTitle;

  /// 오프라인 지도 화면 진입 버튼
  ///
  /// In ko, this message translates to:
  /// **'지도'**
  String get mapSectionTitle;

  /// No description provided for @mapBasemapMissing.
  ///
  /// In ko, this message translates to:
  /// **'지도 배경을 불러올 수 없어 지점 위치만 표시합니다'**
  String get mapBasemapMissing;

  /// No description provided for @difficultyEasy.
  ///
  /// In ko, this message translates to:
  /// **'쉬움'**
  String get difficultyEasy;

  /// No description provided for @difficultyNormal.
  ///
  /// In ko, this message translates to:
  /// **'보통'**
  String get difficultyNormal;

  /// No description provided for @difficultyHard.
  ///
  /// In ko, this message translates to:
  /// **'어려움'**
  String get difficultyHard;

  /// No description provided for @accessibilityStairs.
  ///
  /// In ko, this message translates to:
  /// **'계단'**
  String get accessibilityStairs;

  /// No description provided for @accessibilitySteep.
  ///
  /// In ko, this message translates to:
  /// **'급경사'**
  String get accessibilitySteep;

  /// No description provided for @accessibilityWheelchair.
  ///
  /// In ko, this message translates to:
  /// **'휠체어 접근 가능'**
  String get accessibilityWheelchair;

  /// No description provided for @crowdPeakLabel.
  ///
  /// In ko, this message translates to:
  /// **'혼잡 시간대 {peak}'**
  String crowdPeakLabel(String peak);

  /// 오프라인 동작(규칙 6)을 사용자에게 알리는 배너
  ///
  /// In ko, this message translates to:
  /// **'네트워크 없이 사용할 수 있습니다'**
  String get offlineReadyNotice;

  /// 공공데이터 출처 표기. 지도 저작자표시는 M3에서 별도 추가
  ///
  /// In ko, this message translates to:
  /// **'출처: 부산광역시 부산명소정보, 한국관광공사 TourAPI'**
  String get dataAttribution;

  /// coordSource=estimate 인 체크포인트에 표시
  ///
  /// In ko, this message translates to:
  /// **'좌표는 현장 검증 전 추정값입니다'**
  String get seedCoordNotice;

  /// No description provided for @checkinTitle.
  ///
  /// In ko, this message translates to:
  /// **'체크인'**
  String get checkinTitle;

  /// 라이트 AR 프리뷰 자리. 카메라가 없거나 권한이 없을 때도 남는다
  ///
  /// In ko, this message translates to:
  /// **'카메라를 체크포인트 방향으로 비춰 주세요'**
  String get checkinCameraPlaceholder;

  /// No description provided for @checkinDistanceMeters.
  ///
  /// In ko, this message translates to:
  /// **'{meters}m'**
  String checkinDistanceMeters(int meters);

  /// No description provided for @checkinAccuracyMeters.
  ///
  /// In ko, this message translates to:
  /// **'위치 정확도 ±{meters}m'**
  String checkinAccuracyMeters(int meters);

  /// No description provided for @checkinConfirmedGps.
  ///
  /// In ko, this message translates to:
  /// **'체크인 완료'**
  String get checkinConfirmedGps;

  /// No description provided for @checkinConfirmedQr.
  ///
  /// In ko, this message translates to:
  /// **'QR로 체크인 완료'**
  String get checkinConfirmedQr;

  /// No description provided for @checkinTooFar.
  ///
  /// In ko, this message translates to:
  /// **'{radius}m 안까지 다가가 주세요'**
  String checkinTooFar(int radius);

  /// 규칙 5의 핵심 안내 — 골목에서 가장 자주 나오는 상태
  ///
  /// In ko, this message translates to:
  /// **'GPS 오차가 ±{meters}m로 커서 확인할 수 없습니다. QR로 체크인해 주세요'**
  String checkinGpsUnreliable(int meters);

  /// No description provided for @checkinNoFix.
  ///
  /// In ko, this message translates to:
  /// **'위치를 찾는 중입니다. QR로도 체크인할 수 있습니다'**
  String get checkinNoFix;

  /// No description provided for @checkinQrUnrecognized.
  ///
  /// In ko, this message translates to:
  /// **'WayU 체크인 QR이 아닙니다'**
  String get checkinQrUnrecognized;

  /// No description provided for @checkinQrMismatch.
  ///
  /// In ko, this message translates to:
  /// **'다른 체크포인트의 QR입니다'**
  String get checkinQrMismatch;

  /// No description provided for @checkinQrIsForOther.
  ///
  /// In ko, this message translates to:
  /// **'{name}의 QR입니다'**
  String checkinQrIsForOther(String name);

  /// No description provided for @checkinQrTitle.
  ///
  /// In ko, this message translates to:
  /// **'QR 체크인'**
  String get checkinQrTitle;

  /// No description provided for @checkinQrScanButton.
  ///
  /// In ko, this message translates to:
  /// **'QR 스캔하기'**
  String get checkinQrScanButton;

  /// No description provided for @checkinLocationDenied.
  ///
  /// In ko, this message translates to:
  /// **'위치 권한이 없어도 QR로 체크인할 수 있습니다'**
  String get checkinLocationDenied;

  /// No description provided for @checkinLocationDeniedForever.
  ///
  /// In ko, this message translates to:
  /// **'위치 권한이 차단되어 있습니다. 설정에서 허용하거나 QR로 체크인해 주세요'**
  String get checkinLocationDeniedForever;

  /// No description provided for @checkinLocationServiceOff.
  ///
  /// In ko, this message translates to:
  /// **'기기의 위치 서비스가 꺼져 있습니다. QR로 체크인할 수 있습니다'**
  String get checkinLocationServiceOff;

  /// No description provided for @checkinNoCompass.
  ///
  /// In ko, this message translates to:
  /// **'이 기기에서는 방향을 읽을 수 없어 거리만 안내합니다'**
  String get checkinNoCompass;

  /// No description provided for @checkinCameraDenied.
  ///
  /// In ko, this message translates to:
  /// **'카메라 권한이 없습니다. 설정에서 허용해 주세요'**
  String get checkinCameraDenied;

  /// No description provided for @checkinCameraUnsupported.
  ///
  /// In ko, this message translates to:
  /// **'이 기기에서는 QR 스캔을 지원하지 않습니다'**
  String get checkinCameraUnsupported;

  /// No description provided for @checkinCameraError.
  ///
  /// In ko, this message translates to:
  /// **'카메라를 열 수 없습니다'**
  String get checkinCameraError;

  /// No description provided for @checkinCameraPreparing.
  ///
  /// In ko, this message translates to:
  /// **'카메라를 준비하고 있습니다…'**
  String get checkinCameraPreparing;

  /// No description provided for @checkinCameraUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'카메라를 쓸 수 없어 거리와 방향만 안내합니다'**
  String get checkinCameraUnavailable;

  /// No description provided for @checkinQrAimHint.
  ///
  /// In ko, this message translates to:
  /// **'QR을 사각형 안에 맞춰 주세요'**
  String get checkinQrAimHint;

  /// No description provided for @checkinArrived.
  ///
  /// In ko, this message translates to:
  /// **'도착했습니다'**
  String get checkinArrived;

  /// No description provided for @mapTapMarkerHint.
  ///
  /// In ko, this message translates to:
  /// **'지점을 누르면 이름이 보입니다'**
  String get mapTapMarkerHint;

  /// No description provided for @mapCloseLabel.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get mapCloseLabel;

  /// No description provided for @stampCollected.
  ///
  /// In ko, this message translates to:
  /// **'스탬프를 획득했습니다'**
  String get stampCollected;

  /// No description provided for @stampAlreadyHad.
  ///
  /// In ko, this message translates to:
  /// **'이미 획득한 스탬프입니다'**
  String get stampAlreadyHad;

  /// No description provided for @stampSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'스탬프를 저장하지 못했습니다. 잠시 후 다시 시도해 주세요'**
  String get stampSaveFailed;

  /// No description provided for @passportTitle.
  ///
  /// In ko, this message translates to:
  /// **'스탬프 여권'**
  String get passportTitle;

  /// No description provided for @passportEmpty.
  ///
  /// In ko, this message translates to:
  /// **'아직 스탬프가 없습니다. 체크포인트에서 체크인하면 여기에 쌓입니다'**
  String get passportEmpty;

  /// No description provided for @passportCompletedBadge.
  ///
  /// In ko, this message translates to:
  /// **'완주'**
  String get passportCompletedBadge;

  /// No description provided for @certificateTitle.
  ///
  /// In ko, this message translates to:
  /// **'완주 인증서'**
  String get certificateTitle;

  /// No description provided for @certificateOpen.
  ///
  /// In ko, this message translates to:
  /// **'완주 인증서 보기'**
  String get certificateOpen;

  /// No description provided for @certificateOpenAll.
  ///
  /// In ko, this message translates to:
  /// **'지역 전체 완주 인증서'**
  String get certificateOpenAll;

  /// No description provided for @certificateNotYet.
  ///
  /// In ko, this message translates to:
  /// **'모든 지점을 모으면 인증서가 열립니다'**
  String get certificateNotYet;

  /// No description provided for @certificateShare.
  ///
  /// In ko, this message translates to:
  /// **'공유하기'**
  String get certificateShare;

  /// No description provided for @certificateCopyCaption.
  ///
  /// In ko, this message translates to:
  /// **'캡션 복사'**
  String get certificateCopyCaption;

  /// No description provided for @certificateCaptionCopied.
  ///
  /// In ko, this message translates to:
  /// **'캡션을 복사했습니다'**
  String get certificateCaptionCopied;

  /// No description provided for @certificateShareFailed.
  ///
  /// In ko, this message translates to:
  /// **'공유하지 못했습니다. 캡션 복사를 써 주세요'**
  String get certificateShareFailed;

  /// No description provided for @certificateIssuer.
  ///
  /// In ko, this message translates to:
  /// **'WayU · 부산 골목여행 스탬프'**
  String get certificateIssuer;

  /// No description provided for @passportProgress.
  ///
  /// In ko, this message translates to:
  /// **'{collected}/{total} 획득'**
  String passportProgress(int collected, int total);

  /// No description provided for @certificateStampCount.
  ///
  /// In ko, this message translates to:
  /// **'스탬프 {count}개 완주'**
  String certificateStampCount(int count);

  /// No description provided for @certificateIssuedOn.
  ///
  /// In ko, this message translates to:
  /// **'{date} 완주'**
  String certificateIssuedOn(String date);

  /// No description provided for @shareCaptionBody.
  ///
  /// In ko, this message translates to:
  /// **'부산 {region}에서 스탬프 {count}개를 모두 모았습니다!'**
  String shareCaptionBody(String region, int count);

  /// No description provided for @shareCaptionCourseBody.
  ///
  /// In ko, this message translates to:
  /// **'부산 {region}의 {course}를 완주하고 스탬프 {count}개를 모았습니다!'**
  String shareCaptionCourseBody(String region, String course, int count);

  /// No description provided for @shareChannelHint.
  ///
  /// In ko, this message translates to:
  /// **'공유 시트에서 {channels}를 골라 보세요'**
  String shareChannelHint(String channels);

  /// No description provided for @guideSectionTitle.
  ///
  /// In ko, this message translates to:
  /// **'문화관광해설'**
  String get guideSectionTitle;

  /// No description provided for @guideLangOk.
  ///
  /// In ko, this message translates to:
  /// **'내 언어로 해설을 받을 수 있습니다'**
  String get guideLangOk;

  /// No description provided for @guideLangNo.
  ///
  /// In ko, this message translates to:
  /// **'이 언어의 해설은 제공되지 않습니다. 앱의 4개 언어 해설을 이용해 주세요'**
  String get guideLangNo;

  /// No description provided for @guideNone.
  ///
  /// In ko, this message translates to:
  /// **'이 지역에는 문화관광해설사의 집이 없습니다. 앱이 4개 언어 해설을 제공합니다'**
  String get guideNone;

  /// No description provided for @guideSourceNote.
  ///
  /// In ko, this message translates to:
  /// **'출처: 부산관광공사 문화관광해설사의 집'**
  String get guideSourceNote;

  /// No description provided for @guideDistance.
  ///
  /// In ko, this message translates to:
  /// **'{metres}m 거리'**
  String guideDistance(int metres);

  /// No description provided for @guideHours.
  ///
  /// In ko, this message translates to:
  /// **'운영 {start}~{end}'**
  String guideHours(String start, String end);

  /// No description provided for @guideClosed.
  ///
  /// In ko, this message translates to:
  /// **'휴무 {days}'**
  String guideClosed(String days);

  /// No description provided for @plannerTitle.
  ///
  /// In ko, this message translates to:
  /// **'코스 만들기'**
  String get plannerTitle;

  /// No description provided for @plannerGenerate.
  ///
  /// In ko, this message translates to:
  /// **'코스 만들기'**
  String get plannerGenerate;

  /// No description provided for @plannerTimeLabel.
  ///
  /// In ko, this message translates to:
  /// **'쓸 수 있는 시간'**
  String get plannerTimeLabel;

  /// No description provided for @plannerMobilityLabel.
  ///
  /// In ko, this message translates to:
  /// **'보행 조건'**
  String get plannerMobilityLabel;

  /// No description provided for @plannerMobilityAny.
  ///
  /// In ko, this message translates to:
  /// **'계단 괜찮아요'**
  String get plannerMobilityAny;

  /// No description provided for @plannerMobilityAvoidStairs.
  ///
  /// In ko, this message translates to:
  /// **'계단은 적게'**
  String get plannerMobilityAvoidStairs;

  /// No description provided for @plannerMobilityWheelchair.
  ///
  /// In ko, this message translates to:
  /// **'휠체어로 갈 수 있는 곳'**
  String get plannerMobilityWheelchair;

  /// No description provided for @plannerInterestLabel.
  ///
  /// In ko, this message translates to:
  /// **'관심사'**
  String get plannerInterestLabel;

  /// No description provided for @plannerInterestPhoto.
  ///
  /// In ko, this message translates to:
  /// **'사진·전망'**
  String get plannerInterestPhoto;

  /// No description provided for @plannerInterestFood.
  ///
  /// In ko, this message translates to:
  /// **'먹거리·카페'**
  String get plannerInterestFood;

  /// No description provided for @plannerInterestHistory.
  ///
  /// In ko, this message translates to:
  /// **'역사·예술'**
  String get plannerInterestHistory;

  /// No description provided for @plannerInterestSea.
  ///
  /// In ko, this message translates to:
  /// **'바다·산책'**
  String get plannerInterestSea;

  /// No description provided for @plannerInterestRest.
  ///
  /// In ko, this message translates to:
  /// **'쉼터'**
  String get plannerInterestRest;

  /// No description provided for @plannerResultSummary.
  ///
  /// In ko, this message translates to:
  /// **'{stops}곳 · 약 {minutes}분 · 걷는 거리 {metres}m'**
  String plannerResultSummary(int stops, int minutes, int metres);

  /// No description provided for @plannerNoResult.
  ///
  /// In ko, this message translates to:
  /// **'조건에 맞는 지점이 없습니다. 보행 조건이나 시간을 조정해 보세요'**
  String get plannerNoResult;

  /// No description provided for @plannerNarrativeByAi.
  ///
  /// In ko, this message translates to:
  /// **'AI가 붙인 설명입니다. 코스 자체는 공공데이터와 규칙으로 정해집니다'**
  String get plannerNarrativeByAi;

  /// No description provided for @plannerNarrativeOff.
  ///
  /// In ko, this message translates to:
  /// **'AI 설명문 없이 공공데이터와 규칙만으로 만든 코스입니다'**
  String get plannerNarrativeOff;

  /// No description provided for @plannerNarrativeFailed.
  ///
  /// In ko, this message translates to:
  /// **'AI 설명문을 받지 못했습니다. 코스는 그대로 쓸 수 있습니다'**
  String get plannerNarrativeFailed;

  /// No description provided for @plannerReasonMobility.
  ///
  /// In ko, this message translates to:
  /// **'보행 조건에 맞지 않는 {count}곳을 제외했습니다'**
  String plannerReasonMobility(int count);

  /// No description provided for @plannerReasonInterest.
  ///
  /// In ko, this message translates to:
  /// **'선택한 관심사에 맞는 지점을 앞세웠습니다'**
  String get plannerReasonInterest;

  /// No description provided for @plannerReasonVisitorProfile.
  ///
  /// In ko, this message translates to:
  /// **'부산 관광실태조사의 방문 성향을 반영했습니다'**
  String get plannerReasonVisitorProfile;

  /// No description provided for @plannerReasonCrowd.
  ///
  /// In ko, this message translates to:
  /// **'지금 혼잡한 {count}곳의 순서를 낮췄습니다'**
  String plannerReasonCrowd(int count);

  /// No description provided for @plannerReasonPersona.
  ///
  /// In ko, this message translates to:
  /// **'부산관광공사 페르소나 분석의 \'{persona}\' 성향을 반영했습니다'**
  String plannerReasonPersona(String persona);

  /// No description provided for @plannerReasonCityTourFree.
  ///
  /// In ko, this message translates to:
  /// **'부산관광공사 시티투어 {route} 자유시간 {minutes}분에 맞췄습니다'**
  String plannerReasonCityTourFree(String route, int minutes);

  /// No description provided for @plannerReasonCityTourClosed.
  ///
  /// In ko, this message translates to:
  /// **'오늘은 시티투어가 쉽니다 (휴무 {days})'**
  String plannerReasonCityTourClosed(String days);

  /// No description provided for @plannerExcludedTitle.
  ///
  /// In ko, this message translates to:
  /// **'제외된 {count}곳 보기'**
  String plannerExcludedTitle(int count);

  /// No description provided for @plannerExcludedMobility.
  ///
  /// In ko, this message translates to:
  /// **'계단 {stairs}개 또는 급경사'**
  String plannerExcludedMobility(int stairs);
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppL10nZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
    case 'ko':
      return AppL10nKo();
    case 'zh':
      return AppL10nZh();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
