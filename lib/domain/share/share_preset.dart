import 'package:wayu/core/locale/app_locale.dart';

/// 로케일별 공유 프리셋. **순수 Dart**(Flutter 임포트 금지).
///
/// **개별 SNS SDK를 넣지 않는다**(규칙 1·8). 여기 담긴 것은 "그 지역 사용자가
/// 실제로 쓰는 앱 이름"과 "그 언어권에서 통하는 해시태그"뿐이고, 실제 전송은
/// 시스템 공유 시트가 한다. 위챗·샤오홍슈 SDK는 등록·심사·비용이 붙는다.
///
/// 채널 이름은 **고유명사라서 번역하지 않는다** — ARB에 넣지 않는 이유다.
class SharePreset {
  const SharePreset({required this.channels, required this.hashtags});

  /// 공유 시트에서 찾으라고 안내할 앱 이름. 앞의 것이 1순위다.
  final List<String> channels;

  /// 캡션 끝에 붙일 해시태그. 언어권마다 검색되는 태그가 다르다.
  final List<String> hashtags;

  /// 캡션 = 본문 + 해시태그. 본문은 화면에서 로케일 문자열로 만들어 넘긴다.
  String caption(String body) =>
      hashtags.isEmpty ? body : '$body\n\n${hashtags.join(' ')}';

  static SharePreset of(AppLocale locale) => switch (locale) {
    // 국내: 인스타그램 + 카카오톡
    AppLocale.ko => const SharePreset(
      channels: <String>['Instagram', '카카오톡'],
      hashtags: <String>['#부산여행', '#흰여울문화마을', '#감천문화마을', '#WayU'],
    ),
    // 중국 본토 FIT: 위챗 + 샤오홍슈. 본토에서 인스타그램은 접속되지 않는다.
    AppLocale.zhHans => const SharePreset(
      channels: <String>['微信', '小红书'],
      hashtags: <String>['#釜山自由行', '#白浅滩文化村', '#甘川文化村', '#WayU'],
    ),
    // 대만·홍콩 FIT: 인스타그램 + 스레드. 위챗·샤오홍슈는 주 채널이 아니다.
    AppLocale.zhHant => const SharePreset(
      channels: <String>['Instagram', 'Threads'],
      hashtags: <String>['#釜山自由行', '#白淺灘文化村', '#甘川文化村', '#WayU'],
    ),
    AppLocale.en => const SharePreset(
      channels: <String>['Instagram', 'Threads'],
      hashtags: <String>['#Busan', '#BusanTravel', '#WayU'],
    ),
  };
}
