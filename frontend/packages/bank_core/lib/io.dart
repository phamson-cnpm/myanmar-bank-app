/// The real network, for phones. Kept apart because a browser has no `dart:io`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'bank_core.dart';

class HttpTransport implements Transport {
  HttpTransport(this.base, {HttpClient? client})
    : _client = client ?? HttpClient() {
    _client
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 30);
  }

  final Uri base;
  final HttpClient _client;

  /// Reading a card or a face takes the server a while, and the upload comes on top. While somebody holds a pose,
  /// a late answer is of no use: another photo goes instead.
  static Duration timeoutFor(ApiRequest r) => r.path.endsWith('/face/step')
      ? const Duration(seconds: 8)
      : r.isMultipart
      ? const Duration(seconds: 60)
      : const Duration(seconds: 20);

  @override
  Future<ApiResponse> send(ApiRequest r) async {
    HttpClientRequest? q;
    try {
      return await () async {
        final uri = base.replace(
          path: '${base.path == '/' ? '' : base.path}${r.path}',
          queryParameters: r.query,
        );
        final req = q = await _client.openUrl(r.method, uri);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (r.token != null)
          req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${r.token}');
        if (r.isMultipart) {
          final edge =
              'bank-${List.generate(24, (_) => _rnd.nextInt(16).toRadixString(16)).join()}';
          final body = BytesBuilder(copy: false);
          void line(String s) => body.add(utf8.encode('$s\r\n'));
          r.fields?.forEach((k, v) {
            line('--$edge');
            line('Content-Disposition: form-data; name="$k"');
            line('');
            line(v);
          });
          for (final f in r.files ?? const <FilePart>[]) {
            line('--$edge');
            line(
              'Content-Disposition: form-data; name="${f.field}"; filename="${f.filename}"',
            );
            line('Content-Type: ${f.contentType}');
            line('');
            body.add(f.bytes);
            line('');
          }
          line('--$edge--');
          req.headers.set(
            HttpHeaders.contentTypeHeader,
            'multipart/form-data; boundary=$edge',
          );
          req.contentLength = body.length;
          req.add(body.takeBytes());
        } else if (r.json != null) {
          final body = utf8.encode(jsonEncode(r.json));
          req.headers.set(
            HttpHeaders.contentTypeHeader,
            'application/json; charset=utf-8',
          );
          req.contentLength = body.length;
          req.add(body);
        } else {
          req.contentLength = 0;
        }
        final a = await req.close();
        final text = await utf8.decodeStream(a);
        Object? json;
        try {
          json = text.isEmpty ? null : jsonDecode(text);
        } on FormatException {
          json = null; // a proxy's error page: the status is all there is
        }
        return ApiResponse(a.statusCode, json, a.headers.value('x-request-id'));
      }().timeout(timeoutFor(r));
    } on TimeoutException {
      q?.abort();
      throw const NetworkError();
    } on IOException {
      throw const NetworkError(); // no route, reset, TLS
    } on FormatException {
      throw const NetworkError(); // cut off in the middle of the answer
    }
  }

  static final _rnd = Random.secure();
}
