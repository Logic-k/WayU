import 'package:wayu/domain/models/schema_version.dart';

/// 체크포인트 QR에 담기는 페이로드: `wayu:v1:<regionId>:<checkpointId>`
///
/// 순수 Dart — Flutter 의존 없음.
class QrPayload {
  const QrPayload({required this.regionId, required this.checkpointId});

  final String regionId;
  final String checkpointId;

  static final RegExp _slug = RegExp(r'^[a-z][a-z0-9-]{1,31}$');

  String get encoded => '$kQrPayloadPrefix:$regionId:$checkpointId';

  /// 스캔한 문자열을 해석한다. 형식이 아니면 null.
  ///
  /// 관대하게 파싱하지 않는다 — 다른 앱의 QR이나 URL을 우리 체크인으로
  /// 오인하면 안 된다. 앞뒤 공백만 허용한다.
  static QrPayload? tryParse(String raw) {
    final String text = raw.trim();
    final List<String> parts = text.split(':');
    if (parts.length != 4) {
      return null;
    }
    if (parts[0] != 'wayu' || parts[1] != 'v1') {
      return null;
    }
    final String regionId = parts[2];
    final String checkpointId = parts[3];
    if (!_slug.hasMatch(regionId) || !_slug.hasMatch(checkpointId)) {
      return null;
    }
    return QrPayload(regionId: regionId, checkpointId: checkpointId);
  }

  @override
  bool operator ==(Object other) =>
      other is QrPayload &&
      other.regionId == regionId &&
      other.checkpointId == checkpointId;

  @override
  int get hashCode => Object.hash(regionId, checkpointId);

  @override
  String toString() => encoded;
}
