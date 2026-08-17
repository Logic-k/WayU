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
}
