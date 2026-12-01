import 'dart:typed_data';
import '../../api/api_client.dart';
import '../../design_system/redesign/redesign.dart';
import 'profile_repository.dart';

const _templates = {
  SiniearPersonalCardStyle.basic: 'default',
  SiniearPersonalCardStyle.pattern: 'classic',
  SiniearPersonalCardStyle.gradient: 'fresh_start',
};
// API enum values remain stable when the Figma display palette changes.
const _colors = {
  SiniearCardColor.red: '#F02820',
  SiniearCardColor.blue: '#2062D1',
  SiniearCardColor.green: '#1D961B',
  SiniearCardColor.purple: '#8D49CF',
  SiniearCardColor.pink: '#E64C94',
};

class PersonalCardSettings {
  const PersonalCardSettings({
    this.style = SiniearPersonalCardStyle.basic,
    this.color = SiniearCardColor.green,
    this.visibleFields = const [
      'intro',
      'age_band',
      'avatar_key',
      'photo_url',
      'job_title',
      'activity_goals',
      'interests',
    ],
  });
  final SiniearPersonalCardStyle style;
  final SiniearCardColor color;
  final List<String> visibleFields;
  Map<String, dynamic> toJson() => {
    'template_key': _templates[style],
    'color_code': _colors[color],
    'visible_fields': visibleFields,
  };
  PersonalCardSettings copy({
    SiniearPersonalCardStyle? style,
    SiniearCardColor? color,
    List<String>? visibleFields,
  }) => PersonalCardSettings(
    style: style ?? this.style,
    color: color ?? this.color,
    visibleFields: visibleFields == null
        ? this.visibleFields
        : List<String>.unmodifiable(visibleFields),
  );
  bool sameAs(PersonalCardSettings other) =>
      style == other.style &&
      color == other.color &&
      visibleFields.length == other.visibleFields.length &&
      visibleFields.toSet().containsAll(other.visibleFields);
  factory PersonalCardSettings.fromJson(Map<String, dynamic> data) {
    final style = _templates.entries.where(
      (e) => e.value == data['template_key'],
    );
    final color = _colors.entries.where((e) => e.value == data['color_code']);
    if (style.isEmpty || color.isEmpty || data['visible_fields'] is! List) {
      throw const ApiException('명함 응답 형식을 확인해 주세요.');
    }
    return PersonalCardSettings(
      style: style.single.key,
      color: color.single.key,
      visibleFields: List<String>.unmodifiable(
        (data['visible_fields'] as List).cast<String>(),
      ),
    );
  }
}

class PersonalCard {
  PersonalCard({
    required this.id,
    required this.version,
    required this.name,
    required this.settings,
    required Map<String, dynamic> fields,
  }) : fields = Map.unmodifiable(fields);
  final String id, name;
  final int version;
  final PersonalCardSettings settings;
  final Map<String, dynamic> fields;
  factory PersonalCard.fromJson(Map<String, dynamic> data) {
    if (data['kind'] != 'personal' ||
        data['id'] is! String ||
        data['version'] is! int ||
        (data['version'] as int) < 1 ||
        data['name'] is! String ||
        data['fields'] is! Map) {
      throw const ApiException('개인 명함 응답 형식을 확인해 주세요.');
    }
    return PersonalCard(
      id: data['id'] as String,
      version: data['version'] as int,
      name: data['name'] as String,
      settings: PersonalCardSettings.fromJson(data),
      fields: Map<String, dynamic>.from(data['fields'] as Map),
    );
  }
}

/// Never fill a hidden field with a private-profile value on a saved card.
class PersonalCardContent {
  PersonalCardContent({required this.name, required this.fields});
  final String name;
  final Map<String, dynamic> fields;
  String text(String key, {String separator = '\n'}) {
    final value = fields[key];
    return value is String
        ? value
        : value is List
        ? value.whereType<String>().join(separator)
        : '';
  }

  factory PersonalCardContent.fromProfile(
    ProfileData profile,
    PersonalCardSettings settings,
  ) => PersonalCardContent(
    name: profile.text('card_name_mode') == 'name'
        ? profile.displayName
        : profile.nickname,
    fields: {
      for (final key in settings.visibleFields)
        if (profile.values[key] != null) key: profile.values[key],
      if (settings.visibleFields.contains('photo_url') &&
          profile.text('photo_id').isNotEmpty)
        'photo_url': 'profile-photo',
    },
  );
  factory PersonalCardContent.saved(PersonalCard card) => PersonalCardContent(
    name: card.name,
    fields: {
      for (final key in card.settings.visibleFields)
        if (card.fields.containsKey(key)) key: card.fields[key],
    },
  );
}

