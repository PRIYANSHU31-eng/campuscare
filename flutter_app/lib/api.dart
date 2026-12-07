import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

/// The CampusCare portal. It forwards to the backend that also serves the website.
const defaultServer = 'https://campuscare-dln.pages.dev';

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  ApiException(this.status, this.message, {this.signInRequired = false});
  final int status;
  final String message;
  final bool signInRequired;
  @override
  String toString() => message;
}

/// Read helpers that tolerate D1's integer flags and missing fields.
String str(Json? m, String k, [String fallback = '']) {
  final v = m?[k];
  return v == null ? fallback : v.toString();
}

int num_(Json? m, String k) {
  final v = m?[k];
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}') ?? 0;
}

double dbl(Json? m, String k) {
  final v = m?[k];
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? 0;
}

bool flag(Json? m, String k) {
  final v = m?[k];
  if (v is bool) return v;
  if (v is num) return v != 0;
  return v == 'true' || v == '1';
}

Json obj(Json? m, String k) => (m?[k] is Map) ? Map<String, dynamic>.from(m![k] as Map) : <String, dynamic>{};
List<Json> list(Json? m, String k) =>
    (m?[k] is List) ? (m![k] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Json>[];

/// A small client for the existing CampusCare API. The session cookie is kept on the phone,
/// is only ever sent to the CampusCare server, and redirects to other sites are refused.
class Api {
  Api._(this._dio, this._jar);
  final Dio _dio;
  final CookieJar _jar;
  void Function(ApiException)? onAccessLost;

  static Future<Api> open() async {
    // On a phone the session cookie is saved in app storage. In a browser (used for previews)
    // the browser keeps cookies itself, so an in-memory jar is enough.
    final CookieJar jar = kIsWeb ? CookieJar() : PersistCookieJar(storage: FileStorage('${(await getApplicationSupportDirectory()).path}/cookies'));
    final dio = Dio(BaseOptions(
      baseUrl: defaultServer,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 45),
      followRedirects: false,
      validateStatus: (_) => true,
      headers: {'Accept': 'application/json, image/jpeg', 'Cache-Control': 'no-cache'},
    ));
    if (!kIsWeb) dio.interceptors.add(CookieManager(jar));
    return Api._(dio, jar);
  }

  Map<String, String> get _postHeaders => {'X-Campuscare-Request': '1', 'Origin': defaultServer};

  // ---- Sign-in with an email code ----
  Future<Json> accessStatus() => _json(() => _dio.get('/api/access', queryParameters: {'op': 'status'}), access: true);
  Future<Json> sendCode(String email) => _access('send_code', {'email': email});
  Future<Json> verifyCode(String email, String challengeId, String code) =>
      _access('verify_code', {'email': email, 'challengeId': challengeId, 'code': code});
  Future<void> signOut() async {
    try {
      await _access('logout', {});
    } finally {
      await _jar.deleteAll();
    }
  }

  Future<Json> _access(String action, Json data) => _json(
      () => _dio.post('/api/access', data: jsonEncode({'action': action, ...data}), options: Options(headers: _postHeaders, contentType: 'application/json')),
      access: true);

  // ---- Student batches and records (admins only) ----
  Future<Json> students({int page = 1, String search = ''}) =>
      _json(() => _dio.get('/api/access', queryParameters: {'op': 'students', 'page': '$page', 'search': search}));
  Future<Json> rosterAction(String action, Json data) => _access(action, data);

  // ---- Workspace ----
  Future<Json> bootstrap() => _get({'op': 'bootstrap'});
  Future<Json> workspace(String org) => _get({'op': 'workspace', 'org': org});
  Future<Json> detail(String org, String id) => _get({'op': 'detail', 'org': org, 'id': id});
  Future<Json> insights(String org) => _get({'op': 'insights', 'org': org});
  Future<Json> action(String name, Json payload) => _json(() => _dio.post('/api/campuscare',
      data: jsonEncode({...payload, 'action': name}), options: Options(headers: _postHeaders, contentType: 'application/json')));

  Future<Json> _get(Map<String, String> q) => _json(() => _dio.get('/api/campuscare', queryParameters: q));

  Future<Json> uploadPhoto({required String org, required String session, required String location, required Json position, required Uint8List jpeg}) {
    if (jpeg.length < 100 || jpeg.length > 5 * 1024 * 1024) throw ApiException(400, 'The photo must be a JPEG under 5 MB.');
    final form = FormData.fromMap({
      'orgId': org,
      'sessionId': session,
      'locationId': location,
      'position': jsonEncode(position),
      'photo': MultipartFile.fromBytes(jpeg, filename: 'capture.jpg', contentType: DioMediaType('image', 'jpeg')),
    });
    return _json(() => _dio.post('/api/campuscare', queryParameters: {'op': 'photo'}, data: form, options: Options(headers: _postHeaders)));
  }

  /// Evidence photos stay behind sign-in, so they are fetched with the session, never by public URL.
  Future<Uint8List> photo(String org, String id) async {
    final r = await _send(() => _dio.get<List<int>>('/api/campuscare',
        queryParameters: {'op': 'photo', 'org': org, 'id': id}, options: Options(responseType: ResponseType.bytes)));
    final bytes = Uint8List.fromList(r.data ?? const []);
    if (r.statusCode != 200 || bytes.length < 3 || bytes[0] != 0xff || bytes[1] != 0xd8) {
      _check(r.statusCode ?? 0, _tryJson(bytes), isHtml: false);
      throw ApiException(r.statusCode ?? 0, 'The photo could not be opened. Try again.');
    }
    return bytes;
  }

  Future<Response<T>> _send<T>(Future<Response<T>> Function() call) async {
    try {
      final r = await call();
      final status = r.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        throw _lost(ApiException(status, 'Please sign in again.', signInRequired: true));
      }
      return r;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
        throw ApiException(0, 'The server took too long to answer. Check your internet and try again.');
      }
      throw ApiException(0, 'Could not reach CampusCare. Check your internet and try again.');
    }
  }

  Future<Json> _json(Future<Response> Function() call, {bool access = false}) async {
    final r = await _send(call);
    final status = r.statusCode ?? 0;
    final type = r.headers.value('content-type') ?? '';
    final raw = r.data;
    final body = raw is Map ? Map<String, dynamic>.from(raw) : (raw is String ? _tryJson(utf8.encode(raw)) : null);
    final isHtml = type.contains('text/html') || (raw is String && raw.trimLeft().toLowerCase().startsWith('<!doctype html'));
    if (access && status >= 200 && status < 300 && body != null) return body;
    if (access && status != 401 && status != 428 && !isHtml) {
      throw ApiException(status, str(body, 'error', 'That did not work. Please try again.'));
    }
    _check(status, body, isHtml: isHtml);
    if (body == null) throw ApiException(status, 'The server sent an unexpected answer. Please try again.');
    return body;
  }

  void _check(int status, Json? body, {required bool isHtml}) {
    final message = str(body, 'error');
    if (status == 401 || status == 428 || isHtml || str(body, 'code') == 'ACCESS_DENIED') {
      throw _lost(ApiException(status, message.isNotEmpty ? message : 'Please sign in again.', signInRequired: true));
    }
    if (status >= 200 && status < 300) return;
    throw ApiException(
        status,
        message.isNotEmpty
            ? message
            : switch (status) {
                403 => "You don't have permission to do that.",
                404 => 'This item is not available any more.',
                409 => 'Someone changed this just now. Refresh and try again.',
                413 => 'The photo is too large. Please take it again.',
                429 => 'Too many tries. Wait a moment and try again.',
                >= 500 => 'CampusCare is having trouble right now. Try again in a bit.',
                _ => 'That did not work. Please try again.',
              });
  }

  ApiException _lost(ApiException e) {
    onAccessLost?.call(e);
    return e;
  }

  Json? _tryJson(List<int> bytes) {
    try {
      final v = jsonDecode(utf8.decode(bytes));
      return v is Map ? Map<String, dynamic>.from(v) : null;
    } catch (_) {
      return null;
    }
  }
}
