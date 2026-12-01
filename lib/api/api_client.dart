import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../features/meetings/meeting_repository.dart';
import 'api_config.dart';

class ApiException extends MeetingRequestException {
  const ApiException(
    super.message, {
    this.status,
    this.code,
    this.requestId,
    this.uncertain = false,
  });
  final int? status;
  final String? code;
  final String? requestId;
  final bool uncertain;
}

class ApiClient {
  ApiClient(
    ApiConfig config, {
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
    ApiConfig Function()? configProvider,
    this.onUnauthorized,
    this.onAuthenticationRejected,
  }) : _initialConfig = config,
       _configProvider = configProvider,
       _client = client ?? http.Client();
  final ApiConfig _initialConfig;
  final ApiConfig Function()? _configProvider;
  final Future<void> Function()? onUnauthorized;
  final Future<void> Function()? onAuthenticationRejected;
  ApiConfig get config => _configProvider?.call() ?? _initialConfig;
  final http.Client _client;
  final Duration timeout;
  Uri uri(String path, [Map<String, String>? query]) {
    final origin = Uri.parse(config.origin);
    if (!['https', 'http'].contains(origin.scheme) ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.query.isNotEmpty ||
        origin.fragment.isNotEmpty ||
        !['', '/', '/api', '/api/'].contains(origin.path)) {
      throw const ApiException('서버 주소 설정을 확인해 주세요.', code: 'CONFIG_ERROR');
    }
    return origin.replace(
      path: '/api/${path.replaceFirst(RegExp(r'^/?api/|^/'), '')}',
      queryParameters: query,
    );
  }

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool retryAuthentication = true,
    List<int>? fileBytes,
    String? fileName,
    String? fileContentType,
    bool bytesResponse = false,
  }) async {
    if (authenticated && config.token.isEmpty) {
      throw const ApiException('API 인증 계정 설정을 확인해 주세요.', code: 'CONFIG_ERROR');
    }
    final http.BaseRequest request;
    if (fileBytes != null) {
      request = http.MultipartRequest(method, uri(path, query))
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            fileBytes,
            filename: fileName ?? 'profile.jpg',
            contentType: MediaType.parse(fileContentType ?? 'image/jpeg'),
          ),
        );
    } else {
      final jsonRequest = http.Request(method, uri(path, query));
      if (body != null) {
        jsonRequest.headers['Content-Type'] = 'application/json';
        jsonRequest.body = jsonEncode(body);
      }
      request = jsonRequest;
    }
    request.headers.addAll({
      'Accept': 'application/json',
      if (authenticated) 'Authorization': 'Bearer ${config.token}',
      ...?headers,
    });
    http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await _client.send(request),
      ))().timeout(timeout);
    } on TimeoutException {
      throw ApiException(
        '서버 응답이 늦어요. 연결 상태를 확인하고 다시 시도해 주세요.',
        uncertain: method != 'GET',
      );
    } on http.ClientException {
      throw ApiException(
        '서버에 연결하지 못했어요. 인터넷 연결과 서버 주소를 확인해 주세요.',
        uncertain: method != 'GET',
      );
    }
    if (response.statusCode == 401 &&
        authenticated &&
        retryAuthentication &&
        onUnauthorized != null) {
      // A concurrent request may already have renewed the shared session.
      if (request.headers['Authorization'] == 'Bearer ${config.token}') {
        await onUnauthorized!();
      }
      return this.request(
        method,
        path,
        query: query,
        headers: headers,
        body: body,
        authenticated: true,
        retryAuthentication: false,
        fileBytes: fileBytes,
        fileName: fileName,
        fileContentType: fileContentType,
        bytesResponse: bytesResponse,
      );
    }
    if (response.statusCode == 401 && authenticated && !retryAuthentication) {
      await onAuthenticationRejected?.call();
    }
    if (bytesResponse &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      return response.bodyBytes;
    }
    dynamic payload;
    if (response.bodyBytes.isNotEmpty) {
      try {
        payload = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        payload = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = payload is Map ? payload['error'] : null;
      throw ApiException(
        response.statusCode == 413 && fileBytes != null
            ? '사진 용량이 서버의 업로드 제한을 넘었어요. 더 작은 사진으로 다시 선택해 주세요.'
            : error is Map && error['message'] is String
            ? error['message'] as String
            : '서버 요청을 처리하지 못했어요. (HTTP ${response.statusCode})',
        status: response.statusCode,
        code: error is Map ? error['code'] as String? : null,
        requestId: error is Map ? error['request_id'] as String? : null,
        uncertain: method != 'GET' && response.statusCode >= 500,
      );
    }
    if (response.statusCode == 204) return null;
    if (payload == null) {
      throw ApiException('서버 응답 형식을 확인하지 못했어요.', uncertain: method != 'GET');
    }
    return payload;
  }

  Future<List<Map<String, dynamic>>> all(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final result = <Map<String, dynamic>>[];
    final seen = <String>{};
    String? cursor;
    do {
      final payload = await request(
        'GET',
        path,
        query: {...query, 'limit': '100', if (cursor != null) 'cursor': cursor},
      );
      if (payload is! Map || payload['items'] is! List) {
        throw const ApiException('목록 응답 형식을 확인해 주세요.');
      }
      result.addAll(
        (payload['items'] as List).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
      cursor = payload['next_cursor'] as String?;
      if (cursor != null && !seen.add(cursor)) {
        throw const ApiException('다음 목록을 불러오지 못했어요. 다시 시도해 주세요.');
      }
    } while (cursor != null);
    return result;
  }

  void close() => _client.close();
}
