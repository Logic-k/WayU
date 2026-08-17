import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wayu/core/locale/app_locale.dart';
import 'package:wayu/core/locale/localized_text.dart';
import 'package:wayu/data/regions/region_repository.dart';
import 'package:wayu/data/regions/region_validator.dart';
import 'package:wayu/domain/models/region.dart';

/// 번들에 들어갈 실제 시드 파일을 파일시스템에서 직접 읽는다.
/// (rootBundle은 위젯 테스트 환경이 필요하므로 여기서는 파일로 읽어 순수 검증만 한다.)
Region _loadSeed(String fileName) {
  final File file = File('assets/regions/$fileName');
  expect(file.existsSync(), isTrue, reason: '${file.path} 가 없습니다');
  final Object? decoded = json.decode(file.readAsStringSync());
  expect(decoded, isA<Map<String, dynamic>>());
  return Region.fromJson(decoded! as Map<String, dynamic>);
}

void main() {
  late Region huinnyeoul;
  late Region gamcheon;
  late List<Region> all;
  const RegionValidator validator = RegionValidator();

  setUpAll(() {
    huinnyeoul = _loadSeed('huinnyeoul.json');
    gamcheon = _loadSeed('gamcheon.json');
    all = <Region>[huinnyeoul, gamcheon];
  });

  test('kBundledRegionAssets 목록과 실제 파일이 일치한다', () {
    for (final String path in kBundledRegionAssets) {
      expect(
        File(path).existsSync(),
        isTrue,
        reason: 'pubspec/repository가 참조하는 $path 가 없습니다',
      );
    }
    final List<String> onDisk =
        Directory('assets/regions')
            .listSync()
            .whereType<File>()
            .map((File f) => 'assets/regions/${f.uri.pathSegments.last}')
            .where((String p) => p.endsWith('.json'))
            .toList()
          ..sort();
    final List<String> declared = List<String>.from(kBundledRegionAssets)
      ..sort();
    expect(
      onDisk,
      declared,
      reason: '에셋 폴더와 선언 목록이 어긋납니다 (임시 파일이 섞였는지 확인)',
    );
  });

  test('두 지역 모두 검증 오류가 없다', () {
    final ValidationResult result = validator.validateAll(all);
    expect(
      result.isValid,
      isTrue,
      reason: '검증 오류:\n${result.errors.join('\n')}',
    );
  });

  test('M1 단계의 경고는 추정 좌표와 혼잡도 출처뿐이다', () {
    final ValidationResult result = validator.validateAll(all);
    for (final ValidationIssue warning in result.warnings) {
      final bool expected =
          warning.message.contains('추정 좌표') ||
          warning.message.contains('공공데이터 출처가 아닙니다') ||
          warning.message.contains('긴 구간입니다');
      expect(
        expected,
        isTrue,
        reason: '예상하지 못한 경고가 있습니다: $warning',
      );
    }
  });

  group('체크포인트 개수 (M1 성공 기준)', () {
    test('흰여울 8~10곳', () {
      expect(huinnyeoul.checkpoints.length, inInclusiveRange(8, 10));
    });

    test('감천 10~12곳', () {
      expect(gamcheon.checkpoints.length, inInclusiveRange(10, 12));
    });

    test('각 지역 코스 3개 이상, 난이도가 서로 다른 코스를 포함한다', () {
      for (final Region region in all) {
        expect(
          region.courses.length,
          greaterThanOrEqualTo(3),
          reason: '${region.id} 코스 부족',
        );
        final Set<CourseDifficulty> difficulties = region.courses
            .map((Course c) => c.difficulty)
            .toSet();
        expect(
          difficulties.length,
          greaterThanOrEqualTo(2),
          reason: '${region.id} 코스 난이도가 단조롭습니다',
        );
      }
    });
  });

  group('4로케일 완전성', () {
    test('모든 지역·체크포인트·코스 텍스트에 4키가 모두 있다', () {
      for (final Region region in all) {
        final List<LocalizedText> texts = <LocalizedText>[
          region.name,
          region.description,
          region.districtName,
          for (final Checkpoint c in region.checkpoints) ...<LocalizedText>[
            c.name,
            c.story,
            c.qrLocationHint,
          ],
          for (final Course c in region.courses) ...<LocalizedText>[
            c.name,
            c.description,
          ],
        ];
        for (final LocalizedText text in texts) {
          expect(
            text.isComplete,
            isTrue,
            reason: '${region.id}: 누락 ${text.missingLocales} — $text',
          );
        }
      }
    });

    test('한국어 텍스트에 중문 로케일 값이 그대로 복사되지 않았다', () {
      for (final Region region in all) {
        for (final Checkpoint c in region.checkpoints) {
          expect(
            c.name.rawFor(AppLocale.ko),
            isNot(c.name.rawFor(AppLocale.zhHans)),
            reason: '${region.id}/${c.id} 이름이 번역되지 않았습니다',
          );
          expect(
            c.story.rawFor(AppLocale.ko),
            isNot(c.story.rawFor(AppLocale.en)),
            reason: '${region.id}/${c.id} 이야기가 번역되지 않았습니다',
          );
        }
      }
    });

    test('중문 필드에 한글이 섞이지 않았다', () {
      final RegExp hangul = RegExp(r'[가-힣]');
      for (final Region region in all) {
        for (final Checkpoint c in region.checkpoints) {
          for (final LocalizedText text in <LocalizedText>[
            c.name,
            c.story,
            c.qrLocationHint,
          ]) {
            for (final AppLocale locale in <AppLocale>[
              AppLocale.zhHans,
              AppLocale.zhHant,
            ]) {
              expect(
                hangul.hasMatch(text.rawFor(locale)),
                isFalse,
                reason:
                    '${region.id}/${c.id} ${locale.jsonKey} 에 한글이 남아 있습니다: '
                    '${text.rawFor(locale)}',
              );
            }
          }
        }
      }
    });

    test('간체·번체가 전부 동일하지는 않다 (기계 복사 방지)', () {
      for (final Region region in all) {
        final int differing = region.checkpoints
            .where(
              (Checkpoint c) =>
                  c.story.rawFor(AppLocale.zhHans) !=
                  c.story.rawFor(AppLocale.zhHant),
            )
            .length;
        expect(
          differing,
          greaterThan(region.checkpoints.length ~/ 2),
          reason: '${region.id}: 간체와 번체 설명이 대부분 같습니다 — 자형 변환만 한 것은 아닌지 확인',
        );
      }
    });
  });

  group('좌표 정합성', () {
    test('모든 좌표가 지역 bounds 안에 있다', () {
      for (final Region region in all) {
        for (final Checkpoint c in region.checkpoints) {
          expect(
            region.bounds.contains(c.coord),
            isTrue,
            reason: '${region.id}/${c.id} 가 bounds 밖입니다',
          );
        }
      }
    });

    test('두 지역의 bounds는 겹치지 않는다', () {
      final RegionBounds a = huinnyeoul.bounds;
      final RegionBounds b = gamcheon.bounds;
      final bool overlaps =
          a.minLat < b.maxLat &&
          a.maxLat > b.minLat &&
          a.minLng < b.maxLng &&
          a.maxLng > b.minLng;
      expect(overlaps, isFalse);
    });

    test('같은 지역 안에 좌표가 겹치는 체크포인트가 없다 (최소 5m)', () {
      const Distance distance = Distance();
      for (final Region region in all) {
        for (int i = 0; i < region.checkpoints.length; i++) {
          for (int j = i + 1; j < region.checkpoints.length; j++) {
            final double m = distance.as(
              LengthUnit.Meter,
              region.checkpoints[i].coord,
              region.checkpoints[j].coord,
            );
            expect(
              m,
              greaterThan(5),
              reason:
                  '${region.id}: ${region.checkpoints[i].id} 와 '
                  '${region.checkpoints[j].id} 가 ${m.toStringAsFixed(1)}m 로 너무 가깝습니다',
            );
          }
        }
      }
    });

    test('M1 시점에는 모든 좌표가 estimate이다 (현장 답사 전)', () {
      for (final Region region in all) {
        for (final Checkpoint c in region.checkpoints) {
          expect(
            c.coordSource,
            CoordSource.estimate,
            reason: '${region.id}/${c.id} 의 좌표 출처가 바뀌었다면 이 테스트를 갱신하세요',
          );
        }
      }
    });
  });

  group('체크인 (규칙 5)', () {
    test('모든 체크포인트에 QR 경로가 있다', () {
      for (final Region region in all) {
        for (final Checkpoint c in region.checkpoints) {
          expect(
            c.checkin.qrPayload,
            'wayu:v1:${region.id}:${c.id}',
            reason: '${region.id}/${c.id}',
          );
        }
      }
    });

    test('QR 페이로드는 전 지역에서 유일하다', () {
      final List<String> payloads = <String>[
        for (final Region region in all)
          for (final Checkpoint c in region.checkpoints) c.checkin.qrPayload,
      ];
      expect(payloads.toSet().length, payloads.length);
    });
  });

  group('공공데이터 매핑', () {
    test('두 지역 모두 부산명소정보와 TourAPI 번체를 출처로 선언한다', () {
      for (final Region region in all) {
        expect(
          region.dataSources,
          contains('busan-attraction:15063481'),
          reason: '${region.id}: 부산 데이터 요건',
        );
        expect(
          region.dataSources,
          contains('tourapi-cht:15101769'),
          reason: '${region.id}: 번체 서비스 매핑',
        );
      }
    });
  });

  group('접근성·난이도', () {
    test('easy 코스에는 급경사나 60계단 초과 지점이 없다', () {
      for (final Region region in all) {
        for (final Course course in region.courses) {
          if (course.difficulty != CourseDifficulty.easy) {
            continue;
          }
          for (final Checkpoint c in region.checkpointsForCourse(course)) {
            expect(c.accessibility.steepGrade, isFalse, reason: c.id);
            expect(c.accessibility.stairs, lessThanOrEqualTo(60), reason: c.id);
          }
        }
      }
    });

    test('휠체어 가능 지점이 지역마다 하나 이상 있다', () {
      for (final Region region in all) {
        expect(
          region.checkpoints.any(
            (Checkpoint c) => c.accessibility.wheelchair,
          ),
          isTrue,
          reason: '${region.id}: 무장애 코스를 만들 수 없습니다',
        );
      }
    });
  });

  test('참고: 코스별 총거리·소요시간 (수동 검토용)', () {
    const Distance distance = Distance();
    final StringBuffer report = StringBuffer();
    for (final Region region in all) {
      for (final Course course in region.courses) {
        final List<Checkpoint> stops = region.checkpointsForCourse(course);
        double total = 0;
        for (int i = 0; i < stops.length - 1; i++) {
          total += distance.as(
            LengthUnit.Meter,
            stops[i].coord,
            stops[i + 1].coord,
          );
        }
        report.writeln(
          '${region.id}/${course.id}: ${stops.length}곳, '
          '${total.toStringAsFixed(0)}m, ${course.durationMin}분',
        );
      }
    }
    debugPrint('\n[코스 요약]\n$report');
    expect(report.isNotEmpty, isTrue);
  });
}
