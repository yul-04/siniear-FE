import '../card_book/card_book_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../auth/activity_region.dart';
import 'manual_profile_page.dart';
import 'profile_repository.dart';
import 'personal_card_page.dart';
import 'personal_card_repository.dart';
import 'group_card_page.dart';
import 'group_card_repository.dart';
import 'interview_repository.dart';
import 'interview_page.dart';
import 'group_recommendations.dart';
import '../../api/api_meeting_repository.dart';
import '../meetings/meeting_repository.dart';
import '../explore/club_account_scope.dart';
import '../explore/club_meetings_data.dart';
import 'profile_clubs_section.dart';

/// N01: profile overview. N02 shares the first-profile editor and API contract.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.repository,
    this.onSaved,
    this.cards,
    this.groups,
    this.interview,
    this.regionLabel,
    this.groupCardHelp = '소속 모임의 명함을 확인해요',
  });
  final ProfileRepository repository;
  final ValueChanged<ProfileData>? onSaved;
  final PersonalCardRepository? cards;
  final GroupCardRepository? groups;
  final InterviewController? interview;
  final String? regionLabel;
  final String groupCardHelp;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  ProfileData? _data;
  Uint8List? _photo;
  String? _error, _photoError;
  bool _loading = true, _editing = false;
  Future<void>? _refreshing;
  int _clubsRefresh = 0;
  late final _chat =
      widget.interview ??
      InterviewController(
        widget.repository is ApiProfileRepository
            ? ApiInterviewRepository(
                (widget.repository as ApiProfileRepository).api,
              )
            : LocalInterviewRepository(
                widget.repository,
                widget.cards ?? LocalPersonalCardRepository(widget.repository),
              ),
        widget.repository is ApiProfileRepository
            ? SecureInterviewStore(
                (widget.repository as ApiProfileRepository).api,
              )
            : MemoryInterviewStore(),
      );
  @override
  void dispose() {
    if (widget.interview == null) _chat.dispose();
    super.dispose();
  }

  Future<void> _ai() async {
    if (_editing) return;
    setState(() => _editing = true);
    final meetings = MeetingRepositoryScope.maybeOf(context);
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/interview'),
        builder: (_) => InterviewPage(
          controller: _chat,
          recommendations: meetings is ApiMeetingRepository
              ? ApiGroupRecommendationsRepository(meetings)
              : null,
          onProfileSaved: (profile) {
            widget.onSaved?.call(profile);
            _load();
          },
          profiles: widget.repository,
          cards: widget.cards ?? LocalPersonalCardRepository(widget.repository),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _editing = false);
    if (saved != null) {
      widget.onSaved?.call(saved);
      await _load();
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() =>
      _refreshing ??= _fetch().whenComplete(() => _refreshing = null);
  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _clubsRefresh++;
        _photo = null;
        _photoError = null;
      });
      final id = data.text('photo_id');
      if (id.isNotEmpty) {
        try {
          final photo = await widget.repository.photo(id);
          if (mounted) setState(() => _photo = photo);
        } on Object {
          if (mounted) {
            setState(() => _photoError = '프로필 사진을 불러오지 못했어요. 다시 불러오기');
          }
        }
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : '프로필을 불러오지 못했어요. 다시 시도해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    if (_editing) return;
    setState(() => _editing = true);
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/edit'),
        builder: (_) => ManualProfilePage(
          repository: widget.repository,
          regionLabel: widget.regionLabel,
          editing: true,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _editing = false);
    if (saved != null) {
      widget.onSaved?.call(saved);
      await _load();
    }
  }

  void _upcoming(String name) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$name 화면을 준비하고 있어요.')));

  Future<void> _openCard() async {
    if (widget.cards == null) {
      _upcoming('개인 명함');
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/personal-card'),
        builder: (_) => PersonalCardPage(
          profiles: widget.repository,
          cards: widget.cards!,
          onProfileSaved: widget.onSaved,
          regionLabel: widget.regionLabel,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openGroupCard() async {
    if (widget.groups == null) {
      _upcoming('모임 소속 명함');
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/group-card'),
        builder: (_) => GroupCardPage(
          repository: widget.groups!,
          onPersonalCard: _openCard,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _avatar(ProfileData data) {
    if (_photo != null) {
      return SiniearProfileAvatar(image: MemoryImage(_photo!));
    }
    if (data.text('avatar_key') == 'leaf') {
      return ClipOval(
        child: ColoredBox(
          color: SiniearColors.tint,
          child: SvgPicture.asset(
            'assets/icons/meeting_leaf.svg',
            width: 64,
            height: 64,
            excludeFromSemantics: true,
          ),
        ),
      );
    }
    return const SiniearProfileAvatar();
  }

  String _value(String text) => text.trim().isEmpty ? '아직 입력하지 않았어요' : text;
  Widget _info(String label, String value) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 88),
    child: SiniearProfileInfo(
      label: label,
      value: _value(value),
      emphasized: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final name = data == null
        ? ''
        : data.text('card_name_mode') == 'name'
        ? data.displayName
        : data.nickname;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: SiniearColors.background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    const Text(
                      '신이어 · 새로운 나의 시작',
                      style: SiniearTypography.formRegular,
                    ),
                    const SizedBox(height: 8),
                    const Text('내 프로필', style: SiniearTypography.formTitle),
                    const SizedBox(height: 24),
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_error != null)
                      SiniearSurface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(_error!, style: SiniearTypography.formRegular),
                            const SizedBox(height: 16),
                            SiniearButton(
                              label: '다시 불러오기',
                              onPressed: _load,
                              formTypography: true,
                            ),
                          ],
                        ),
                      )
                    else if (data != null) ...[
                      SiniearSurface(
                        key: const ValueKey('profile-summary'),
                        minHeight: 272,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _avatar(data),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: SiniearTypography.formMedium,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        ActivityRegions.forCode(
                                              data.regionCode,
                                            )?.label ??
                                            widget.regionLabel ??
                                            '지역 ${data.regionCode}',
                                        style: SiniearTypography.formRegular,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              data.text('age_band').isEmpty
                                  ? '연령대 미선택'
                                  : data.text('age_band'),
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 16),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Text(
                                _value(data.text('intro')),
                                style: SiniearTypography.formRegular,
                              ),
                            ),
                            const SizedBox(height: 16),
                            SiniearButton(
                              label: '프로필 수정',
                              formTypography: true,
                              variant: SiniearButtonVariant.secondary,
                              onPressed: _editing ? null : _edit,
                            ),
                          ],
                        ),
                      ),
                      if (_photoError != null)
                        TextButton(onPressed: _load, child: Text(_photoError!)),
                      const SizedBox(height: 24),
                      SiniearAIProfileEntry(onTap: _ai),
                      const SizedBox(height: 24),
                      const Text(
                        '나의 경험과 앞으로의 삶',
                        style: SiniearTypography.formMedium,
                      ),
                      const SizedBox(height: 16),
                      _info('이름', name),
                      const SizedBox(height: 16),
                      _info('기존 약력', data.text('experience')),
                      const SizedBox(height: 16),
                      _info('관심사', data.list('interests').join('\n')),
                      const SizedBox(height: 16),
                      _info(
                        '앞으로 하고 싶은 일',
                        data.list('activity_goals').join('\n'),
                      ),
                      const SizedBox(height: 24),
                      const Text('나의 명함', style: SiniearTypography.formMedium),
                      const SizedBox(height: 16),
                      SiniearCardLink(
                        label: '나의 두 번째 명함',
                        help: '경험과 앞으로 하고 싶은 일',
                        onTap: _openCard,
                      ),
                      const SizedBox(height: 16),
                      SiniearCardLink(
                        label: '모임 소속 명함',
                        help: widget.groupCardHelp,
                        onTap: _openGroupCard,
                      ),
                      const SizedBox(height: 24),
                      ProfileClubsSection(
                        key: ValueKey(_clubsRefresh),
                        repository: MeetingRepositoryScope.maybeOf(context),
                        data:
                            ClubAccountScope.maybeOf(context) ??
                            const ClubMeetingsData(
                              memberships: [],
                              meetings: [],
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SiniearProfileNavigation(
              selected: SiniearProfileDestination.profile,
              dimInactiveLabels: true,
              onSelected: (destination) {
                switch (destination) {
                  case SiniearProfileDestination.home:
                    Navigator.popUntil(context, (route) => route.isFirst);
                  case SiniearProfileDestination.meetings:
                    Navigator.pushNamed(context, '/my-meetings');
                  case SiniearProfileDestination.cards:
                    if (context
                            .findAncestorWidgetOfExactType<MaterialApp>()
                            ?.routes
                            ?.containsKey('/card-book') ??
                        false) {
                      returnToCardBook(context);
                    } else {
                      _upcoming('명함첩');
                    }
                  case SiniearProfileDestination.profile:
                    break;
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
