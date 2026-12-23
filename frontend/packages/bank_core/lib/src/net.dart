import 'dart:typed_data';

typedef Json = Map<String, dynamic>;

/// One file of a multipart request.
class FilePart {
  const FilePart(this.field, this.filename, this.contentType, this.bytes);
  final String field, filename, contentType;
  final Uint8List bytes;
}

class ApiRequest {
  ApiRequest(
    this.method,
    this.path, {
    this.token,
    this.json,
    this.fields,
    this.files,
    this.query,
  });
  final String method, path;
  final String? token;
  final Json? json;
  final Map<String, String>? fields;
  final List<FilePart>? files;
  final Map<String, String>? query;
  bool get isMultipart => fields != null || files != null;
}

class ApiResponse {
  ApiResponse(this.status, this.body, [this.requestId]);
  final int status;
  final Object? body;
  final String? requestId;
}

/// No answer came back. The server may or may not have handled the request.
class NetworkError implements Exception {
  const NetworkError();
}

/// An error answer of the API. Branch on [code], never on [message].
class ApiError implements Exception {
  ApiError(this.status, this.code, this.details, [this.requestId]);

  factory ApiError.from(ApiResponse r) {
    final b = r.body;
    final e = b is Map ? b['error'] : null;
    if (e is! Map) return ApiError(r.status, 'unknown', const {}, r.requestId);
    final d = e['details'];
    return ApiError(
      r.status,
      '${e['code'] ?? 'unknown'}',
      d is Map ? d.cast<String, dynamic>() : const {},
      r.requestId,
    );
  }

  final int status;
  final String code;
  final Json details;
  final String? requestId;

  int? get attemptsLeft => (details['attempts_left'] as num?)?.toInt();
  int? get retryAfter => (details['retry_after'] as num?)?.toInt();

  @override
  String toString() => 'ApiError($status $code $details)';
}

abstract interface class Transport {
  /// Throws [NetworkError] when no answer arrives.
  Future<ApiResponse> send(ApiRequest request);
}

/// Keychain on iOS, Keystore on Android.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

abstract interface class Biometrics {
  Future<bool> available();
  Future<bool> authenticate(String reason);
}

class MemoryStore implements SecureStore {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}
