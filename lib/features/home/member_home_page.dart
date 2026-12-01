import '../card_book/card_book_navigation.dart';
import '../card_book/card_qr_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../profile/profile_repository.dart';
import '../profile/personal_card_repository.dart';
import '../meetings/meeting_data.dart';
import '../meetings/meeting_draft.dart';
import '../meetings/meeting_detail_page.dart';
import '../meetings/meeting_repository.dart';
import '../settings/settings_page.dart';

/// The next confirmed meeting. All timestamps here are Korean wall-clock time,
/// as provided by the existing meeting repository.
MeetingDetail? nextHomeMeeting(List<MeetingSnapshot> rows, DateTime now) {
  final upcoming =
      rows
          .where(
            (row) =>
                row.registration == MeetingRegistration.confirmed &&
                row.meeting.status != 'canceled' &&
                row.meeting.status != 'completed' &&
                row.meeting.startAt != null &&
                row.meeting.startAt!.isAfter(now),
          )
          .toList()
        ..sort((a, b) {
          final time = a.meeting.startAt!.compareTo(b.meeting.startAt!);
          return time == 0 ? a.meeting.id.compareTo(b.meeting.id) : time;
        });
  return upcoming.isEmpty ? null : upcoming.first.meeting;
}

/// N00: profile and schedule are loaded independently so a failed request does
/// not remove the other section or the navigation bar.
class MemberHomePage extends StatefulWidget {
  const MemberHomePage({
    super.key,
    required this.profiles,
    required this.meetings,
    this.refreshMeetings,
    this.onProfile,
    this.onCard,
    this.cards,
    this.nickname = '회원',
    this.now,
  });
  final ProfileRepository profiles;
  final MeetingRepository meetings;
  final Future<void> Function()? refreshMeetings;
  final Future<void> Function()? onProfile;
  final Future<void> Function()? onCard;
  final PersonalCardRepository? cards;
  final String nickname;
  final DateTime Function()? now;
  @override
  State<MemberHomePage> createState() => _MemberHomePageState();
}

class _MemberHomePageState extends State<MemberHomePage> {
  ProfileData? _profile;
  PersonalCard? _card;
  Uint8List? _photo;
  bool _loadingProfile = true, _loadingMeetings = true;
  String? _profileError, _meetingError, _photoError;
  Future<void>? _refreshing;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() => _refreshing ??= Future.wait([
    _loadProfile(),
    _loadMeetings(),
  ]).then<void>((_) {}).whenComplete(() => _refreshing = null);

