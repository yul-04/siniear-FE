import 'dart:convert';
import 'dart:math';
import '../../api/api_client.dart';
import '../profile/personal_card_repository.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import 'card_book_repository.dart';

class SavedCardExchange {
  const SavedCardExchange(this.item, {this.alreadySaved = false});
  final BookItem item;
  final bool alreadySaved;
}

class CardScanArguments {
  const CardScanArguments({this.myCardId});
  final String? myCardId;
}

class CardExchangeOffer {
  const CardExchangeOffer({
    required this.token,
    required this.expiresAt,
    required this.id,
  });
  final String token, id;
  final DateTime expiresAt;
  bool get expired => !expiresAt.isAfter(DateTime.now().toUtc());
}

String? exchangeToken(String value) {
  if (value.isEmpty ||
      value.length > 256 ||
      value.trim() != value ||
      RegExp(r'[\s\x00-\x1f]').hasMatch(value) ||
      value.contains('://') ||
      value.startsWith('{') ||
      value.startsWith('[') ||
      value.startsWith('../')) {
    return null;
  }
  return value;
}

DateTime _expiry(dynamic value) {
  if (value is! String || !RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    throw const ApiException('교환 만료 시각을 확인하지 못했어요.');
  }
  return DateTime.parse(value).toUtc();
}

abstract class CardExchangeRepository {
  String get account;
  Future<CardExchangeOffer> offer(String cardId) async =>
      throw const ApiException('교환 QR을 만들 수 없어요.');
  Future<ReceivedCard> preview(String token);
  Future<SavedCardExchange> save(String token, {String? myCardId});
}

class ApiCardExchangeRepository extends CardExchangeRepository {
  ApiCardExchangeRepository(this.api, this.personalCards);
  final ApiClient api;
  final PersonalCardRepository personalCards;
  final _previews = <String, (ReceivedCard, DateTime)>{};
  final _keys = <String, String>{};
  final _myCards = <String, String>{};
  final _inFlight = <String, Future<SavedCardExchange>>{};
  final _saved = <String, SavedCardExchange>{};
  @override
  String get account => '${api.config.userId}/${api.config.seniorId}';
  String _scope(String token) => '$account|$token';
  void _sameAccount(String original) {
    if (original != account) {
      throw const ApiException('로그인 계정이 변경됐어요. 다시 시도해 주세요.');
    }
  }

  @override
  Future<CardExchangeOffer> offer(String cardId) async {
    final original = account;
    final result = await api.request(
      'POST',
      'exchange-offers',
      body: {'card_id': cardId},
    );
    _sameAccount(original);
    if (result is! Map ||
        result['offer_id'] is! String ||
        result['token'] is! String ||
        exchangeToken(result['token']) == null) {
      throw const ApiException('교환 QR 응답을 확인하지 못했어요.');
    }
    final offer = CardExchangeOffer(
      token: result['token'],
      id: result['offer_id'],
      expiresAt: _expiry(result['expires_at']),
    );
    if (offer.expired) throw const ApiException('교환 QR이 만료됐어요. 새로 만들어 주세요.');
    return offer;
  }

  @override
  Future<ReceivedCard> preview(String token) async {
    if (exchangeToken(token) == null) {
      throw const ApiException('신이어 교환 QR을 다시 스캔해 주세요.');
    }
    final original = account, scope = _scope(token);
    final data = await api.request(
      'POST',
      'exchange-offers/preview',
      body: {'token': token},
    );
    _sameAccount(original);
    final card = ReceivedCard(Map<String, dynamic>.from(data['card'] as Map));
    final expiresAt = _expiry(data['expires_at']);
    if (!expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const ApiException(
        '교환 QR이 만료됐어요. 상대방에게 새 QR을 요청해 주세요.',
        code: 'OFFER_EXPIRED',
      );
    }
    _previews[scope] = (card, expiresAt);
    return card;
  }

  @override
  Future<SavedCardExchange> save(String token, {String? myCardId}) {
    final scope = '${_scope(token)}|${myCardId ?? 'personal'}';
    return _inFlight[scope] ??= _save(token, myCardId, scope).whenComplete(() {
      _inFlight.remove(scope);
    });
  }

