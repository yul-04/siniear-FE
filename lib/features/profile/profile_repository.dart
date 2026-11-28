import 'dart:convert';
import 'dart:typed_data';
import '../../api/api_client.dart';

class ProfileData {
  ProfileData(Map<String, dynamic> data) : values = Map.unmodifiable(data) {
    if ([
          'id',
          'nickname',
          'region_code',
        ].any((key) => data[key] is! String || (data[key] as String).isEmpty) ||
        data['version'] is! int ||
        (data['version'] as int) < 1) {
      throw const ApiException('프로필 응답 형식을 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  int get version => values['version'] as int;
  String get nickname => values['nickname'] as String;
  String? get name => values['name'] as String?;
  String get displayName => name ?? nickname;
  String get regionCode => values['region_code'] as String;
  String text(String key) => values[key] as String? ?? '';
  List<String> list(String key) =>
      (values[key] as List? ?? const []).cast<String>();
  static ProfileData get sample => ProfileData({
    'id': 'preview-profile',
    'user_id': 'preview-user',
    'version': 1,
    'name': '홍길동',
    'nickname': '홍길동',
    'region_code': '11590',
    'card_name_mode': 'name',
    'avatar_key': 'default',
    'photo_id': null,
  });
}

class ProfilePhoto {
  const ProfilePhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
  String get filename =>
      contentType == 'image/png' ? 'profile.png' : 'profile.jpg';
}

class ProfileDraft {
  const ProfileDraft(this.fields, {this.photo});
  final Map<String, dynamic> fields;
  final ProfilePhoto? photo;
  Map<String, dynamic> changes(ProfileData original) => {
    for (final entry in fields.entries)
      if (jsonEncode(
            original.values[entry.key] ??
                (entry.value is List ? const [] : null),
          ) !=
          jsonEncode(entry.value))
        entry.key: entry.value,
  };
}

abstract class ProfileRepository {
  Future<ProfileData> load();
  Future<ProfileData> save(ProfileData original, ProfileDraft draft);
  Future<Uint8List?> photo(String id) async => null;
  bool get isLocal => false;
  bool get requiresSave => false;
  bool get hasPendingSave => false;
  Future<String> uploadPhoto(ProfilePhoto photo) async =>
      throw const ApiException('사진을 업로드하지 못했어요.');
}

class ApiProfileRepository extends ProfileRepository {
  ApiProfileRepository(this.api);
  final ApiClient api;
  ProfilePhoto? _uploadedPhoto;
  String? _uploadedId;
  @override
  Future<String> uploadPhoto(ProfilePhoto photo) async {
    if (!identical(_uploadedPhoto, photo)) {
      final upload = await api.request(
        'POST',
        'me/profile-photos',
        fileBytes: photo.bytes,
        fileName: photo.filename,
        fileContentType: photo.contentType,
      );
      _uploadedId = upload['photo_id'] as String;
      _uploadedPhoto = photo;
    }
    return _uploadedId!;
  }

  @override
  Future<ProfileData> load() async => ProfileData(
    Map<String, dynamic>.from(
      await api.request('GET', 'seniors/${api.config.seniorId}') as Map,
    ),
  );
  @override
  Future<Uint8List?> photo(String id) async =>
      await api.request(
            'GET',
            'me/profile-photos/$id',
            bytesResponse: true,
            headers: {'Accept': 'image/jpeg,image/png'},
          )
          as Uint8List;
  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) async {
    final changes = draft.changes(original);
    if (draft.photo != null) {
      changes['photo_id'] = await uploadPhoto(draft.photo!);
    }
    if (changes.isEmpty) return original;
    final result = await api.request(
      'PATCH',
      'seniors/${original.id}',
      headers: {'If-Match': '"${original.version}"'},
      body: changes,
    );
    return ProfileData(Map<String, dynamic>.from(result as Map));
  }
}

/// Explicit local storage used by screen previews. It never contacts the API.
class LocalProfileRepository extends ProfileRepository {
  LocalProfileRepository({ProfileData? initial})
    : _data = initial ?? ProfileData.sample;
  ProfileData _data;
  Uint8List? _photo;
  @override
  bool get isLocal => true;
  @override
  Future<String> uploadPhoto(ProfilePhoto photo) async {
    _photo = photo.bytes;
    return 'local-photo';
  }

  @override
  Future<ProfileData> load() async => _data;
  @override
  Future<Uint8List?> photo(String id) async => _photo;
  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) async {
    _photo = draft.photo?.bytes ?? _photo;
    _data = ProfileData({
      ..._data.values,
      ...draft.fields,
      if (draft.photo != null) 'photo_id': 'local-photo',
      'version': _data.version + 1,
    });
    return _data;
  }
}
