import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 공유 결과. **throw하지 않는다** — 공유 실패로 인증서 화면이 깨지면 안 된다.
enum ShareOutcome { shared, copied, failed }

/// 시스템 공유 시트와 클립보드에 대한 얇은 경계.
///
/// **왜 인터페이스를 두는가**: `share_plus`와 `path_provider`는 플랫폼 채널을
/// 타므로 위젯 테스트에서 그대로 부르면 MissingPluginException이 난다.
/// 화면은 이 타입에만 의존하고 테스트는 기록용 구현을 끼운다.
abstract class ShareService {
  /// PNG 한 장 + 캡션을 시스템 공유 시트로 넘긴다.
  Future<ShareOutcome> shareImage({
    required Uint8List png,
    required String fileName,
    required String caption,
  });

  /// 캡션만 클립보드에 넣는다 — 공유 시트가 캡션을 함께 넘기지 못하는 앱
  /// (인스타그램·샤오홍슈 등)에서 사용자가 직접 붙여넣을 수 있게.
  Future<ShareOutcome> copyCaption(String caption);
}

class SystemShareService implements ShareService {
  const SystemShareService();

  @override
  Future<ShareOutcome> shareImage({
    required Uint8List png,
    required String fileName,
    required String caption,
  }) async {
    try {
      // 임시 폴더를 쓴다 — 인증서는 언제든 다시 만들 수 있으므로 보관하지 않는다.
      final Directory dir = await getTemporaryDirectory();
      final File file = File('${dir.path}/$fileName');
      await file.writeAsBytes(png, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          text: caption,
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
        ),
      );
      return ShareOutcome.shared;
    } catch (_) {
      // 플러그인 부재·사용자 취소·파일 쓰기 실패를 모두 흡수한다.
      return ShareOutcome.failed;
    }
  }

  @override
  Future<ShareOutcome> copyCaption(String caption) async {
    try {
      await Clipboard.setData(ClipboardData(text: caption));
      return ShareOutcome.copied;
    } catch (_) {
      return ShareOutcome.failed;
    }
  }
}

final Provider<ShareService> shareServiceProvider = Provider<ShareService>(
  (Ref ref) => const SystemShareService(),
);
