import 'dart:convert';

import 'package:dio/dio.dart';

enum AiErrorKind {
  missingKey,
  auth,
  credits,
  rateLimit,
  server,
  network,
  timeout,
  empty,
  badEndpoint,
  blocked,
  modelNotFound,
  cancelled,
  other,
}

/// An error whose [message] is safe to show: it never holds a key, a request
/// URL or raw JSON.
class AiException implements Exception {
  final AiErrorKind kind;
  final String message;
  const AiException(this.kind, this.message);

  @override
  String toString() => message;
}

/// Replaces every secret in [text] with `***`.
String scrubSecrets(String text, Iterable<String> secrets) {
  var out = text;
  for (final s in secrets) {
    if (s.trim().length >= 4) out = out.replaceAll(s, '***');
  }
  return out;
}

/// Pulls the human message out of `{"error":{"message":...}}` and friends.
String providerMessage(Object? data) {
  Object? body = data;
  if (body is String) {
    final t = body.trim();
    if (t.isEmpty) return '';
    try {
      body = jsonDecode(t);
    } catch (_) {
      return t.replaceAll(RegExp(r'\s+'), ' ');
    }
  }
  if (body is List && body.isNotEmpty) body = body.first;
  if (body is Map) {
    final err = body['error'];
    Object? msg;
    if (err is Map) {
      msg = err['message'];
    } else if (err is String) {
      msg = err;
    } else {
      msg = body['message'];
    }
    if (msg is String) return msg.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  return '';
}

String _detail(Object? data, Iterable<String> secrets) {
  final m = scrubSecrets(providerMessage(data), secrets);
  if (m.isEmpty) return '';
  return ' (${m.length > 160 ? '${m.substring(0, 160)}…' : m})';
}

AiException aiErrorFromStatus(int code, Object? data,
    {Iterable<String> secrets = const []}) {
  switch (code) {
    case 401:
    case 403:
      return const AiException(AiErrorKind.auth,
          'The provider rejected your API key. Check it in AI settings.');
    case 402:
      return const AiException(AiErrorKind.credits,
          'Your provider credit is too low for this model. Top up or pick another model.');
    case 404:
      return AiException(AiErrorKind.modelNotFound,
          'The provider could not find this model or endpoint. Check them in AI settings.${_detail(data, secrets)}');
    case 429:
      return const AiException(AiErrorKind.rateLimit,
          'Rate limit or quota reached. Wait a moment and try again.');
  }
  if (code >= 500 && code <= 599) {
    return AiException(AiErrorKind.server,
        'The provider had a server error ($code). Try again shortly.');
  }
  return AiException(AiErrorKind.other,
      'The provider rejected the request ($code).${_detail(data, secrets)}');
}

/// Turns anything thrown while talking to a provider into an [AiException].
/// Never reads `DioException.message`, which contains the request URL.
AiException aiErrorFrom(Object error, {Iterable<String> secrets = const []}) {
  if (error is AiException) return error;
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.cancel:
        return const AiException(AiErrorKind.cancelled, 'Cancelled.');
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const AiException(AiErrorKind.timeout,
            'The provider took too long to answer. Try again.');
      default:
        break;
    }
    final code = error.response?.statusCode;
    if (code != null) {
      return aiErrorFromStatus(code, error.response?.data, secrets: secrets);
    }
    return const AiException(AiErrorKind.network,
        'Network problem. Check your connection and the endpoint.');
  }
  return const AiException(
      AiErrorKind.other, 'Unexpected error talking to the provider.');
}
