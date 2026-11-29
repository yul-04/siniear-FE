import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../api/api_client.dart';

const encouragementTags = {
  'kind': '친절해요',
  'sociable': '친화력이 좋아요',
  'dependable': '든든해요',
  'admirable': '멋있어요',
  'responsible': '책임감이 강해요',
  'fun': '재밌어요',
  'comforting': '편안해요',
  'positive': '긍정적이에요',
  'warmhearted': '마음이 따뜻해요',
};

class EncouragementRecipient {
  const EncouragementRecipient(this.cardId, this.name);
  final String cardId, name;
}

abstract class EncouragementRepository {
  String get account;
  Future<List<EncouragementRecipient>> recipients(String groupId);
  Future<Map<String, dynamic>> send(
    String meetingId,
    Map<String, dynamic> body,
    String key,
  );
}

class ApiEncouragementRepository extends EncouragementRepository {
  ApiEncouragementRepository(this.api);
  final ApiClient api;
  @override
  String get account =>
      '${api.config.origin}|${api.config.userId}|${api.config.seniorId}';
  void _check(String original) {
    if (original != account) {
      throw const ApiException('로그인 계정이 변경됐어요. 화면을 다시 열어 주세요.');
    }
  }

  Future<List<Map<String, dynamic>>> _all(String path, String original) async {
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    String? cursor;
    do {
      _check(original);
      final data = await api.request(
        'GET',
        path,
        query: {'limit': '100', if (cursor != null) 'cursor': cursor},
      );
      _check(original);
      if (data is! Map ||
          data['items'] is! List ||
          (data['items'] as List).any((item) => item is! Map) ||
          (data['next_cursor'] != null && data['next_cursor'] is! String)) {
        throw const ApiException('응원할 회원 목록을 확인하지 못했어요.');
      }
      rows.addAll(
        (data['items'] as List).map(
          (row) => Map<String, dynamic>.from(row as Map),
        ),
      );
      cursor = data['next_cursor'] as String?;
      if (cursor != null && !seen.add(cursor)) {
        throw const ApiException('회원 목록을 처음부터 다시 불러와 주세요.');
      }
    } while (cursor != null);
    return rows;
  }

  @override
  Future<List<EncouragementRecipient>> recipients(String groupId) async {
    final original = account;
    final memberships = await _all('me/memberships', original);
    _check(original);
    final ownCards = memberships
        .where((m) => m['group_id'] == groupId)
        .map((m) => m['card_id'])
        .whereType<String>()
        .toSet();
    if (ownCards.isEmpty) {
      throw const ApiException('현재 가입 중인 동호회에서만 응원을 보낼 수 있어요.');
    }
    final exchanges = await _all('me/exchanges', original);
    _check(original);
    final cards = <String, EncouragementRecipient>{};
    for (final exchange in exchanges) {
      final peer = exchange['peer_card'];
      if (!ownCards.contains(exchange['my_card_id']) ||
          peer is! Map ||
          peer['kind'] != 'group' ||
          peer['group'] is! Map ||
          peer['group']['id'] != groupId) {
        continue;
      }
      final id = peer['id'];
      final name = peer['name'];
      if (id is! String || name is! String || name.trim().isEmpty) {
        throw const ApiException('응원할 회원 정보를 확인하지 못했어요.');
      }
      if (!ownCards.contains(id)) {
        cards[id] = EncouragementRecipient(id, name);
      }
    }
    // Exchanges establish the card pair, not confirmed meeting attendance.
    // The server checks both registrations on submission, including for members.
    return cards.values.toList(growable: false);
  }

  @override
  Future<Map<String, dynamic>> send(
    String meetingId,
    Map<String, dynamic> body,
    String key,
  ) async {
    final original = account;
    final data = await api.request(
      'POST',
      'meetings/$meetingId/encouragements',
      headers: {'Idempotency-Key': key},
      body: body,
    );
    _check(original);
    if (data is! Map ||
        data['id'] is! String ||
        data['meeting_id'] != meetingId ||
        data['version'] is! int ||
        data['version'] < 1 ||
        data['tags'] is! List ||
        data['created_at'] is! String ||
        !RegExp(
          r'(Z|[+-]\d{2}:\d{2})$',
        ).hasMatch(data['created_at'] as String) ||
        DateTime.tryParse(data['created_at'] as String) == null ||
        (data['text'] != null && data['text'] is! String) ||
        (data['tags'] as List).toSet().length !=
            (body['tags'] as List).length ||
        !(data['tags'] as List).toSet().containsAll(body['tags'] as List)) {
      throw const ApiException(
        '전송 결과를 확인하지 못했어요. 같은 요청으로 다시 확인해 주세요.',
        uncertain: true,
      );
    }
    return Map<String, dynamic>.from(data);
  }
}

