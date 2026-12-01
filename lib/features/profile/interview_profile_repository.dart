import 'dart:typed_data';
import '../../api/api_client.dart';
import 'interview_repository.dart';
import 'personal_card_repository.dart';
import 'profile_repository.dart';

/// N02 saves a reviewed AI draft. Current interviews use atomic confirmation;
/// obsolete interviews use the versioned profile API and the card projection.
class InterviewProfileRepository extends ProfileRepository {
  InterviewProfileRepository({
    required this.controller,
    required this.profiles,
    required this.cards,
  });
  final InterviewController controller;
  final ProfileRepository profiles;
  final PersonalCardRepository cards;
  PersonalCard? _card;
  ProfileData? _baseProfile;
  bool _conflict = false;
  static const fields = {
    'nickname',
    'region_code',
    'card_name_mode',
    'age_band',
    'avatar_key',
    'photo_id',
    'job_title',
    'experience',
    'intro',
    'interests',
    'activity_goals',
    'activity_style',
    'strengths',
    'can_share',
    'want_to_learn',
  };
  @override
  bool get isLocal => profiles.isLocal;
  @override
  bool get requiresSave => true;
  @override
  bool get hasPendingSave => controller.pending?['kind'] == 'confirm';
  @override
  Future<Uint8List?> photo(String id) => profiles.photo(id);
  @override
  Future<ProfileData> load() async {
    if (controller.conflict || _conflict) {
      await controller.reload();
      if (controller.error != null) _throwError();
      _conflict = false;
    }
    final results = await Future.wait<Object?>([profiles.load(), cards.load()]);
    final profile = results[0] as ProfileData;
    _baseProfile = profile;
    _card = results[1] as PersonalCard?;
    return ProfileData({
      ...profile.values,
      for (final entry
          in (controller.view?.draft ?? <String, dynamic>{}).entries)
        if (fields.contains(entry.key) && entry.value != null)
          entry.key: entry.value,
      if (hasPendingSave)
        ...Map<String, dynamic>.from(
          (controller.pending!['body'] as Map)['profile'] as Map,
        ),
    });
  }

  Never _throwError() =>
      throw controller.failure ??
          ApiException(
            controller.error ?? '저장하지 못했어요. 입력한 내용을 유지했으니 다시 시도해 주세요.',
            status: controller.conflict ? 409 : null,
          );

  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) async {
    // Replay an uncertain confirmation with its original body and key.
    if (hasPendingSave) {
      await controller.retry();
    } else {
      if (!controller.canReview) {
        throw const ApiException('대화의 최신 상태를 확인한 뒤 다시 저장해 주세요.', status: 409);
      }
      if (_baseProfile == null) {
        throw const ApiException('프로필을 불러온 뒤 다시 저장해 주세요.');
      }
      final profile = <String, dynamic>{
        for (final key in fields)
          if (original.values.containsKey(key)) key: original.values[key],
        ...draft.fields,
      };
      // An interview keeps its starting profile version forever. Reloading it
      // cannot rebase a draft onto a profile edited since that interview began.
      // N02 has already loaded the current profile; save against that version.
      // Existing cards project the profile dynamically and keep their settings.
      // Name edits use the profile PATCH contract, including for AI review.
      if (controller.view!.profileVersion != _baseProfile!.version ||
          (draft.fields.containsKey('name') &&
              draft.fields['name'] != _baseProfile!.name)) {
        _card ??= await cards.save(null, const PersonalCardSettings());
        final saved = await profiles.save(
          _baseProfile!,
          ProfileDraft(profile, photo: draft.photo),
        );
        _baseProfile = saved;
        await controller.finishProfileSave(saved);
        return saved;
      }
      if (draft.photo != null) {
        profile['photo_id'] = await profiles.uploadPhoto(draft.photo!);
      }
      final body = {
        ...(_card?.settings ?? const PersonalCardSettings()).toJson(),
        'version': controller.view!.version,
        'profile_version': original.version,
        'card_version': _card?.version,
        'profile': profile,
      };
      try {
        await controller.repository.preview(controller.view!.id, body);
      } on ApiException catch (e) {
        _conflict = e.status == 409;
        rethrow;
      }
      await controller.confirm(body);
    }
    if (controller.savedProfile == null || controller.error != null) {
      _throwError();
    }
    return controller.savedProfile!;
  }
}
