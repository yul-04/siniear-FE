import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../../api/api_client.dart';
import '../profile/group_card_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/profile_photo_picker.dart';

class BadgeImage {
  const BadgeImage(
    this.bytes,
    this.contentType,
    this.filename, {
    this.previewAsset,
    this.cardAsset,
  });
  final Uint8List bytes;
  final String contentType, filename;

  /// Explicit local Figma fixture; never submitted to the upload API.
  final String? previewAsset, cardAsset;
  factory BadgeImage.preview() => BadgeImage(
    Uint8List(0),
    'image/png',
    '걷기동호회_배지.png',
    previewAsset: 'assets/cards/group-badge-preview-48.svg',
    cardAsset: 'assets/cards/group-badge-preview.svg',
  );
}

Future<BadgeImage> readBadgeImage(XFile file) async {
  final image = await readProfilePhoto(file, optimizeForUpload: false);
  return BadgeImage(image.bytes, image.contentType, file.name);
}

Future<BadgeImage?> pickBadgeImage() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 3000,
    maxHeight: 3000,
    imageQuality: 90,
    requestFullMetadata: false,
  );
  return file == null ? null : readBadgeImage(file);
}

Future<BadgeImage?> recoverBadgeImage() async {
  final result = await ImagePicker().retrieveLostData();
  if (result.exception != null) {
    throw const ApiException('선택했던 이미지를 다시 골라 주세요.');
  }
  return result.files?.isNotEmpty == true
      ? readBadgeImage(result.files!.first)
      : null;
}

class BadgeGroup {
  BadgeGroup(Map<String, dynamic> value) : values = Map.unmodifiable(value) {
    if (value['id'] is! String ||
        value['name'] is! String ||
        value['my_membership_status'] is! String) {
      throw const ApiException('동호회 정보를 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  String get name => values['name'] as String;
  bool get canManage => values['my_membership_status'] == 'owner';
  bool get hasBadge => (values['badge_url'] as String? ?? '').isNotEmpty;
}

abstract class ClubBadgeRepository {
  Future<BadgeGroup> load();
  Future<BadgeImage?> image(BadgeGroup group);
  Future<GroupCardData?> card();
  Future<Uint8List?> cardPhoto(GroupCardData card) async => null;
  Future<BadgeGroup> save(BadgeImage? selection);
}

class ApiClubBadgeRepository extends ClubBadgeRepository {
  ApiClubBadgeRepository(this.api, this.groupId);
  final ApiClient api;
  final String groupId;
  BadgeImage? _uploaded;
  String? _uploadedId;
  @override
  Future<BadgeGroup> load() async {
    final group = BadgeGroup(
      Map<String, dynamic>.from(
        await api.request('GET', 'groups/$groupId') as Map,
      ),
    );
    if (group.id != groupId) throw const ApiException('동호회 정보를 다시 확인해 주세요.');
    return group;
  }

  Future<void> _owner() async {
    final group = await load();
    if (!group.canManage || group.values['owner_id'] != api.config.seniorId) {
      throw const ApiException('회장만 배지를 등록·변경할 수 있어요.', status: 403);
    }
  }

  @override
  Future<BadgeImage?> image(BadgeGroup group) async => group.hasBadge
      ? BadgeImage(
          await api.request(
                'GET',
                'groups/$groupId/badge',
                bytesResponse: true,
                headers: {'Accept': 'image/jpeg'},
              )
              as Uint8List,
          'image/jpeg',
          '등록된 배지 이미지',
        )
      : null;
  @override
  Future<GroupCardData?> card() async {
    final rows = await api.all('me/memberships');
    final matches = rows.where((r) => r['group_id'] == groupId);
    if (matches.isEmpty) return null;
    final membership = matches.first;
    final card = GroupCardData(
      Map<String, dynamic>.from(
        await api.request('GET', 'cards/${membership['card_id']}') as Map,
      ),
    );
    if (card.groupId != groupId || card.membershipId != membership['id']) {
      throw const ApiException('현재 소속 명함을 확인해 주세요.');
    }
    return card;
  }

  @override
  Future<Uint8List?> cardPhoto(GroupCardData card) async {
    if (card.text('photo_url').isEmpty) return null;
    final profiles = ApiProfileRepository(api);
    final profile = await profiles.load();
    return profile.text('photo_id').isEmpty
        ? null
        : profiles.photo(profile.text('photo_id'));
  }

  @override
  Future<BadgeGroup> save(BadgeImage? selection) async {
    await _owner();
    String? badgeId;
    if (selection != null) {
      if (selection.bytes.isEmpty ||
          !['image/png', 'image/jpeg'].contains(selection.contentType)) {
        throw const ApiException('PNG·JPG 이미지를 다시 선택해 주세요.');
      }
      if (!identical(_uploaded, selection)) {
        final data = await api.request(
          'POST',
          'group-badges',
          fileBytes: selection.bytes,
          fileName: selection.filename,
          fileContentType: selection.contentType,
        );
        if (data is! Map || data['badge_id'] is! String) {
          throw const ApiException('업로드 결과를 확인하지 못했어요.', uncertain: true);
        }
        _uploadedId = data['badge_id'] as String;
        _uploaded = selection;
      }
      badgeId = _uploadedId;
    }
    final result = await api.request(
      'PATCH',
      'groups/$groupId',
      body: {'badge_id': badgeId},
    );
    final BadgeGroup group;
    try {
      group = BadgeGroup(Map<String, dynamic>.from(result as Map));
    } on Object {
      throw const ApiException('등록 결과를 확인하지 못했어요.', uncertain: true);
    }
    if (group.id != groupId || group.hasBadge != (selection != null)) {
      throw const ApiException('등록 결과를 다시 확인해 주세요.', uncertain: true);
    }
    return group;
  }
}

class LocalClubBadgeRepository extends ClubBadgeRepository {
  LocalClubBadgeRepository({
    String groupId = 'walking',
    String name = '동작구 걷기 동호회',
    bool registered = false,
  }) : _group = BadgeGroup({
         'id': groupId,
         'name': name,
         'my_membership_status': 'owner',
         'badge_url': registered ? 'local' : null,
       }),
       _image = registered ? BadgeImage.preview() : null;
  BadgeGroup _group;
  BadgeImage? _image;
  @override
  Future<BadgeGroup> load() async => _group;
  @override
  Future<BadgeImage?> image(BadgeGroup group) async => _image;
  @override
  Future<GroupCardData?> card() async {
    final sample = LocalGroupCardRepository.preview().cards.last;
    return GroupCardData({
      ...sample.values,
      'group': {...sample.group, 'id': _group.id, 'name': _group.name},
      'fields': {...sample.values['fields'] as Map, 'title': '회원'},
    });
  }

  @override
  Future<BadgeGroup> save(BadgeImage? selection) async {
    _image = selection;
    return _group = BadgeGroup({
      ..._group.values,
      'badge_url': selection == null ? null : 'local',
    });
  }
}