abstract class EncouragementStore {
  Future<Map<String, dynamic>> read(String meetingId);
  Future<void> write(String meetingId, Map<String, dynamic> data);
}

class SecureEncouragementStore extends EncouragementStore {
  SecureEncouragementStore(String account)
    : _prefix = 'siniear.encouragement.${Uri.encodeComponent(account)}';
  final String _prefix;
  final _storage = const FlutterSecureStorage();
  @override
  Future<Map<String, dynamic>> read(String meetingId) async {
    final raw = await _storage.read(key: '$_prefix.$meetingId');
    return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> write(String meetingId, Map<String, dynamic> data) =>
      _storage.write(key: '$_prefix.$meetingId', value: jsonEncode(data));
}

class MemoryEncouragementStore extends EncouragementStore {
  final _data = <String, Map<String, dynamic>>{};
  @override
  Future<Map<String, dynamic>> read(String meetingId) async =>
      jsonDecode(jsonEncode(_data[meetingId] ?? {})) as Map<String, dynamic>;
  @override
  Future<void> write(String meetingId, Map<String, dynamic> data) async {
    _data[meetingId] = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
  }
}

/// One journal per account/meeting. A pending request is persisted before POST
/// and retained on an uncertain result, including failure to persist success.
class EncouragementJournal {
  EncouragementJournal(this.repository, this.store, this.meetingId)
    : _account = repository.account;
  final EncouragementRepository repository;
  final EncouragementStore store;
  final String meetingId, _account;
  Map<String, dynamic> _records = {};
  bool _busy = false;
  void checkAccount() {
    if (repository.account != _account) {
      throw const ApiException('로그인 계정이 변경됐어요. 화면을 다시 열어 주세요.');
    }
  }

  Future<void> load() async {
    checkAccount();
    final data = await store.read(meetingId);
    checkAccount();
    _records = data;
  }

  Map<String, dynamic>? pending(String cardId) {
    final record = _records[cardId];
    return record is Map && record['pending'] is Map
        ? Map<String, dynamic>.from(record['pending'] as Map)
        : null;
  }

  bool sent(String cardId) => (_records[cardId] as Map?)?['sent'] == true;

  Future<void> send(String cardId, List<String> tags, String text) async {
    checkAccount();
    if (_busy || sent(cardId)) return;
    final oldPending = pending(cardId);
    if (oldPending == null &&
        (tags.isEmpty ||
            tags.length > 9 ||
            tags.toSet().length != tags.length ||
            tags.any((tag) => !encouragementTags.containsKey(tag)))) {
      throw const ApiException('응원 태그를 1개 이상 선택해 주세요.');
    }
    _busy = true;
    try {
      final request =
          oldPending ??
          {
            'key': _uuid(),
            'body': {
              'recipient_card_id': cardId,
              'tags': List<String>.of(tags),
              if (text.trim().isNotEmpty) 'text': text.trim(),
            },
          };
      final next = {
        ..._records,
        cardId: {'pending': request},
      };
      await store.write(meetingId, next);
      checkAccount();
      _records = next;
      Map<String, dynamic> message;
      try {
        message = await repository.send(
          meetingId,
          Map<String, dynamic>.from(request['body'] as Map),
          request['key'] as String,
        );
      } on ApiException catch (e) {
        checkAccount();
        if (!e.uncertain) {
          final cleared = {..._records}..remove(cardId);
          if (e.code == 'ENCOURAGEMENT_EXISTS') {
            cleared[cardId] = {'sent': true};
          }
          await store.write(meetingId, cleared);
          checkAccount();
          _records = cleared;
        }
        rethrow;
      }
      checkAccount();
      final saved = {
        ..._records,
        cardId: {'sent': true, 'message': message, 'request': request},
      };
      await store.write(meetingId, saved);
      checkAccount();
      _records = saved;
    } finally {
      _busy = false;
    }
  }
}

String _uuid() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final s = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}
