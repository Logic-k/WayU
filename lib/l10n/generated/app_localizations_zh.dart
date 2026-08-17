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
}