  Future<void> _loadProfile() async {
    if (mounted) {
      setState(() {
        _loadingProfile = true;
        _profileError = null;
      });
    }
    try {
      final profile = await widget.profiles.load();
      final card = await widget.cards?.load();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _card = card;
        _photo = null;
        _photoError = null;
      });
      final id = profile.text('photo_id');
      if (card != null
          ? PersonalCardContent.saved(card).text('photo_url').isNotEmpty
          : id.isNotEmpty) {
        try {
          final bytes = card == null
              ? await widget.profiles.photo(id)
              : await widget.cards!.photo(card, profile: profile);
          if (mounted) setState(() => _photo = bytes);
        } on Object {
          if (mounted) setState(() => _photoError = '프로필 사진을 불러오지 못했어요.');
        }
      }
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _profileError = error is ApiException
              ? error.message
              : '프로필을 불러오지 못했어요. 다시 시도해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _loadMeetings() async {
    if (mounted) {
      setState(() {
        _loadingMeetings = true;
        _meetingError = null;
      });
    }
    try {
      await widget.refreshMeetings?.call();
    } on Object {
      if (mounted) {
        setState(() => _meetingError = '다음 모임을 불러오지 못했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _loadingMeetings = false);
    }
  }

  void _upcoming(String feature) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$feature 화면을 준비하고 있어요.')));

  Future<void> _meetings() async {
    await Navigator.pushNamed(context, '/my-meetings');
    if (mounted) await _loadMeetings();
  }

  Future<void> _book() async {
    final routes = context.findAncestorWidgetOfExactType<MaterialApp>()?.routes;
    if (routes?.containsKey('/card-book') ?? false) {
      returnToCardBook(context);
    } else {
      _upcoming('명함첩');
    }
  }

  Future<void> _profileDetails() async {
    if (widget.onProfile == null) {
      _upcoming('내 프로필');
      return;
    }
    await widget.onProfile!();
    if (mounted) await _loadProfile();
  }

  Future<void> _cardDetails() async {
    if (widget.onCard == null) {
      _upcoming('개인 명함');
      return;
    }
    await widget.onCard!();
    if (mounted) await _loadProfile();
  }

  Future<void> _openMeeting(MeetingDetail meeting) async {
    await MeetingDetailPage.open(context, meeting, repository: widget.meetings);
    if (mounted) await _loadMeetings();
  }

  Widget _statePanel({
    required bool loading,
    required String? error,
    required VoidCallback retry,
    required Widget child,
  }) {
    if (loading) {
      return const SiniearSurface(
        minHeight: 176,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error == null) return child;
    return SiniearSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(error, style: SiniearTypography.formRegular),
          const SizedBox(height: 16),
          SiniearButton(
            label: '다시 불러오기',
            formTypography: true,
            variant: SiniearButtonVariant.secondary,
            onPressed: retry,
          ),
        ],
      ),
    );
  }

  Widget _heading(String title, String action, VoidCallback onTap) => Material(
    color: SiniearColors.background,
    child: InkWell(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Text(title, style: SiniearTypography.formMedium)),
          const SizedBox(width: 16),
          SizedBox(
            width: 96,
            child: Text(
              action,
              style: SiniearTypography.formRegular.copyWith(
                color: SiniearColors.navInactive,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _profile;
    final content = data == null
        ? null
        : _card == null
        ? PersonalCardContent.fromProfile(data, const PersonalCardSettings())
        : PersonalCardContent.saved(_card!);
    final next = nextHomeMeeting(
      widget.meetings.registrationHistory,
      (widget.now ?? koreaNow)(),
    );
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
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    SiniearPageHeader(
                      contextLabel:
                          '${data?.nickname ?? widget.nickname}님, 반가워요',
                      title: '신이어',
                      formTypography: true,
                      settingsTop: 32,
                      onSettings: () => openSettings(context),
                    ),
                    const SizedBox(height: 24),
                    _heading('나의 두 번째 명함', '나의 소개', _profileDetails),
                    const SizedBox(height: 24),
                    _statePanel(
                      loading: _loadingProfile,
                      error: _profileError,
                      retry: _loadProfile,
                      child: data == null
                          ? const SizedBox.shrink()
                          : SiniearPersonalCardFront(
                              key: const ValueKey('home-personal-card'),
                              displayName: content!.name,
                              style:
                                  _card?.settings.style ??
                                  SiniearPersonalCardStyle.basic,
                              cardColor:
                                  _card?.settings.color ??
                                  SiniearCardColor.green,
                              job: content.text('job_title'),
                              headline: content.text('intro'),
                              showAvatar:
                                  content.fields.containsKey('avatar_key') ||
                                  content.fields.containsKey('photo_url'),
                              ageGroup: content.text('age_band').isEmpty
                                  ? null
                                  : content.text('age_band'),
                              avatarImage: _photo == null
                                  ? null
                                  : MemoryImage(_photo!),
                              avatar:
                                  _photo == null &&
                                      content.text('avatar_key') == 'leaf'
                                  ? FittedBox(
                                      child: SvgPicture.asset(
                                        'assets/icons/meeting_leaf.svg',
                                        width: 64,
                                        height: 64,
                                        excludeFromSemantics: true,
                                      ),
                                    )
                                  : null,
                              onTap: _cardDetails,
                            ),
                    ),
                    if (_photoError != null)
                      TextButton(
                        onPressed: _loadProfile,
                        child: Text('$_photoError 다시 불러오기'),
                      ),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SiniearButton(
                            label: '명함 교환',
                            formTypography: true,
                            variant: SiniearButtonVariant.secondary,
                            onPressed: () => openCardQr(context),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: SiniearButton(
                            label: '명함첩',
                            formTypography: true,
                            variant: SiniearButtonVariant.secondary,
                            onPressed: _book,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _heading('다음 모임', '내 모임 보기', _meetings),
                    const SizedBox(height: 24),
                    _statePanel(
                      loading: _loadingMeetings,
                      error: _meetingError,
                      retry: _loadMeetings,
                      child: next == null
                          ? SiniearSurface(
                              key: const ValueKey('home-no-meeting'),
                              minHeight: 176,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    '예정된 모임이 없어요.',
                                    style: SiniearTypography.formMedium,
                                  ),
                                  const SizedBox(height: 16),
                                  SiniearButton(
                                    label: '모임 찾기',
                                    formTypography: true,
                                    variant: SiniearButtonVariant.secondary,
                                    onPressed: () =>
                                        Navigator.pushNamed(
                                          context,
                                          '/explore',
                                        ).then((_) {
                                          if (mounted) _loadMeetings();
                                        }),
                                  ),
                                ],
                              ),
                            )
                          : SiniearNextMeetingCard(
                              key: const ValueKey('home-next-meeting'),
                              category: '참가 확정 · 다음 일정',
                              title: next.title,
                              when: next.when,
                              location:
                                  '${next.location} · ${next.participants}명 참여',
                              onTap: () => _openMeeting(next),
                            ),
                    ),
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
              selected: SiniearProfileDestination.home,
              dimInactiveLabels: true,
              roundedSelection: false,
              onSelected: (destination) {
                switch (destination) {
                  case SiniearProfileDestination.home:
                    break;
                  case SiniearProfileDestination.meetings:
                    _meetings();
                  case SiniearProfileDestination.cards:
                    _book();
                  case SiniearProfileDestination.profile:
                    _profileDetails();
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
