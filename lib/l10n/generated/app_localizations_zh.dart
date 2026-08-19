// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppL10nZh extends AppL10n {
  AppL10nZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'WayU';

  @override
  String get appTagline => '釜山巷弄漫游印章';

  @override
  String get languageSelectTitle => '请选择语言';

  @override
  String get languageNameKo => '한국어';

  @override
  String get languageNameZhHans => '简体中文';

  @override
  String get languageNameZhHant => '繁體中文';

  @override
  String get languageNameEn => 'English';

  @override
  String get continueLabel => '继续';

  @override
  String get regionListTitle => '选择目的地';

  @override
  String checkpointCount(int count) {
    return '$count 个打卡点';
  }

  @override
  String courseCount(int count) {
    return '$count 条路线';
  }

  @override
  String durationMinutes(int minutes) {
    return '约 $minutes 分钟';
  }

  @override
  String get coursesSectionTitle => '推荐路线';

  @override
  String get checkpointsSectionTitle => '打卡点';

  @override
  String get mapSectionTitle => '地图';

  @override
  String get mapBasemapMissing => '无法加载地图底图，仅显示打卡点位置';

  @override
  String get difficultyEasy => '轻松';

  @override
  String get difficultyNormal => '适中';

  @override
  String get difficultyHard => '有挑战';

  @override
  String get accessibilityStairs => '台阶';

  @override
  String get accessibilitySteep => '陡坡';

  @override
  String get accessibilityWheelchair => '无障碍通行';

  @override
  String crowdPeakLabel(String peak) {
    return '高峰时段 $peak';
  }

  @override
  String get offlineReadyNotice => '无需联网即可使用';

  @override
  String get dataAttribution => '数据来源：釜山广域市釜山名胜信息、韩国观光公社 TourAPI';

  @override
  String get seedCoordNotice => '坐标为实地核实前的估算值';

  @override
  String get checkinTitle => '打卡';

  @override
  String get checkinCameraPlaceholder => '请将摄像头朝向打卡点';

  @override
  String checkinDistanceMeters(int meters) {
    return '$meters 米';
  }

  @override
  String checkinAccuracyMeters(int meters) {
    return '定位精度 ±$meters 米';
  }

  @override
  String get checkinConfirmedGps => '打卡成功';

  @override
  String get checkinConfirmedQr => '已通过二维码打卡';

  @override
  String checkinTooFar(int radius) {
    return '请走到 $radius 米范围内';
  }

  @override
  String checkinGpsUnreliable(int meters) {
    return 'GPS 误差达 ±$meters 米，无法确认。请用二维码打卡';
  }

  @override
  String get checkinNoFix => '正在获取位置，也可以用二维码打卡';

  @override
  String get checkinQrUnrecognized => '这不是 WayU 的打卡二维码';

  @override
  String get checkinQrMismatch => '这是其他打卡点的二维码';

  @override
  String checkinQrIsForOther(String name) {
    return '这是$name的二维码';
  }

  @override
  String get checkinQrTitle => '二维码打卡';

  @override
  String get checkinQrScanButton => '扫描二维码';

  @override
  String get checkinLocationDenied => '没有定位权限也可以用二维码打卡';

  @override
  String get checkinLocationDeniedForever => '定位权限已被阻止。请在设置中开启，或用二维码打卡';

  @override
  String get checkinLocationServiceOff => '设备的定位服务已关闭，可以用二维码打卡';

  @override
  String get checkinNoCompass => '该设备无法读取方向，仅显示距离';

  @override
  String get checkinCameraDenied => '没有摄像头权限，请在设置中开启';

  @override
  String get checkinCameraUnsupported => '该设备不支持扫描二维码';

  @override
  String get checkinCameraError => '无法打开摄像头';

  @override
  String get checkinCameraPreparing => '正在准备摄像头…';

  @override
  String get checkinCameraUnavailable => '无法使用摄像头，仅显示距离与方向';

  @override
  String get checkinQrAimHint => '请将二维码对准框内';

  @override
  String get checkinArrived => '已到达';

  @override
  String get mapTapMarkerHint => '点击地点即可查看名称';

  @override
  String get mapCloseLabel => '关闭';

  @override
  String get stampCollected => '已获得印章';

  @override
  String get stampAlreadyHad => '这枚印章你已经拿过了';

  @override
  String get stampSaveFailed => '印章保存失败，请稍后再试';

  @override
  String get passportTitle => '印章护照';

  @override
  String get passportEmpty => '还没有印章。在打卡点打卡后就会集中显示在这里';

  @override
  String get passportCompletedBadge => '已完成';

  @override
  String get certificateTitle => '完成证书';

  @override
  String get certificateOpen => '查看完成证书';

  @override
  String get certificateOpenAll => '全区完成证书';

  @override
  String get certificateNotYet => '集齐全部打卡点后即可解锁证书';

  @override
  String get certificateShare => '分享';

  @override
  String get certificateCopyCaption => '复制文案';

  @override
  String get certificateCaptionCopied => '文案已复制';

  @override
  String get certificateShareFailed => '分享失败，请改用复制文案';

  @override
  String get certificateIssuer => 'WayU · 釜山巷弄漫游印章';

  @override
  String passportProgress(int collected, int total) {
    return '已获得 $collected/$total';
  }

  @override
  String certificateStampCount(int count) {
    return '集齐 $count 枚印章';
  }

  @override
  String certificateIssuedOn(String date) {
    return '$date 完成';
  }

  @override
  String shareCaptionBody(String region, int count) {
    return '在釜山$region集齐了 $count 枚印章！';
  }

  @override
  String shareCaptionCourseBody(String region, String course, int count) {
    return '在釜山$region走完了$course，集齐 $count 枚印章！';
  }

  @override
  String shareChannelHint(String channels) {
    return '可以在分享面板里选择 $channels';
  }

  @override
  String get guideSectionTitle => '文化观光解说';

  @override
  String get guideLangOk => '可以用你的语言获得现场解说';

  @override
  String get guideLangNo => '此处不提供该语言的解说，请使用本应用的四语解说';

  @override
  String get guideNone => '本区域没有文化观光解说员之家，本应用提供四种语言的解说';

  @override
  String get guideSourceNote => '数据来源：釜山观光公社 文化观光解说员之家';

  @override
  String guideDistance(int metres) {
    return '距离 $metres 米';
  }

  @override
  String guideHours(String start, String end) {
    return '开放 $start~$end';
  }

  @override
  String guideClosed(String days) {
    return '休息日 $days';
  }

  @override
  String get plannerTitle => '生成路线';

  @override
  String get plannerGenerate => '生成路线';

  @override
  String get plannerTimeLabel => '可用时间';

  @override
  String get plannerMobilityLabel => '步行条件';

  @override
  String get plannerMobilityAny => '台阶没问题';

  @override
  String get plannerMobilityAvoidStairs => '尽量少台阶';

  @override
  String get plannerMobilityWheelchair => '仅无障碍通行';

  @override
  String get plannerInterestLabel => '兴趣';

  @override
  String get plannerInterestPhoto => '拍照·观景';

  @override
  String get plannerInterestFood => '美食·咖啡';

  @override
  String get plannerInterestHistory => '历史·艺术';

  @override
  String get plannerInterestSea => '大海·散步';

  @override
  String get plannerInterestRest => '休息处';

  @override
  String plannerResultSummary(int stops, int minutes, int metres) {
    return '$stops 处 · 约 $minutes 分钟 · 步行 $metres 米';
  }

  @override
  String get plannerNoResult => '没有符合条件的打卡点，请调整步行条件或时间';

  @override
  String get plannerNarrativeByAi => '此段说明由 AI 生成。路线本身由公共数据与规则决定';

  @override
  String get plannerNarrativeOff => '本路线仅由公共数据与规则生成，未使用 AI 文案';

  @override
  String get plannerNarrativeFailed => '未能获取 AI 文案，路线仍可照常使用';

  @override
  String plannerReasonMobility(int count) {
    return '已排除不符合步行条件的 $count 处';
  }

  @override
  String get plannerReasonInterest => '已优先安排符合你兴趣的打卡点';

  @override
  String get plannerReasonVisitorProfile => '已参考釜山观光实态调查的访客倾向';

  @override
  String plannerReasonCrowd(int count) {
    return '已降低当前拥挤的 $count 处的顺序';
  }

  @override
  String plannerReasonPersona(String persona) {
    return '参考了釜山观光公社游客画像分析中的“$persona”倾向';
  }

  @override
  String plannerReasonCityTourFree(String route, int minutes) {
    return '已按釜山城市观光巴士$route的$minutes分钟自由活动时间安排';
  }

  @override
  String plannerReasonCityTourClosed(String days) {
    return '今天城市观光巴士停运（休息日 $days）';
  }

  @override
  String plannerExcludedTitle(int count) {
    return '查看被排除的 $count 处';
  }

  @override
  String plannerExcludedMobility(int stairs) {
    return '$stairs 级台阶或陡坡';
  }
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppL10nZhHant extends AppL10nZh {
  AppL10nZhHant() : super('zh_Hant');

  @override
  String get appName => 'WayU';

  @override
  String get appTagline => '釜山巷弄漫遊集章';

  @override
  String get languageSelectTitle => '請選擇語言';

  @override
  String get languageNameKo => '한국어';

  @override
  String get languageNameZhHans => '简体中文';

  @override
  String get languageNameZhHant => '繁體中文';

  @override
  String get languageNameEn => 'English';

  @override
  String get continueLabel => '繼續';

  @override
  String get regionListTitle => '選擇目的地';

  @override
  String checkpointCount(int count) {
    return '$count 個打卡點';
  }

  @override
  String courseCount(int count) {
    return '$count 條路線';
  }

  @override
  String durationMinutes(int minutes) {
    return '約 $minutes 分鐘';
  }

  @override
  String get coursesSectionTitle => '推薦路線';

  @override
  String get checkpointsSectionTitle => '打卡點';

  @override
  String get mapSectionTitle => '地圖';

  @override
  String get mapBasemapMissing => '無法載入地圖底圖，僅顯示打卡點位置';

  @override
  String get difficultyEasy => '輕鬆';

  @override
  String get difficultyNormal => '適中';

  @override
  String get difficultyHard => '有挑戰';

  @override
  String get accessibilityStairs => '階梯';

  @override
  String get accessibilitySteep => '陡坡';

  @override
  String get accessibilityWheelchair => '無障礙通行';

  @override
  String crowdPeakLabel(String peak) {
    return '尖峰時段 $peak';
  }

  @override
  String get offlineReadyNotice => '免網路也能使用';

  @override
  String get dataAttribution => '資料來源：釜山廣域市釜山名勝資訊、韓國觀光公社 TourAPI';

  @override
  String get seedCoordNotice => '座標為實地查證前的估算值';

  @override
  String get checkinTitle => '打卡';

  @override
  String get checkinCameraPlaceholder => '請將相機鏡頭朝向打卡點';

  @override
  String checkinDistanceMeters(int meters) {
    return '$meters 公尺';
  }

  @override
  String checkinAccuracyMeters(int meters) {
    return '定位精確度 ±$meters 公尺';
  }

  @override
  String get checkinConfirmedGps => '打卡成功';

  @override
  String get checkinConfirmedQr => '已透過 QR Code 打卡';

  @override
  String checkinTooFar(int radius) {
    return '請走到 $radius 公尺範圍內';
  }

  @override
  String checkinGpsUnreliable(int meters) {
    return 'GPS 誤差達 ±$meters 公尺，無法確認。請改用 QR Code 打卡';
  }

  @override
  String get checkinNoFix => '正在取得位置，也可以用 QR Code 打卡';

  @override
  String get checkinQrUnrecognized => '這不是 WayU 的打卡 QR Code';

  @override
  String get checkinQrMismatch => '這是其他打卡點的 QR Code';

  @override
  String checkinQrIsForOther(String name) {
    return '這是$name的 QR Code';
  }

  @override
  String get checkinQrTitle => 'QR Code 打卡';

  @override
  String get checkinQrScanButton => '掃描 QR Code';

  @override
  String get checkinLocationDenied => '沒有定位權限也能用 QR Code 打卡';

  @override
  String get checkinLocationDeniedForever => '定位權限已被封鎖。請在設定中開啟，或改用 QR Code 打卡';

  @override
  String get checkinLocationServiceOff => '這台裝置的定位服務已關閉，可以用 QR Code 打卡';

  @override
  String get checkinNoCompass => '這台裝置無法讀取方向，僅顯示距離';

  @override
  String get checkinCameraDenied => '沒有相機權限，請在設定中開啟';

  @override
  String get checkinCameraUnsupported => '這台裝置不支援掃描 QR Code';

  @override
  String get checkinCameraError => '無法開啟相機';

  @override
  String get checkinCameraPreparing => '正在啟動相機…';

  @override
  String get checkinCameraUnavailable => '無法使用相機，僅顯示距離與方向';

  @override
  String get checkinQrAimHint => '請將 QR Code 對準框內';

  @override
  String get checkinArrived => '已抵達';

  @override
  String get mapTapMarkerHint => '點選地點即可查看名稱';

  @override
  String get mapCloseLabel => '關閉';

  @override
  String get stampCollected => '已獲得印章';

  @override
  String get stampAlreadyHad => '這枚印章你已經拿過了';

  @override
  String get stampSaveFailed => '印章儲存失敗，請稍後再試';

  @override
  String get passportTitle => '印章護照';

  @override
  String get passportEmpty => '還沒有印章。在打卡點打卡後就會集中顯示在這裡';

  @override
  String get passportCompletedBadge => '已完成';

  @override
  String get certificateTitle => '完成證書';

  @override
  String get certificateOpen => '查看完成證書';

  @override
  String get certificateOpenAll => '全區完成證書';

  @override
  String get certificateNotYet => '蒐集完所有打卡點即可解鎖證書';

  @override
  String get certificateShare => '分享';

  @override
  String get certificateCopyCaption => '複製文案';

  @override
  String get certificateCaptionCopied => '文案已複製';

  @override
  String get certificateShareFailed => '分享失敗，請改用複製文案';

  @override
  String get certificateIssuer => 'WayU · 釜山巷弄漫遊集章';

  @override
  String passportProgress(int collected, int total) {
    return '已獲得 $collected/$total';
  }

  @override
  String certificateStampCount(int count) {
    return '蒐集 $count 枚印章';
  }

  @override
  String certificateIssuedOn(String date) {
    return '$date 完成';
  }

  @override
  String shareCaptionBody(String region, int count) {
    return '在釜山$region蒐集到 $count 枚印章！';
  }

  @override
  String shareCaptionCourseBody(String region, String course, int count) {
    return '在釜山$region走完了$course，蒐集 $count 枚印章！';
  }

  @override
  String shareChannelHint(String channels) {
    return '可以在分享面板中選擇 $channels';
  }

  @override
  String get guideSectionTitle => '文化觀光解說';

  @override
  String get guideLangOk => '可以用你的語言獲得現場解說';

  @override
  String get guideLangNo => '此處不提供該語言的解說，請改用本應用的四語解說';

  @override
  String get guideNone => '本區域沒有文化觀光解說員之家，本應用提供四種語言的解說';

  @override
  String get guideSourceNote => '資料來源：釜山觀光公社 文化觀光解說員之家';

  @override
  String guideDistance(int metres) {
    return '距離 $metres 公尺';
  }

  @override
  String guideHours(String start, String end) {
    return '開放 $start~$end';
  }

  @override
  String guideClosed(String days) {
    return '休息日 $days';
  }

  @override
  String get plannerTitle => '產生路線';

  @override
  String get plannerGenerate => '產生路線';

  @override
  String get plannerTimeLabel => '可用時間';

  @override
  String get plannerMobilityLabel => '步行條件';

  @override
  String get plannerMobilityAny => '階梯沒問題';

  @override
  String get plannerMobilityAvoidStairs => '盡量少階梯';

  @override
  String get plannerMobilityWheelchair => '僅無障礙通行';

  @override
  String get plannerInterestLabel => '興趣';

  @override
  String get plannerInterestPhoto => '拍照·觀景';

  @override
  String get plannerInterestFood => '美食·咖啡';

  @override
  String get plannerInterestHistory => '歷史·藝術';

  @override
  String get plannerInterestSea => '大海·散步';

  @override
  String get plannerInterestRest => '休息處';

  @override
  String plannerResultSummary(int stops, int minutes, int metres) {
    return '$stops 處 · 約 $minutes 分鐘 · 步行 $metres 公尺';
  }

  @override
  String get plannerNoResult => '沒有符合條件的打卡點，請調整步行條件或時間';

  @override
  String get plannerNarrativeByAi => '這段說明由 AI 產生。路線本身由公共資料與規則決定';

  @override
  String get plannerNarrativeOff => '本路線僅由公共資料與規則產生，未使用 AI 文案';

  @override
  String get plannerNarrativeFailed => '未能取得 AI 文案，路線仍可照常使用';

  @override
  String plannerReasonMobility(int count) {
    return '已排除不符合步行條件的 $count 處';
  }

  @override
  String get plannerReasonInterest => '已優先安排符合你興趣的打卡點';

  @override
  String get plannerReasonVisitorProfile => '已參考釜山觀光實態調查的訪客傾向';

  @override
  String plannerReasonCrowd(int count) {
    return '已降低目前擁擠的 $count 處的順序';
  }

  @override
  String plannerReasonPersona(String persona) {
    return '參考了釜山觀光公社旅客輪廓分析中的「$persona」傾向';
  }

  @override
  String plannerReasonCityTourFree(String route, int minutes) {
    return '已依釜山城市觀光巴士$route的$minutes分鐘自由活動時間安排';
  }

  @override
  String plannerReasonCityTourClosed(String days) {
    return '今天城市觀光巴士停駛（休息日 $days）';
  }

  @override
  String plannerExcludedTitle(int count) {
    return '查看被排除的 $count 處';
  }

  @override
  String plannerExcludedMobility(int stairs) {
    return '$stairs 階階梯或陡坡';
  }
}
