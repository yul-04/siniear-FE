import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../api/api_client.dart';
import 'profile_repository.dart';
import 'personal_card_repository.dart';

class InterviewView {
  InterviewView(Map<String, dynamic> json) : values = Map.unmodifiable(json) {
    if (json['id'] is! String ||
        json['version'] is! int ||
        json['profile_version'] is! int ||
        (json['version'] as int) < 1 ||
        (json['profile_version'] as int) < 1 ||
        (json['draft'] != null && json['draft'] is! Map) ||
        (json['status'] == 'ready' && json['draft'] is! Map) ||
        !['active', 'ready', 'confirmed'].contains(json['status']) ||
        (json['status'] == 'active' &&
            (json['next_question'] is! Map ||
                questionKey == null ||
                questionText == null))) {
      throw const ApiException('대화 응답 형식을 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  String get status => values['status'] as String;
  int get version => values['version'] as int;
  int get profileVersion => values['profile_version'] as int;
  String? get questionKey =>
      (values['next_question'] as Map?)?['key'] as String?;
  String? get questionText =>
      (values['next_question'] as Map?)?['text'] as String?;
  Map<String, dynamic>? get draft => values['draft'] == null
      ? null
      : Map<String, dynamic>.from(values['draft'] as Map);
}

abstract class InterviewStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> data);
  Future<void> clear();
}

class SecureInterviewStore extends InterviewStore {
  SecureInterviewStore(ApiClient api)
    : _key =
          'siniear.interview.${Uri.encodeComponent(api.config.origin)}.${api.config.userId}.${api.config.seniorId}';
  final String _key;
  final _storage = const FlutterSecureStorage();
  @override
  Future<Map<String, dynamic>?> read() async {
    final value = await _storage.read(key: _key);
    return value == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(value) as Map);
  }

