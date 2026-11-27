import 'dart:typed_data';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart' show apiKoreaTime;
import '../profile/personal_card_repository.dart';
import '../auth/activity_region.dart';

/// A peer's public card. Owner profile fields and owner versions are never used.
class ReceivedCard {
  ReceivedCard(Map<String, dynamic> data) : values = Map.unmodifiable(data) {
    if (data['id'] is! String ||
        data['name'] is! String ||
        data['fields'] is! Map ||
        !['personal', 'group'].contains(kind) ||
        (isGroup && data['group'] is! Map)) {
      throw const ApiException('받은 명함 응답 형식을 확인해 주세요.');
    }
    settings;
    if (isGroup) {
      apiKoreaTime(group!['joined_at'] as String);
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  String get name => values['name'] as String;
  String get kind =>
      values['kind'] as String? ??
      (values['group'] is Map ? 'group' : 'personal');
  bool get isGroup => kind == 'group';
  Map<String, dynamic> get fields =>
      Map<String, dynamic>.from(values['fields'] as Map);
  Map<String, dynamic>? get group => values['group'] == null
      ? null
      : Map<String, dynamic>.from(values['group'] as Map);
  PersonalCardSettings get settings => PersonalCardSettings.fromJson({
    ...values,
    'visible_fields': fields.keys.toList(),
  });
  String text(String key, {String separator = '\n'}) {
    final value = fields[key];
    return value is String
        ? value
        : value is List
        ? value.whereType<String>().join(separator)
        : '';
  }

  String get subtitle {
    final code = text('region_code');
    final region = ActivityRegions.forCode(
      code.length >= 5 ? code.substring(0, 5) : code,
    )?.label;
    return [
      if (region != null) region,
      if (text('interests').isNotEmpty)
        text('interests', separator: ' · ').split(' · ').first,
    ].join(' · ');
  }

  String membershipLabel(DateTime now) {
    final date = apiKoreaTime(group!['joined_at'] as String);
    var years = now.year - date.year;
    if (DateTime(now.year, date.month, date.day).isAfter(now)) years--;
    return '가입 ${years < 0 ? 1 : years + 1}년차 · ${_date(date)} 가입';
  }
}

String _date(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

class BookItem {
  BookItem({
    required this.card,
    required this.exchangedAt,
    required this.favorite,
    this.method,
    this.localContext,
  });
  factory BookItem.fromJson(Map<String, dynamic> data) {
    if (data['is_favorite'] is! bool) {
      throw const ApiException('즐겨찾기 응답을 확인해 주세요.');
    }
    return BookItem(
      card: ReceivedCard(Map<String, dynamic>.from(data['peer_card'] as Map)),
      exchangedAt: apiKoreaTime(data['exchanged_at'] as String),
      favorite: data['is_favorite'] as bool,
      method: data['exchange_method'] as String?,
    );
  }
  final ReceivedCard card;
  final DateTime exchangedAt;
  final bool favorite;
  final String? method;

  /// Only explicit local design fixtures have a meeting-place context.
  final String? localContext;
  BookItem withFavorite(bool value) => BookItem(
    card: card,
    exchangedAt: exchangedAt,
    favorite: value,
    method: method,
    localContext: localContext,
  );
  String get context =>
      localContext ??
      (method == 'qr'
          ? 'QR로 명함을 교환했어요'
          : card.isGroup
          ? '${card.group!['name']} 소속 명함이에요'
          : '서로 나눈 명함이에요');
  String get dateLabel => '${_date(exchangedAt)} 명함을 교환했어요';
}

class BookPageData {
  BookPageData({
    required this.items,
    required this.total,
    required this.favorites,
    this.cursor,
  });
  factory BookPageData.fromJson(Map<String, dynamic> data) => BookPageData(
    items: (data['items'] as List)
        .map((r) => BookItem.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList(),
    total: data['total_count'] as int,
    favorites: data['favorite_count'] as int,
    cursor: data['next_cursor'] as String?,
  );
  final List<BookItem> items;
  final int total, favorites;
  final String? cursor;
}

abstract class CardBookRepository {
  String get account => 'local';
  Future<BookPageData> list({
    String keyword = '',
    bool favoritesOnly = false,
    String? cursor,
  });
  Future<BookItem> read(String cardId);
  Future<bool> favorite(String cardId, bool value);
  Future<Uint8List?> photo(ReceivedCard card) async => null;
  Future<Uint8List?> badge(ReceivedCard card) async => null;
}

class ApiCardBookRepository extends CardBookRepository {
  ApiCardBookRepository(this.api);
  final ApiClient api;
  @override
  String get account => '${api.config.userId}/${api.config.seniorId}';
  @override
  Future<BookPageData> list({
    String keyword = '',
    bool favoritesOnly = false,
    String? cursor,
  }) async {
    if (keyword.runes.length > 200) {
      throw const ApiException('검색어는 200자 이내로 입력해 주세요.');
    }
    final result = await api.request(
      'GET',
      'me/card-book',
      query: {
        if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
        'favorite_only': '$favoritesOnly',
        'limit': '20',
        if (cursor != null) 'cursor': cursor,
      },
    );
    try {
      return BookPageData.fromJson(Map<String, dynamic>.from(result as Map));
    } on ApiException {
      rethrow;
    } on Object {
      throw const ApiException('명함첩 응답 형식을 확인해 주세요.');
    }
  }

  @override
  Future<BookItem> read(String cardId) async {
    final result = await api.request('GET', 'me/card-book/$cardId');
    try {
      final item = BookItem.fromJson(Map<String, dynamic>.from(result as Map));
      if (item.card.id != cardId) {
        throw const ApiException('받은 명함을 다시 확인해 주세요.');
      }
      return item;
    } on ApiException {
      rethrow;
    } on Object {
      throw const ApiException('받은 명함 응답 형식을 확인해 주세요.');
    }
  }

  @override
  Future<bool> favorite(String cardId, bool value) async {
    final result = await api.request(
      'PUT',
      'me/card-book/$cardId/favorite',
      body: {'is_favorite': value},
    );
    if (result is! Map || result['is_favorite'] is! bool) {
      throw const ApiException('즐겨찾기 결과를 확인하지 못했어요.', uncertain: true);
    }
    return result['is_favorite'] as bool;
  }

  @override
  Future<Uint8List?> photo(ReceivedCard card) async =>
      card.text('photo_url').isEmpty
      ? null
      : await api.request(
              'GET',
              'cards/${card.id}/photo',
              bytesResponse: true,
              headers: {'Accept': 'image/jpeg'},
            )
            as Uint8List;
  @override
  Future<Uint8List?> badge(ReceivedCard card) async =>
      !card.isGroup || (card.group!['badge_url'] as String? ?? '').isEmpty
      ? null
      : await api.request(
              'GET',
              'groups/${card.group!['id']}/badge',
              bytesResponse: true,
              headers: {'Accept': 'image/jpeg'},
            )
            as Uint8List;
}

class LocalCardBookRepository extends CardBookRepository {
  LocalCardBookRepository({List<BookItem> items = const []})
    : _items = List.of(items);
  final List<BookItem> _items;
  BookItem addReceived(BookItem item) {
    final existing = _items.where((row) => row.card.id == item.card.id);
    if (existing.isNotEmpty) return existing.first;
    _items.insert(0, item);
    return item;
  }

  @override
  Future<BookPageData> list({
    String keyword = '',
    bool favoritesOnly = false,
    String? cursor,
  }) async {
    final query = keyword.trim().toLowerCase();
    final matches = _items
        .where(
          (item) => [
            item.card.name,
            item.card.group?['name'] ?? '',
            item.card.text('experience'),
          ].join(' ').toLowerCase().contains(query),
        )
        .toList();
    return BookPageData(
      items: matches.where((i) => !favoritesOnly || i.favorite).toList(),
      total: matches.length,
      favorites: matches.where((i) => i.favorite).length,
    );
  }

  @override
  Future<BookItem> read(String cardId) async => _items.firstWhere(
    (i) => i.card.id == cardId,
    orElse: () => throw const ApiException('열람할 수 있는 명함이 아니에요.', status: 404),
  );
  @override
  Future<bool> favorite(String cardId, bool value) async {
    final item = await read(cardId);
    _items[_items.indexOf(item)] = item.withFavorite(value);
    return value;
  }

  factory LocalCardBookRepository.preview() {
    BookItem item(
      String id,
      String name,
      String interest,
      String intro,
      bool favorite,
    ) => BookItem(
      card: ReceivedCard({
        'id': id,
        'kind': 'personal',
        'name': name,
        'template_key': 'default',
        'color_code': '#1D961B',
        'fields': {
          'region_code': '11590',
          'interests': id == 'book-tree' ? ['목공', '산책'] : [interest],
          'intro': intro,
          'avatar_key': 'default',
          'activity_goals': ['이웃과 함께', '목공 작품 만들기'],
        },
      }),
      exchangedAt: DateTime(2026, 11, 24),
      favorite: favorite,
      localContext: '우리동네 공작소에서 만났어요',
    );
    return LocalCardBookRepository(
      items: [
        item('book-tree', '나무그늘', '목공', '나무를 다듬는 즐거움을\n이웃과 나누는 사람', true),
        item('book-walk', '느린걸음', '산책', '동네의 작은 풍경을\n함께 발견하는 사람', false),
      ],
    );
  }
}
