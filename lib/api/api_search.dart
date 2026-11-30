import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import '../features/auth/activity_region.dart';

enum SearchKind { meetings, groups }

class SearchPageData {
  SearchPageData(Map<String, dynamic> json)
    : items = (json['items'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList(),
      regions = (json['regions'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList(),
      totalCount = json['total_count'] as int,
      nextCursor = json['next_cursor'] as String? {
    if (totalCount < 0 ||
        items.any((r) => r['id'] is! String) ||
        regions.any(
          (r) => r['region_code'] is! String || r['name'] is! String,
        )) {
      throw const ApiException('검색 응답 형식을 확인해 주세요.');
    }
  }
  final List<Map<String, dynamic>> items, regions;
  final int totalCount;
  final String? nextCursor;
  String regionName(String code) {
    final normalized = code.length >= 5 ? code.substring(0, 5) : code;
    for (final region in regions) {
      if (region['region_code'] == normalized) return region['name'] as String;
    }
    return ActivityRegions.forCode(code)?.label ?? '지역 $code';
  }
}

class ApiSearchRepository {
  ApiSearchRepository(this.api);
  final ApiClient api;
  String get account => '${api.config.userId}/${api.config.seniorId}';
  Future<SearchPageData> search(
    SearchKind kind, {
    String keyword = '',
    String? category,
    String? cursor,
  }) async {
    if (keyword.runes.length > 100) {
      throw const ApiException('검색어는 100자 이내로 입력해 주세요.');
    }
    if (category != null && !['walk', 'hobby', 'exercise'].contains(category)) {
      throw const ApiException('검색 분류를 확인해 주세요.');
    }
    final result = await api.request(
      'GET',
      'search/${kind.name}',
      query: {
        if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
        if (category != null) 'category': category,
        'limit': '20',
        if (cursor != null) 'cursor': cursor,
      },
    );
    try {
      return SearchPageData(Map<String, dynamic>.from(result as Map));
    } on ApiException {
      rethrow;
    } on Object {
      throw const ApiException('검색 응답 형식을 확인해 주세요.');
    }
  }
}

/// Each query owns its cursor and generation. Token refresh keeps the account;
/// a different login may never receive results from the previous account.
class SearchController extends ChangeNotifier {
  SearchController(this.repository, {this.kind = SearchKind.meetings});
  final ApiSearchRepository repository;
  SearchKind kind;
  String keyword = '';
  String? category, cursor;
  List<Map<String, dynamic>> items = [];
  SearchPageData? page;
  ApiException? error;
  bool loading = false, _disposed = false;
  int _generation = 0;
  Timer? _debounce;
  final _consumed = <String>{};
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void change({
    String? keyword,
    SearchKind? kind,
    String? category,
    bool changeCategory = false,
    bool debounce = false,
  }) {
    this.keyword = keyword ?? this.keyword;
    this.kind = kind ?? this.kind;
    if (changeCategory) this.category = category;
    _reset();
    if (debounce) {
      _debounce = Timer(const Duration(milliseconds: 300), () => _fetch());
    } else {
      _fetch();
    }
  }

  void _reset() {
    _debounce?.cancel();
    _generation++;
    items = [];
    page = null;
    cursor = null;
    error = null;
    _consumed.clear();
    loading = true;
    _notify();
  }

  Future<void> refresh() {
    _reset();
    return _fetch();
  }

  Future<void> more() async {
    if (!loading && cursor != null) await _fetch(more: true);
  }

  Future<void> _fetch({bool more = false}) async {
    final generation = _generation, account = repository.account;
    final requestedCursor = more ? cursor : null;
    bool current() =>
        !_disposed &&
        generation == _generation &&
        account == repository.account;
    loading = true;
    error = null;
    _notify();
    try {
      final result = await repository.search(
        kind,
        keyword: keyword,
        category: category,
        cursor: requestedCursor,
      );
      if (!current()) return;
      if (result.nextCursor != null &&
          (result.nextCursor == requestedCursor ||
              _consumed.contains(result.nextCursor))) {
        throw const ApiException('다음 검색 결과를 불러오지 못했어요. 검색을 새로고침해 주세요.');
      }
      final seen = {if (more) ...items.map((r) => r['id'])};
      items = [
        if (more) ...items,
        for (final row in result.items)
          if (seen.add(row['id'])) row,
      ];
      page = result;
      cursor = result.nextCursor;
      if (requestedCursor != null) _consumed.add(requestedCursor);
    } on Object catch (e) {
      if (!current()) return;
      if (e is ApiException && e.code == 'INVALID_CURSOR' && more) {
        _reset();
        await _fetch();
        return;
      }
      error = e is ApiException
          ? e
          : const ApiException('검색하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (current()) {
        loading = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }
}
