import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../api/api_client.dart';
import 'card_book_repository.dart';

class CardBookController extends ChangeNotifier {
  CardBookController(this.repository);
  final CardBookRepository repository;
  List<BookItem> items = [];
  BookPageData? page;
  String keyword = '';
  bool favoritesOnly = false, loading = false, _disposed = false;
  String? cursor, actionError;
  ApiException? error;
  final busyFavorites = <String>{}, _consumed = <String>{};
  Timer? _timer;
  int _generation = 0;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void search(String value) {
    keyword = value;
    _reset();
    _timer = Timer(const Duration(milliseconds: 300), () => _fetch());
  }

  Future<void> filter(bool value) {
    favoritesOnly = value;
    return refresh();
  }

  void _reset() {
    _timer?.cancel();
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
    final generation = _generation,
        account = repository.account,
        requestCursor = more ? cursor : null;
    bool current() =>
        !_disposed &&
        generation == _generation &&
        account == repository.account;
    loading = true;
    error = null;
    _notify();
    try {
      final result = await repository.list(
        keyword: keyword,
        favoritesOnly: favoritesOnly,
        cursor: requestCursor,
      );
      if (!current()) return;
      if (result.cursor != null &&
          (result.cursor == requestCursor ||
              _consumed.contains(result.cursor))) {
        throw const ApiException('다음 명함을 불러오지 못했어요. 새로고침해 주세요.');
      }
      final seen = {if (more) ...items.map((i) => i.card.id)};
      items = [
        if (more) ...items,
        for (final row in result.items)
          if (seen.add(row.card.id)) row,
      ];
      page = result;
      cursor = result.cursor;
      if (requestCursor != null) _consumed.add(requestCursor);
    } on Object catch (e) {
      if (!current()) return;
      if (more && e is ApiException && e.code == 'INVALID_CURSOR') {
        _reset();
        await _fetch();
        return;
      }
      error = e is ApiException
          ? e
          : const ApiException('명함을 불러오지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (current()) {
        loading = false;
        _notify();
      }
    }
  }

  Future<void> favorite(BookItem item, bool value) async {
    if (_disposed || !busyFavorites.add(item.card.id)) return;
    final account = repository.account;
    actionError = null;
    _notify();
    try {
      await repository.favorite(item.card.id, value);
      if (!_disposed && account == repository.account) await refresh();
    } on Object catch (e) {
      if (!_disposed && account == repository.account) {
        actionError = e is ApiException ? e.message : '즐겨찾기를 저장하지 못했어요.';
        if (e is ApiException && [403, 404].contains(e.status)) await refresh();
      }
    } finally {
      busyFavorites.remove(item.card.id);
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