abstract class PersonalCardRepository {
  Future<PersonalCard?> load();
  Future<PersonalCard> save(
    PersonalCard? original,
    PersonalCardSettings settings,
  );
  Future<Uint8List?> photo(PersonalCard card, {ProfileData? profile}) async =>
      null;
  bool get isLocal => false;
}

class ApiPersonalCardRepository extends PersonalCardRepository {
  ApiPersonalCardRepository(this.api);
  final ApiClient api;
  @override
  Future<PersonalCard?> load() async {
    final rows = await api.all('me/cards');
    final personal = rows.where((r) => r['kind'] == 'personal');
    if (personal.isEmpty) return null;
    if (personal.length != 1) throw const ApiException('개인 명함 목록을 확인해 주세요.');
    return PersonalCard.fromJson(
      Map<String, dynamic>.from(
        await api.request('GET', 'cards/${personal.single['id']}') as Map,
      ),
    );
  }

  @override
  Future<PersonalCard> save(
    PersonalCard? original,
    PersonalCardSettings settings,
  ) async {
    if (original != null && original.settings.sameAs(settings)) return original;
    final body = settings.toJson();
    // Include color explicitly: the API's PATCH schema declares a green default.
    if (original != null &&
        original.settings.visibleFields.length ==
            settings.visibleFields.length &&
        original.settings.visibleFields.toSet().containsAll(
          settings.visibleFields,
        )) {
      body.remove('visible_fields');
    }
    final data = await api.request(
      original == null ? 'POST' : 'PATCH',
      original == null ? 'me/cards' : 'cards/${original.id}',
      body: body,
      headers: original == null ? null : {'If-Match': '"${original.version}"'},
    );
    return PersonalCard.fromJson(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<Uint8List?> photo(PersonalCard card, {ProfileData? profile}) async {
    if (PersonalCardContent.saved(card).text('photo_url').isEmpty) return null;
    final account =
        '${api.config.origin}|${api.config.userId}|${api.config.seniorId}';
    void checkAccount() {
      if (account !=
          '${api.config.origin}|${api.config.userId}|${api.config.seniorId}') {
        throw const ApiException('로그인 계정이 변경됐어요. 명함을 다시 열어 주세요.');
      }
    }

    final profiles = ApiProfileRepository(api);
    final owner = profile ?? await profiles.load();
    checkAccount();
    if (owner.id != api.config.seniorId) {
      throw const ApiException('현재 계정의 프로필 사진을 다시 확인해 주세요.');
    }
    final photoId = owner.text('photo_id');
    if (photoId.isEmpty) return null;
    // /cards/{id}/photo is for an exchange recipient, not the card owner.
    final bytes = await profiles.photo(photoId);
    checkAccount();
    return bytes;
  }
}

class LocalPersonalCardRepository extends PersonalCardRepository {
  LocalPersonalCardRepository(this.profiles);
  final ProfileRepository profiles;
  PersonalCard? _card;
  @override
  bool get isLocal => true;
  Future<PersonalCard> _view(
    String id,
    int version,
    PersonalCardSettings settings,
  ) async {
    final content = PersonalCardContent.fromProfile(
      await profiles.load(),
      settings,
    );
    return PersonalCard(
      id: id,
      version: version,
      name: content.name,
      settings: settings,
      fields: content.fields,
    );
  }

  @override
  Future<PersonalCard?> load() async =>
      _card == null ? null : _view(_card!.id, _card!.version, _card!.settings);
  @override
  Future<PersonalCard> save(
    PersonalCard? original,
    PersonalCardSettings settings,
  ) async => _card = await _view(
    original?.id ?? 'local-personal-card',
    (original?.version ?? 0) + 1,
    settings,
  );
  @override
  Future<Uint8List?> photo(PersonalCard card, {ProfileData? profile}) async {
    if (PersonalCardContent.saved(card).text('photo_url').isEmpty) return null;
    final id = (profile ?? await profiles.load()).text('photo_id');
    return id.isEmpty ? null : profiles.photo(id);
  }
}
