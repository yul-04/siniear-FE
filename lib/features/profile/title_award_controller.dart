import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../api/api_client.dart';
import 'group_card_repository.dart';

class TitleAward {
  const TitleAward({
    required this.membershipId,
    required this.groupId,
    required this.groupName,
    required this.titleId,
    required this.label,
    this.tier,
  });
  final String membershipId, groupId, groupName, titleId, label;
  final TitleTier? tier;
  String get identity => jsonEncode([membershipId, titleId]);
  String get key => jsonEncode([membershipId, titleId, tier?.name]);
  int get rank => tier == null ? 0 : tier!.index + 1;
  String get displayLabel => formatGroupCardTitle(label, tier);
  Map<String, dynamic> toJson() => {
    'membership_id': membershipId,
    'group_id': groupId,
    'group_name': groupName,
    'title_id': titleId,
    'label': label,
    'tier': tier?.name,
  };
  factory TitleAward.fromJson(Map<String, dynamic> data) {
    for (final key in [
      'membership_id',
      'group_id',
      'group_name',
      'title_id',
      'label',
    ]) {
      if (data[key] is! String || (data[key] as String).isEmpty) {
        throw const FormatException('Invalid title award');
      }
    }
    return TitleAward(
      membershipId: data['membership_id'],
      groupId: data['group_id'],
      groupName: data['group_name'],
      titleId: data['title_id'],
      label: data['label'],
      tier: TitleTier.decode(data['tier'] as String?),
    );
  }
}

abstract class TitleAwardSource {
  String get account;
  Future<List<TitleAward>> scan();
}

class ApiTitleAwardSource extends TitleAwardSource {
  ApiTitleAwardSource(this.api, this.cards);
  final ApiClient api;
  final GroupCardRepository cards;
  @override
  String get account =>
      '${api.config.origin}|${api.config.userId}|${api.config.seniorId}';
  @override
  Future<List<TitleAward>> scan() async {
    final started = account;
    void check() {
      if (started != account) throw const ApiException('로그인 계정이 변경됐어요.');
    }

    final memberships = await cards.load();
    check();
    final result = <TitleAward>[];
    for (final card in memberships) {
      final titles = await cards.titles(card);
      check();
      for (final title in titles) {
        if (title.id.isEmpty || title.label.isEmpty) {
          throw const ApiException('받은 칭호 정보를 확인하지 못했어요.');
        }
        result.add(
          TitleAward(
            membershipId: card.membershipId,
            groupId: card.groupId,
            groupName: card.groupName,
            titleId: title.id,
            label: title.label,
            tier: title.tier,
          ),
        );
      }
    }
    return result;
  }
}

abstract class TitleAwardStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> value);
}

class SecureTitleAwardStore extends TitleAwardStore {
  SecureTitleAwardStore(String account)
    : key = 'siniear.title-awards.${Uri.encodeComponent(account)}';
  final String key;
  final _storage = const FlutterSecureStorage();
  @override
  Future<Map<String, dynamic>?> read() async {
    final raw = await _storage.read(key: key);
    return raw == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> write(Map<String, dynamic> value) =>
      _storage.write(key: key, value: jsonEncode(value));
}

class MemoryTitleAwardStore extends TitleAwardStore {
  Map<String, dynamic>? data;
  @override
  Future<Map<String, dynamic>?> read() async => data == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map);
  @override
  Future<void> write(Map<String, dynamic> value) async {
    data = Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
  }
}

class _Ledger {
  _Ledger({
    this.initialized = false,
    Map<String, int>? seen,
    List<TitleAward>? pending,
  }) : seen = seen ?? {},
       pending = pending ?? [];
  final bool initialized;
  final Map<String, int> seen;
  final List<TitleAward> pending;
  Map<String, dynamic> toJson() => {
    'version': 1,
    'initialized': initialized,
    'seen': seen,
    'pending': pending.map((p) => p.toJson()).toList(),
  };
  factory _Ledger.fromJson(Map<String, dynamic> data) {
    if (data['version'] != 1 ||
        data['initialized'] is! bool ||
        data['seen'] is! Map ||
        data['pending'] is! List) {
      throw const FormatException('Invalid title ledger');
    }
    final seen = Map<String, int>.from(data['seen'] as Map);
    if (seen.values.any((rank) => rank < 0 || rank > 3)) {
      throw const FormatException('Invalid title tier');
    }
    return _Ledger(
      initialized: data['initialized'],
      seen: seen,
      pending: (data['pending'] as List)
          .map((p) => TitleAward.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(),
    );
  }
}

/// Stores a baseline and a durable notification queue; this never grants titles.
class TitleAwardController extends ChangeNotifier {
  TitleAwardController(this.source, this.store) : _account = source.account;
  final TitleAwardSource source;
  final TitleAwardStore store;
  final String _account;
  _Ledger? _ledger;
  Map<String, TitleAward> _verified = {};
  final _dismissedInSession = <String>{};
  Future<bool>? _checking;
  Future<void> _writing = Future.value();
  bool _disposed = false;
  TitleAward? get next {
    for (final award in _ledger?.pending ?? <TitleAward>[]) {
      if (!_dismissedInSession.contains(award.key) &&
          _verified.containsKey(award.key)) {
        return _verified[award.key];
      }
    }
    return null;
  }

  void _ensure() {
    if (_disposed || source.account != _account) {
      throw const ApiException('칭호 조회 계정이 변경됐어요.');
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<T> _writeSerial<T>(Future<T> Function() action) {
    final future = _writing.then((_) => action());
    _writing = future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }

  Future<bool> check() =>
      _checking ??= _check().whenComplete(() => _checking = null);
  Future<bool> _check() async {
    try {
      _ensure();
      if (_ledger == null) {
        final raw = await store.read();
        _ensure();
        _ledger = raw == null ? _Ledger() : _Ledger.fromJson(raw);
      }
      final snapshot = await source.scan();
      _ensure();
      final current = {for (final award in snapshot) award.key: award};
      return await _writeSerial(() async {
        _ensure();
        final previous = _ledger!;
        final seen = Map<String, int>.of(previous.seen);
        final pending = <TitleAward>[
          for (final award in previous.pending)
            if (current.containsKey(award.key) &&
                !_dismissedInSession.contains(award.key))
              current[award.key]!,
        ];
        for (final award in snapshot) {
          final oldRank = seen[award.identity];
          if (oldRank == null || award.rank > oldRank) {
            if (previous.initialized) pending.add(award);
            seen[award.identity] = award.rank;
          }
        }
        final next = _Ledger(initialized: true, seen: seen, pending: pending);
        if (jsonEncode(previous.toJson()) != jsonEncode(next.toJson())) {
          await store.write(next.toJson());
        }
        _ensure();
        _ledger = next;
        _verified = current;
        _changed();
        return true;
      });
    } catch (_) {
      _verified = {};
      _changed();
      return false;
    }
  }

  Future<bool> acknowledge(TitleAward award) async {
    if (_disposed || source.account != _account) return false;
    _dismissedInSession.add(award.key);
    _changed();
    try {
      return await _writeSerial(() async {
        _ensure();
        final ledger = _ledger;
        if (ledger == null) return false;
        final next = _Ledger(
          initialized: ledger.initialized,
          seen: ledger.seen,
          pending: ledger.pending.where((p) => p.key != award.key).toList(),
        );
        await store.write(next.toJson());
        _ensure();
        _ledger = next;
        _changed();
        return true;
      });
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
