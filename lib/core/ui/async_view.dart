import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [AsyncValue]를 화면으로 바꿀 때 **오류를 먼저** 확인한다.
///
/// ## 왜 `when`을 쓰지 않는가
///
/// Riverpod 3은 의존 프로바이더가 실패하면 상태를 `AsyncError`가 아니라
/// **`AsyncLoading`에 `error`를 실어서** 준다. 실측(2026-08-17):
///
/// ```
/// AsyncLoading<File>(error: TileArchiveException: 타일 아카이브를 준비하지 못했습니다…)
/// ```
///
/// 이 상태에 `when(loading: …, error: …)`을 쓰면 **loading 분기가 이겨서 오류가
/// 영구히 가려진다** — 사용자에게는 영원히 도는 스피너만 남는다. 실제로 지도
/// 화면에서 이 증상을 겪었고, 위젯 테스트가 잡아냈다.
///
/// 그래서 순서를 뒤집는다: `hasError` → `hasValue` → loading.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    required this.value,
    required this.data,
    required this.error,
    required this.loading,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget Function(Object error) error;
  final Widget Function() loading;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<T> v = value;
    // 1) 오류가 실려 있으면 무조건 드러낸다 (loading 여부와 무관).
    final Object? err = v.error;
    if (err != null) {
      return error(err);
    }
    // 2) 값이 있으면 보여준다 (갱신 중이어도 이전 값을 유지).
    if (v.hasValue) {
      return data(v.requireValue);
    }
    return loading();
  }
}

/// 위젯을 만들지 않고 분기만 하고 싶을 때.
R foldAsync<T, R>(
  AsyncValue<T> value, {
  required R Function(T data) data,
  required R Function(Object error) error,
  required R Function() loading,
}) {
  final Object? err = value.error;
  if (err != null) {
    return error(err);
  }
  if (value.hasValue) {
    return data(value.requireValue);
  }
  return loading();
}