  Future<SavedCardExchange> _save(
    String token,
    String? myCardId,
    String operation,
  ) async {
    if (_saved.containsKey(operation)) return _saved[operation]!;
    final original = account, scope = _scope(token);
    if (!_previews.containsKey(scope)) await preview(token);
    _sameAccount(original);
    final previewed = _previews[scope]!;
    if (!_keys.containsKey(operation) &&
        !previewed.$2.isAfter(DateTime.now().toUtc())) {
      throw const ApiException(
        '교환 QR이 만료됐어요. 다시 스캔해 주세요.',
        code: 'OFFER_EXPIRED',
      );
    }
    final ownId =
        _myCards[operation] ?? myCardId ?? (await personalCards.load())?.id;
    _sameAccount(original);
    if (ownId == null) {
      throw const ApiException('먼저 내 명함을 만들거나 내 QR에서 공유할 모임 명함을 선택해 주세요.');
    }
    _myCards[operation] = ownId;
    final key = _keys.putIfAbsent(
      operation,
      () => base64UrlEncode(
        List.generate(24, (_) => Random.secure().nextInt(256)),
      ),
    );
    final data = await api.request(
      'POST',
      'exchanges',
      headers: {'Idempotency-Key': key},
      body: {'token': token, 'card_id': ownId, 'exchange_method': 'qr'},
    );
    _sameAccount(original);
    final item = BookItem.fromJson({
      ...Map<String, dynamic>.from(data as Map),
      'is_favorite': false,
    });
    if (item.card.id != previewed.$1.id ||
        data['my_card_id'] != ownId ||
        item.method != 'qr') {
      throw const ApiException(
        '교환 결과를 확인하지 못했어요. 다시 시도해 주세요.',
        uncertain: true,
      );
    }
    return _saved[operation] = SavedCardExchange(item);
  }
}

/// Explicit screen preview only; never used as an API failure fallback.
class LocalCardExchangeRepository extends CardExchangeRepository {
  LocalCardExchangeRepository({
    required this.book,
    required List<ReceivedCard> cards,
  }) : _cards = {for (final card in cards) card.id: card} {
    if (_cards.containsKey(exchangePreviewCardId)) {
      _tokens[exchangePreviewToken] = (
        exchangePreviewCardId,
        DateTime.now().toUtc().add(const Duration(minutes: 5)),
      );
    }
  }
  final LocalCardBookRepository book;
  final Map<String, ReceivedCard> _cards;
  final _tokens = <String, (String, DateTime)>{};
  int _sequence = 0;
  @override
  String get account => book.account;
  @override
  Future<CardExchangeOffer> offer(String cardId) async {
    final token = 'local-exchange-${++_sequence}-$cardId';
    final expires = DateTime.now().toUtc().add(const Duration(minutes: 5));
    _tokens[token] = (cardId, expires);
    return CardExchangeOffer(
      token: token,
      id: 'local-offer-$_sequence',
      expiresAt: expires,
    );
  }

  @override
  Future<ReceivedCard> preview(String token) async {
    final data = _tokens[token];
    if (data == null ||
        !data.$2.isAfter(DateTime.now().toUtc()) ||
        !_cards.containsKey(data.$1)) {
      throw const ApiException('열람할 수 없거나 만료된 교환 QR이에요.', status: 404);
    }
    return _cards[data.$1]!;
  }

  @override
  Future<SavedCardExchange> save(String token, {String? myCardId}) async {
    final card = await preview(token);
    final cardId = card.id;
    final items = (await book.list()).items.where(
      (item) => item.card.id == cardId,
    );
    if (items.isNotEmpty) {
      return SavedCardExchange(items.first, alreadySaved: true);
    }
    final item = BookItem(
      card: card,
      exchangedAt: koreaNow(),
      favorite: false,
      method: 'qr',
    );
    return SavedCardExchange(book.addReceived(item));
  }
}

const exchangePreviewCardId = '70000000-0000-4000-8000-000000000003';
const exchangePreviewToken = 'local-exchange-1-$exchangePreviewCardId';
ReceivedCard exchangePreviewCard() => ReceivedCard({
  'id': exchangePreviewCardId,
  'kind': 'personal',
  'name': '책마루',
  'template_key': 'default',
  'color_code': '#1D961B',
  'fields': {
    'intro': '책과 이웃의 이야기를\n함께 나누는 사람',
    'activity_goals': ['이웃과 독서 모임', '감상 나누기'],
    'interests': ['독서', '산책'],
    'avatar_key': 'default',
  },
});
