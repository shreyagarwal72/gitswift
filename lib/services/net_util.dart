import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// True while saved copies are being shown because GitHub is unreachable.
final offlineNow = ValueNotifier<bool>(false);

/// True when [e] means the device could not reach GitHub at all
/// (airplane mode, no signal, timeout) as opposed to GitHub saying no.
bool isOfflineError(Object e) {
  if (e is! DioException) return false;
  if (e.response != null) return false;
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.unknown:
      return true;
    default:
      return false;
  }
}