  @override
  Future<void> write(Map<String, dynamic> data) =>
      _storage.write(key: _key, value: jsonEncode(data));
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class MemoryInterviewStore extends InterviewStore {
  Map<String, dynamic>? data;
  @override
  Future<Map<String, dynamic>?> read() async => data == null
      ? null
      : jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
  @override
  Future<void> write(Map<String, dynamic> value) async {
    data = jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
  }

  @override
  Future<void> clear() async {
    data = null;
  }
}

abstract class InterviewRepository {
  Future<InterviewView> start(String key);
  Future<InterviewView> read(String id);
  Future<InterviewView> answer(
    String id,
    Map<String, dynamic> body,
    String key,
  );
  Future<Map<String, dynamic>> preview(String id, Map<String, dynamic> body);
  Future<ProfileData> confirm(String id, Map<String, dynamic> body, String key);
  List<Map<String, dynamic>> get previewMessages => const [];
}

class ApiInterviewRepository extends InterviewRepository {
  ApiInterviewRepository(this.api);
  final ApiClient api;
  InterviewView _view(dynamic json) =>
      InterviewView(Map<String, dynamic>.from(json as Map));
  @override
  Future<InterviewView> start(String key) async => _view(
    await api.request('POST', 'interviews', headers: {'Idempotency-Key': key}),
  );
  @override
  Future<InterviewView> read(String id) async =>
      _view(await api.request('GET', 'interviews/$id'));
  @override
  Future<InterviewView> answer(
    String id,
    Map<String, dynamic> body,
    String key,
  ) async => _view(
    await api.request(
      'POST',
      'interviews/$id/answers',
      body: body,
      headers: {'Idempotency-Key': key},
    ),
  );
  @override
  Future<Map<String, dynamic>> preview(
    String id,
    Map<String, dynamic> body,
  ) async => Map<String, dynamic>.from(
    await api.request('POST', 'interviews/$id/preview', body: body) as Map,
  );
  @override
  Future<ProfileData> confirm(
    String id,
    Map<String, dynamic> body,
    String key,
  ) async {
    final result = await api.request(
      'POST',
      'interviews/$id/confirm',
      body: body,
      headers: {'Idempotency-Key': key},
    );
    return ProfileData(Map<String, dynamic>.from(result['profile'] as Map));
  }
}

/// Journal accepted turns and the exact pending mutation before sending it.
/// The server read API returns state, not a historical chat transcript.
class InterviewController extends ChangeNotifier {
  InterviewController(this.repository, this.store);
  final InterviewRepository repository;
  final InterviewStore store;
  InterviewView? view;
  List<Map<String, dynamic>> messages = [];
  Map<String, dynamic>? pending;
  ProfileData? savedProfile;
  bool busy = false, conflict = false, _disposed = false, _loaded = false;
  String? error;
  ApiException? failure;
  bool get canAnswer =>
      _loaded &&
      !busy &&
      !conflict &&
      pending == null &&
      view?.status == 'active';
  bool get canReview =>
      _loaded &&
      !busy &&
      !conflict &&
      pending == null &&
      view?.status == 'ready' &&
      view?.draft != null;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  String _key() => List.generate(
    24,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  Future<void> _persist() => store.write({
    'view': view?.values,
    'messages': messages,
    'pending': pending,
  });
  void _question() {
    final current = view;
    if (current?.questionText == null) return;
    final id = 'q:${current!.version}:${current.questionKey}';
    if (!messages.any((m) => m['id'] == id)) {
      messages.add({'id': id, 'user': false, 'text': current.questionText});
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    failure = null;
    _changed();
    try {
      await action();
    } on Object catch (e) {
      failure = e is ApiException ? e : null;
      conflict = e is ApiException && e.status == 409;
      error = conflict
          ? '다른 곳에서 대화나 프로필이 변경됐어요. 입력 내용을 유지했으니 최신 상태를 확인해 주세요.'
          : e is ApiException
          ? e.message
          : '대화를 처리하지 못했어요. 다시 시도해 주세요.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> open() => _run(() async {
    _loaded = false;
    savedProfile = null;
    final data = await store.read();
    if (data == null) {
      view = null;
      messages = [];
      pending = null;
    }
    if (data != null) {
      view = data['view'] == null
          ? null
          : InterviewView(Map<String, dynamic>.from(data['view'] as Map));
      messages = (data['messages'] as List)
          .map((m) => Map<String, dynamic>.from(m as Map))
          .toList();
      pending = data['pending'] == null
          ? null
          : Map<String, dynamic>.from(data['pending'] as Map);
    }
    if (pending != null) {
      await _perform();
      return;
    }
    if (view != null) {
      view = await repository.read(view!.id);
      _loaded = true;
      _question();
      if (view!.status == 'confirmed') {
        await store.clear();
      } else {
        await _persist();
      }
    } else {
      pending = {'kind': 'start', 'key': _key()};
      await _persist();
      await _perform();
    }
  });
  Future<void> answer(String text, {bool skip = false}) async {
    if (!canAnswer || (!skip && text.trim().isEmpty)) return;
    if (text.trim().runes.length > 2000) {
      error = '이야기는 2,000자 이내로 입력해 주세요.';
      _changed();
      return;
    }
    await _run(() async {
      pending = {
        'kind': 'answer',
        'key': _key(),
        'id': view!.id,
        'text': skip ? '이 질문은 건너뛰었어요' : text.trim(),
        'body': {
          'version': view!.version,
          'question_key': view!.questionKey,
          if (!skip) 'answer': text.trim(),
          'skip': skip,
        },
      };
      await _persist();
      await _perform();
    });
  }

  Future<void> confirm(Map<String, dynamic> body) async {
    if (!canReview) return;
    await _run(() async {
      pending = {
        'kind': 'confirm',
        'key': _key(),
        'id': view!.id,
        'body': body,
      };
      await _persist();
      await _perform();
    });
  }

  /// N02 may save a reviewed draft through the profile API when the original
  /// interview's profile version is obsolete. It does not confirm that interview.
  Future<void> finishProfileSave(ProfileData profile) async {
    await store.clear();
    savedProfile = profile;
    view = null;
    pending = null;
    conflict = false;
    failure = null;
    error = null;
    _loaded = false;
    _changed();
  }

  Future<void> retry() => _run(() async {
    if (pending != null) {
      await _perform();
    } else {
      await _reload();
    }
  });
  Future<void> reload() => _run(_reload);
  Future<void> _reload() async {
    if (view == null) {
      pending ??= {'kind': 'start', 'key': _key()};
      await _persist();
      await _perform();
      return;
    }
    final fresh = await repository.read(view!.id);
    view = fresh;
    _loaded = true;
    pending = null;
    conflict = false;
    _question();
    if (view!.status == 'confirmed') {
      await store.clear();
    } else {
      await _persist();
    }
  }

  Future<void> _perform() async {
    final op = pending!;
    try {
      if (op['kind'] == 'confirm') {
        final saved = await repository.confirm(
          op['id'] as String,
          Map<String, dynamic>.from(op['body'] as Map),
          op['key'] as String,
        );
        await store.clear();
        savedProfile = saved;
        pending = null;
        return;
      }
      final result = op['kind'] == 'start'
          ? await repository.start(op['key'] as String)
          : await repository.answer(
              op['id'] as String,
              Map<String, dynamic>.from(op['body'] as Map),
              op['key'] as String,
            );
      view = result;
      _loaded = true;
      if (op['kind'] == 'start' && messages.isEmpty) {
        messages.addAll(repository.previewMessages);
      }
      if (op['kind'] == 'answer' &&
          !messages.any((m) => m['id'] == op['key'])) {
        messages.add({'id': op['key'], 'user': true, 'text': op['text']});
      }
      _question();
      pending = null;
      conflict = false;
      await _persist();
    } on Object catch (e) {
      pending = op;
      // Definite validation failures may be edited; uncertain outcomes must replay.
      if (e is ApiException && !e.uncertain && [400, 422].contains(e.status)) {
        pending = null;
        await _persist();
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Two-turn demo for explicit local previews only. Production uses server text.
class LocalInterviewRepository extends InterviewRepository {
  LocalInterviewRepository(
    this.profiles,
    this.cards, {
    this.completedPreview = false,
  });
  final ProfileRepository profiles;
  final PersonalCardRepository cards;
  final bool completedPreview;
  InterviewView? _view;
  final _results = <String, InterviewView>{};
  static const _sampleDraft = {
    'experience': '설비 관리 30년',
    'interests': ['목공', '스마트폰 사진'],
  };
  @override
  List<Map<String, dynamic>> get previewMessages => completedPreview
      ? [
          {'id': 'demo1', 'user': false, 'text': '어떤 일을 하셨나요'},
          {
            'id': 'demo2',
            'user': true,
            'text': '30년간 설비를 관리했어요\n고장 원인을 찾고 공구를 다뤘어요',
          },
          {'id': 'demo3', 'user': false, 'text': '앞으로 어떤 하루를 보내고 싶으세요'},
          {
            'id': 'demo4',
            'user': true,
            'text': '목공과 스마트폰 사진을 배우고\n이웃과 생활용품을 만들고 싶어요',
          },
        ]
      : [];
  @override
  Future<InterviewView> start(String key) async {
    if (_results[key] != null) return _results[key]!;
    final profile = await profiles.load();
    return _results[key] = _view = InterviewView({
      'id': 'local-interview',
      'status': completedPreview ? 'ready' : 'active',
      'version': completedPreview ? 3 : 1,
      'profile_version': profile.version,
      'next_question': completedPreview
          ? null
          : {'key': 'experience', 'kind': 'main', 'text': '어떤 일을 하셨나요'},
      'draft': completedPreview ? _sampleDraft : null,
    });
  }

  @override
  Future<InterviewView> read(String id) async => _view!;
  @override
  Future<InterviewView> answer(
    String id,
    Map<String, dynamic> body,
    String key,
  ) async {
    if (_results[key] != null) return _results[key]!;
    if (body['version'] != _view!.version) {
      throw const ApiException('대화가 변경됐어요.', status: 409);
    }
    final second = _view!.version == 2;
    final draft = {
      ...?_view!.draft,
      if (body['skip'] != true)
        (second ? 'activity_goals' : 'experience'): second
            ? [body['answer']]
            : body['answer'],
    };
    return _results[key] = _view = InterviewView({
      ..._view!.values,
      'version': _view!.version + 1,
      'status': second ? 'ready' : 'active',
      'next_question': second
          ? null
          : {
              'key': 'activity_goals',
              'kind': 'main',
              'text': '앞으로 어떤 하루를 보내고 싶으세요',
            },
      'draft': draft,
    });
  }

  @override
  Future<Map<String, dynamic>> preview(
    String id,
    Map<String, dynamic> body,
  ) async {
    final profile = await profiles.load();
    final updated = ProfileData({
      ...profile.values,
      ...Map<String, dynamic>.from(body['profile'] as Map),
    });
    final settings = PersonalCardSettings.fromJson(body);
    final content = PersonalCardContent.fromProfile(updated, settings);
    return {
      'kind': 'personal',
      'name': content.name,
      'fields': content.fields,
      ...settings.toJson(),
    };
  }

  final _confirmed = <String, ProfileData>{};
  @override
  Future<ProfileData> confirm(
    String id,
    Map<String, dynamic> body,
    String key,
  ) async {
    if (_confirmed[key] != null) return _confirmed[key]!;
    final original = await profiles.load();
    if (original.version != body['profile_version']) {
      throw const ApiException('프로필이 변경됐어요.', status: 409);
    }
    final profile = await profiles.save(
      original,
      ProfileDraft(Map<String, dynamic>.from(body['profile'] as Map)),
    );
    await cards.save(await cards.load(), PersonalCardSettings.fromJson(body));
    _view = InterviewView({
      ..._view!.values,
      'status': 'confirmed',
      'next_question': null,
    });
    return _confirmed[key] = profile;
  }
}
