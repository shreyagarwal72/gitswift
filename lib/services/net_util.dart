import 'package:dio/dio.dart';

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
