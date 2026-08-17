import 'package:wayu/domain/models/region.dart';
import 'package:wayu/domain/passport/passport.dart';

/// 인증서가 증명하는 대상. **순수 Dart**(Flutter 임포트 금지).
///
/// **왜 코스 완주도 인증서를 주는가**: 지역 전체(흰여울 10곳·감천 12곳)만 인정하면
/// 45분짜리 평탄 코스를 완주한 사람은 아무것도 받지 못한다. 실제 방문객 대부분이
/// 그렇고, 심사 데모에서도 인증서를 볼 수 없다(backlog B-09).
///
/// [Passport.hasAll]이 처음부터 임의 id 목록을 받게 설계됐기 때문에 판정 로직은
/// 그대로다 — 대상 목록만 지역 전체에서 코스로 바꿔 넘긴다.
class CertificateSubject {
  const CertificateSubject({
    required this.region,
    required this.stampCount,
    required this.completedAt,
    this.course,
  });

  /// 지역 전체 완주 인증서. 미완주면 null.
  static CertificateSubject? forRegion(Region region, Passport passport) {
    final List<String> ids = region.checkpoints
        .map((Checkpoint c) => c.id)
        .toList(growable: false);
    final DateTime? at = passport.completedAt(region.id, ids);
    if (at == null) {
      return null;
    }
    return CertificateSubject(
      region: region,
      stampCount: ids.length,
      completedAt: at,
    );
  }

  /// 코스 완주 인증서. 미완주면 null.
  static CertificateSubject? forCourse(
    Region region,
    Course course,
    Passport passport,
  ) {
    final DateTime? at = passport.completedAt(region.id, course.checkpointIds);
    if (at == null) {
      return null;
    }
    return CertificateSubject(
      region: region,
      course: course,
      stampCount: course.checkpointIds.length,
      completedAt: at,
    );
  }

  final Region region;

  /// null이면 지역 전체 완주.
  final Course? course;

  final int stampCount;
  final DateTime completedAt;

  bool get isRegionWide => course == null;

  /// 공유 파일 이름에 쓸 안정적인 식별자.
  String get slug =>
      course == null ? region.id : '${region.id}-${course!.id}';
}
