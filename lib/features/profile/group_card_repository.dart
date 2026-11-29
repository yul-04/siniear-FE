import 'dart:typed_data';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart' show apiKoreaTime;

class GroupCardData {
  GroupCardData(Map<String, dynamic> data, {this.badgeAsset})
    : values = Map.unmodifiable(data) {
    if (data['kind'] != 'group' ||
        data['id'] is! String ||
        data['name'] is! String ||
        data['membership_id'] is! String ||
        data['group'] is! Map ||
        data['fields'] is! Map ||
        data['visible_fields'] is! List) {
      throw const ApiException('모임 명함 응답 형식을 확인해 주세요.');
    }
    if (group['id'] is! String ||
        group['name'] is! String ||
        group['joined_at'] is! String) {
      throw const ApiException('모임 명함의 소속 정보를 확인해 주세요.');
    }
    try {
      apiKoreaTime(group['joined_at'] as String);
    } on FormatException {
      throw const ApiException('모임 가입 날짜를 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  final String? badgeAsset;
  Map<String, dynamic> get group =>
      Map<String, dynamic>.from(values['group'] as Map);
  String get id => values['id'] as String;
  int get version => values['version'] as int;
  String get name => values['name'] as String;
  String get groupId => group['id'] as String;
  String get groupName => group['name'] as String;
  String get membershipId => values['membership_id'] as String;
  String? get selectedTitleId => values['selected_title_id'] as String?;
  TitleTier? get selectedTitleTier =>
      TitleTier.decode(values['selected_title_tier'] as String?);
  GroupCardTitle get title {
    final label = text('title');
    return GroupCardTitle(
      selectedTitleId ?? '',
      label.isEmpty ? '회원' : label,
      tier: label.isEmpty
          ? null
          : selectedTitleTier ??
                TitleTier.decode(
                  (values['fields'] as Map)['title_tier'] as String?,
                ),
    );
  }

  GroupCardTitle titleFor(Iterable<GroupCardTitle> earnedTitles) {
    final selected = earnedTitles.where((title) => title.id == selectedTitleId);
    return selected.isNotEmpty ? selected.first : title;
  }

  bool get hasBadge =>
      badgeAsset != null || (group['badge_url'] as String? ?? '').isNotEmpty;
  bool has(String key) =>
      (values['visible_fields'] as List).contains(key) &&
      (values['fields'] as Map).containsKey(key);
  String text(String key) {
    if (!has(key)) return '';
    final value = (values['fields'] as Map)[key];
    return value is String
        ? value
        : value is List
        ? value.whereType<String>().join(' · ')
        : '';
  }

  String membershipLabel(DateTime now) {
    final date = apiKoreaTime(group['joined_at'] as String);
    var years = now.year - date.year;
    if (DateTime(now.year, date.month, date.day).isAfter(now)) years--;
    final year = years < 0 ? 1 : years + 1;
    String two(int n) => n.toString().padLeft(2, '0');
    return '가입 $year년차 · ${date.year}.${two(date.month)}.${two(date.day)} 가입';
  }
}

enum TitleTier {
  silver('실버'),
  gold('골드'),
  diamond('다이아몬드');

  const TitleTier(this.label);
  final String label;
  static TitleTier? decode(String? value) {
    if (value == null) return null;
    for (final tier in values) {
      if (tier.name == value) return tier;
    }
    throw const ApiException('칭호 등급을 확인해 주세요.');
  }
}

String formatGroupCardTitle(String title, TitleTier? tier) => title.isEmpty
    ? '회원'
    : tier == null
    ? title
    : '$title | ${tier.label}';

class GroupCardTitle {
  const GroupCardTitle(this.id, this.label, {this.tier});
  final String id, label;
  final TitleTier? tier;
  String get displayLabel => formatGroupCardTitle(label, tier);
}

abstract class GroupCardRepository {
  Future<List<GroupCardData>> load();
  Future<List<GroupCardTitle>> titles(GroupCardData card);
  Future<GroupCardData> save(
    GroupCardData card,
    Map<String, dynamic> changes,
  ) => throw const ApiException('명함 저장을 지원하지 않아요.');
  Future<Uint8List?> badge(GroupCardData card) async => null;
  Future<Uint8List?> photo(GroupCardData card) async => null;
}

class ApiGroupCardRepository extends GroupCardRepository {
  ApiGroupCardRepository(this.api);
  final ApiClient api;
  @override
  Future<GroupCardData> save(
    GroupCardData card,
    Map<String, dynamic> changes,
  ) async {
    if (changes.isEmpty) return card;
    final value = await api.request(
      'PATCH',
      'cards/${card.id}',
      headers: {'If-Match': '"${card.version}"'},
      body: {...changes, 'color_code': card.values['color_code'] ?? '#1D961B'},
    );
    final saved = GroupCardData(Map<String, dynamic>.from(value as Map));
    if (saved.id != card.id ||
        saved.membershipId != card.membershipId ||
        saved.groupId != card.groupId) {
      throw const ApiException('현재 소속과 명함 정보를 다시 확인해 주세요.');
    }
    return saved;
  }

  @override
  Future<List<GroupCardData>> load() async {
    final memberships = await api.all('me/memberships');
    return Future.wait(
      memberships.map((membership) async {
        final value = Map<String, dynamic>.from(
          await api.request('GET', 'cards/${membership['card_id']}') as Map,
        );
        final card = GroupCardData(value);
        if (card.membershipId != membership['id'] ||
            card.groupId != membership['group_id']) {
          throw const ApiException('현재 소속과 명함 정보를 다시 확인해 주세요.');
        }
        return card;
      }),
    );
  }

  @override
  Future<List<GroupCardTitle>> titles(GroupCardData card) async {
    final data = await api.request(
      'GET',
      'me/memberships/${card.membershipId}/titles',
    );
    if (data is! Map || data['items'] is! List) {
      throw const ApiException('활동 칭호 응답을 확인해 주세요.');
    }
    return (data['items'] as List)
        .map(
          (row) => GroupCardTitle(
            row['id'] as String,
            row['label'] as String,
            tier: TitleTier.decode(row['tier'] as String?),
          ),
        )
        .toList();
  }

  @override
  Future<Uint8List?> badge(GroupCardData card) async => card.hasBadge
      ? await api.request(
              'GET',
              'groups/${card.groupId}/badge',
              bytesResponse: true,
              headers: {'Accept': 'image/jpeg,image/png'},
            )
            as Uint8List
      : null;
  @override
  Future<Uint8List?> photo(GroupCardData card) async =>
      card.text('photo_url').isNotEmpty
      ? await api.request(
              'GET',
              'cards/${card.id}/photo',
              bytesResponse: true,
              headers: {'Accept': 'image/jpeg,image/png'},
            )
            as Uint8List
      : null;
}

/// Explicit local review data; production never creates a group card here.
class LocalGroupCardRepository extends GroupCardRepository {
  LocalGroupCardRepository({
    this.cards = const [],
    this.awardedTitles = const {},
  });
  final List<GroupCardData> cards;
  final Map<String, List<GroupCardTitle>> awardedTitles;
  final Map<String, GroupCardData> _saved = {};
  @override
  Future<List<GroupCardData>> load() async => [
    for (final card in cards) _saved[card.id] ?? card,
  ];
  @override
  Future<GroupCardData> save(
    GroupCardData card,
    Map<String, dynamic> changes,
  ) async {
    final current = _saved[card.id] ?? card;
    if (current.version != card.version) {
      throw const ApiException('다른 곳에서 명함이 변경됐어요.', status: 409);
    }
    if (changes.isEmpty) return current;
    final values = {
      ...current.values,
      ...changes,
      'version': current.version + 1,
    };
    final fields = Map<String, dynamic>.from(current.values['fields'] as Map);
    final visible = values['visible_fields'] as List;
    for (final key in ['role', 'group_intro']) {
      if (visible.contains(key) && values[key] != null) {
        fields[key] = values[key];
      } else {
        fields.remove(key);
      }
    }
    final selected = (await titles(
      card,
    )).where((t) => t.id == values['selected_title_id']);
    values['selected_title_tier'] = selected.isEmpty
        ? null
        : selected.first.tier?.name;
    if (visible.contains('title') && selected.isNotEmpty) {
      fields['title'] = selected.first.label;
      if (selected.first.tier != null) {
        fields['title_tier'] = selected.first.tier!.name;
      } else {
        fields.remove('title_tier');
      }
    } else {
      fields.remove('title');
      fields.remove('title_tier');
    }
    return _saved[card.id] = GroupCardData({
      ...values,
      'fields': fields,
    }, badgeAsset: card.badgeAsset);
  }

  @override
  Future<List<GroupCardTitle>> titles(GroupCardData card) async =>
      awardedTitles[card.membershipId] ?? const [];
  factory LocalGroupCardRepository.preview() {
    GroupCardData item(String id, String name, {bool badge = false}) =>
        GroupCardData({
          'kind': 'group',
          'id': 'card-$id',
          'name': '햇살산책',
          'version': 1,
          'template_key': 'default',
          'color_code': '#1D961B',
          'role': badge ? '산책 동행 도우미' : '도구 사용 도우미',
          'group_intro': badge
              ? '함께 걷고 이야기하며\n동네 이웃과 가까워져요'
              : '만들고 고치는 경험을\n이웃과 나누고 싶어요',
          'membership_id': 'membership-$id',
          'selected_title_id': 'founder-$id',
          'group': {
            'id': id,
            'name': name,
            'badge_url': badge ? 'registered' : null,
            'joined_at': '2026-11-01T00:00:00+09:00',
          },
          'visible_fields': [
            'age_band',
            'avatar_key',
            'title',
            'role',
            'group_intro',
          ],
          'fields': {
            'age_band': '60대',
            'avatar_key': 'default',
            'title': '창립 멤버',
            'role': badge ? '산책 동행 도우미' : '도구 사용 도우미',
            'group_intro': badge
                ? '함께 걷고 이야기하며 동네 이웃과 가까워져요'
                : '만들고 고치는 경험을 이웃과 나누고 싶어요',
          },
        }, badgeAsset: badge ? 'assets/cards/group-badge-preview.svg' : null);
    final cards = [
      item('workshop', '우리동네 공작소'),
      item('walking', '동작구 걷기 동호회', badge: true),
    ];
    return LocalGroupCardRepository(
      cards: cards,
      awardedTitles: {
        for (final card in cards)
          card.membershipId: [
            GroupCardTitle(card.selectedTitleId!, '창립 멤버'),
            GroupCardTitle('regular-${card.groupId}', '프로참석러'),
            GroupCardTitle('master-${card.groupId}', '번개모임마스터'),
          ],
      },
    );
  }
}
