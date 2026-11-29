import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../auth/activity_region.dart';
import '../meetings/meeting_create_page.dart';
import '../meetings/meeting_data.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import '../meetings/meeting_detail_page.dart';
import '../meetings/meeting_repository.dart';
import '../meetings/my_meetings_page.dart';
import 'club_account_scope.dart';
import 'club_badge_page.dart';
import 'club_badge_repository.dart';
import 'club_management_repository.dart';
import 'club_meetings_data.dart';

enum ClubManagementStage {
  manage,
  applications,
  approve,
  reject,
  create,
  created,
  edit,
  edited,
  close,
  blocked,
  closed,
  schedules,
}

/// M24–M36 share their frame and application cards. Confirmation and result
/// stages are distinct; successful UI never precedes a successful server reply.
class ClubManagementPage extends StatefulWidget {
  const ClubManagementPage({
    super.key,
    required this.repository,
    this.groupId,
    this.meetingRepository,
    this.badgeRepository,
    this.initialStage = ClubManagementStage.manage,
    this.processedTab = false,
    this.initialNotice,
    this.preview = false,
    this.manageBackLabel = '동호회로 돌아가기',
  });
  final ClubManagementRepository repository;
  final String? groupId;
  final MeetingRepository? meetingRepository;
  final ClubBadgeRepository? badgeRepository;
  final ClubManagementStage initialStage;
  final bool processedTab, preview;
  final String? initialNotice;
  final String manageBackLabel;
  @override
  State<ClubManagementPage> createState() => _ClubManagementPageState();
}

class _ClubManagementPageState extends State<ClubManagementPage> {
  late ClubManagementStage _stage = widget.initialStage;
  late bool _processed = widget.processedTab;
  late String? _notice = widget.initialNotice;
  late final String _account = widget.repository.account;
  ManagedClub? _club;
  List<ClubApplication> _requests = [];
  List<MeetingDetail> _meetings = [];
  ClubApplication? _selected;
  ClubBadgeRepository? _badges;
  bool _loading = true,
      _busy = false,
      _uncertain = false,
      _dirty = false,
      _ready = false;
  String? _error;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _region = TextEditingController(),
      _interests = TextEditingController(),
      _description = TextEditingController();
  String _regionCode = '';
  bool get _formStage =>
      _stage == ClubManagementStage.create ||
      _stage == ClubManagementStage.edit;
  bool get _sameAccount => _account == widget.repository.account;
  bool get _locked =>
      _loading || _busy || _uncertain || !_sameAccount || !_ready;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _region, _interests, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill() {
    final c = _club;
    _name.text = c?.name ?? '';
    _regionCode = c?.regionCode ?? '';
    _region.text = c?.region ?? '';
    _interests.text = c?.interests.join(' / ') ?? '';
    _description.text = c?.description ?? '';
    _dirty = false;
  }

  Future<void> _load() async {
    final reconcile = _uncertain;
    if (_uncertain &&
        (_stage == ClubManagementStage.approve ||
            _stage == ClubManagementStage.reject)) {
      _stage = ClubManagementStage.applications;
    }
    setState(() {
      _loading = true;
      _ready = false;
      _error = null;
    });
    try {
      if (!_sameAccount) {
        throw const ApiException('계정이 변경됐어요. 이 화면을 닫고 다시 열어 주세요.');
      }
      final groupId = _club?.id ?? widget.groupId;
      if (groupId != null) {
        final club = await widget.repository.load(groupId);
        if (!mounted || !_sameAccount) return;
        if (!club.owner) {
          throw const ApiException('동호회 회장만 관리할 수 있어요.', status: 403);
        }
        _club = club;
        if (club.closed) {
          _stage = ClubManagementStage.closed;
        } else {
          if (_stage == ClubManagementStage.manage ||
              _stage == ClubManagementStage.applications ||
              _stage == ClubManagementStage.approve ||
              _stage == ClubManagementStage.reject) {
            _requests = await widget.repository.applications(club.id);
            if (_stage == ClubManagementStage.approve ||
                _stage == ClubManagementStage.reject) {
              _selected = _requests
                  .where(
                    (r) =>
                        r.status == 'pending' &&
                        (_stage != ClubManagementStage.reject ||
                            r.name == '들꽃'),
                  )
                  .firstOrNull;
            }
          }
          if (_stage == ClubManagementStage.close ||
              _stage == ClubManagementStage.blocked ||
              _stage == ClubManagementStage.schedules) {
            _meetings = await widget.repository.schedules(club.id);
          }
        }
      }
      if (widget.preview && _stage == ClubManagementStage.edit) {
        _club = ManagedClub({
          ..._club!.values,
          'description':
              '매주 목요일 동네 공원을 함께 걸어요\n천천히 걷고 이야기를 나누며 친해져요\n처음 오시는 이웃도 환영합니다',
        });
      }
      if (!mounted || !_sameAccount) return;
      if (!_dirty || reconcile) _fill();
      _uncertain = false;
      _ready = true;
    } on Object catch (e) {
      _error = _message(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(Object e) =>
      e is ApiException ? e.message : '정보를 불러오지 못했어요. 다시 시도해 주세요.';
  void _go(ClubManagementStage stage) => setState(() {
    _stage = stage;
    _error = null;
    _notice = null;
    _uncertain = false;
  });
  Future<void> _back() async {
    if (_busy) return;
    if (_formStage && _dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('작성을 그만둘까요?'),
          content: const Text('입력한 내용은 저장되지 않아요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('계속 작성'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('나가기'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (_stage == ClubManagementStage.approve ||
        _stage == ClubManagementStage.reject) {
      _go(ClubManagementStage.applications);
    } else if (_stage == ClubManagementStage.manage ||
        _stage == ClubManagementStage.create) {
      Navigator.pop(context, _club);
    } else if (_stage == ClubManagementStage.closed ||
        _stage == ClubManagementStage.created) {
      _myMeetings();
    } else {
      _go(ClubManagementStage.manage);
    }
  }

  Future<void> _refreshApplications() async {
    if (_locked) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await widget.repository.applications(_club!.id);
      if (mounted && _sameAccount) setState(() => _requests = rows);
    } on Object catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review() async {
    if (_locked || _selected == null) return;
    final approve = _stage == ClubManagementStage.approve;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.repository.decide(
        _club!.id,
        _selected!,
        approve,
      );
      if (!mounted || !_sameAccount) return;
      setState(() {
        _requests = [
          for (final r in _requests)
            if (r.id == result.id) result else r,
        ];
        _stage = ClubManagementStage.applications;
        _processed = false;
        _notice = approve
            ? '${result.name}님의 가입을 승인했어요'
            : '${result.name}님의 가입 신청을 거절했어요';
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = _message(e);
          _uncertain = e is ApiException && e.uncertain;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> get _interestValues => _interests.text
      .split(RegExp(r'[/,\n]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();
  Future<void> _save() async {
    if (_locked || !_form.currentState!.validate()) return;
    final creating = _stage == ClubManagementStage.create;
    setState(() {
      _busy = true;
      _error = null;
    });
    final fields = <String, dynamic>{
      'name': _name.text.trim(),
      'region_code': _regionCode,
      'interests': _interestValues,
      'description': _description.text.trim(),
    };
    try {
      final club = creating
          ? await widget.repository.create(fields)
          : await widget.repository.edit(_club!.id, fields);
      if (!mounted || !_sameAccount) return;
      setState(() {
        _club = club;
        _dirty = false;
        _stage = creating
            ? ClubManagementStage.created
            : ClubManagementStage.edited;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _uncertain = e is ApiException && e.uncertain;
          _error = _uncertain && creating
              ? '생성 결과를 확인하지 못했어요. 중복 생성을 막기 위해 동호회 검색에서 생성 여부를 먼저 확인해 주세요.'
              : _message(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseRegion() async {
    if (_locked) return;
    final chosen = await showModalBottomSheet<ActivityRegion>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * .7,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('활동 지역 선택', style: SiniearTypography.formMedium),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final r in ActivityRegions.seoul)
                      ListTile(
                        title: Text(r.label),
                        selected: _regionCode == r.code,
                        onTap: () => Navigator.pop(c, r),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      _regionCode = chosen.code;
      _region.text = chosen.label;
      _dirty = true;
    });
  }

  Future<void> _schedule({bool closing = false}) async {
    if (_locked) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await widget.repository.schedules(_club!.id);
      if (!mounted || !_sameAccount) return;
      final blocking = widget.preview
          ? rows
          : blockingClubMeetings(rows, koreaNow());
      setState(() {
        _meetings = closing ? blocking : rows;
        _stage = closing
            ? (blocking.isEmpty
                  ? ClubManagementStage.close
                  : ClubManagementStage.blocked)
            : ClubManagementStage.schedules;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    if (_locked) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.repository.close(_club!.id);
      if (mounted && _sameAccount) {
        setState(() {
          _club = result;
          _stage = ClubManagementStage.closed;
        });
      }
    } on ClubHasMeetings catch (e) {
      if (mounted) {
        setState(() {
          _meetings = e.meetings;
          _stage = ClubManagementStage.blocked;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = _message(e);
          _uncertain = e is ApiException && e.uncertain;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _badge() async {
    if (_locked) return;
    final repo = widget.meetingRepository;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ClubBadgePage(
          repository: (_badges ??=
              widget.badgeRepository ??
              (repo is ApiMeetingRepository
                  ? ApiClubBadgeRepository(repo.api, _club!.id)
                  : LocalClubBadgeRepository(
                      groupId: _club!.id,
                      name: _club!.name,
                    ))),
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _firstMeeting() async {
    if (_locked) return;
    final data = ClubMeetingsData(
      memberships: [_club!.membership],
      meetings: const [],
    );
    final repo = widget.meetingRepository is ApiMeetingRepository
        ? widget.meetingRepository!
        : InMemoryMeetingRepository(memberships: () => data.memberships);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClubAccountScope(
          data: data,
          child: MeetingCreatePage(
            repository: repo,
            clubId: _club!.id,
            clubData: data,
            district: _club!.region,
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _myMeetings() {
    final repo = widget.meetingRepository ?? InMemoryMeetingRepository();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => MyMeetingsPage(repository: repo)),
      (route) => route.isFirst,
    );
  }

  Future<void> _openMeeting(MeetingDetail meeting) async {
    if (_locked) return;
    final repo =
        widget.meetingRepository ??
        InMemoryMeetingRepository(initial: [MeetingSnapshot.initial(meeting)]);
    await MeetingDetailPage.open(context, meeting, repository: repo);
    if (mounted) {
      await _schedule(closing: _stage == ClubManagementStage.blocked);
    }
  }

  Widget _text(String text, {bool medium = false, bool muted = false}) => Text(
    text,
    style:
        (medium ? SiniearTypography.formMedium : SiniearTypography.formRegular)
            .copyWith(
              color: muted ? SiniearColors.navInactive : SiniearColors.text,
            ),
  );
  Widget _panel(List<Widget> children, {Color color = SiniearColors.tint}) =>
      SiniearSurface(
        color: color,
        bordered: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _spaced(children, 8),
        ),
      );
  List<Widget> _spaced(List<Widget> children, double gap) => [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) SizedBox(height: gap),
      children[i],
    ],
  ];
  Widget _button(
    String label,
    VoidCallback? action, {
    bool secondary = false,
    bool danger = false,
    bool loading = false,
  }) {
    final button = SiniearButton(
      label: label,
      onPressed: _locked ? null : action,
      formTypography: true,
      isLoading: loading,
      variant: secondary
          ? SiniearButtonVariant.secondary
          : SiniearButtonVariant.primary,
    );
    return danger
        ? Theme(
            data: Theme.of(context).copyWith(
              filledButtonTheme: FilledButtonThemeData(
                style: Theme.of(context).filledButtonTheme.style?.copyWith(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.disabled)
                        ? null
                        : SiniearColors.destructiveAction,
                  ),
                ),
              ),
            ),
            child: button,
          )
        : button;
  }

  (String, String) get _heading => switch (_stage) {
    ClubManagementStage.manage => (widget.manageBackLabel, '동호회 관리'),
    ClubManagementStage.applications => ('동호회 관리로 돌아가기', '가입 신청 관리'),
    ClubManagementStage.approve => ('가입 신청 목록으로', '가입 승인'),
    ClubManagementStage.reject => ('가입 신청 목록으로', '가입 거절'),
    ClubManagementStage.create => ('동호회 검색으로', '동호회 만들기'),
    ClubManagementStage.created => ('모임으로', '동호회 생성 완료'),
    ClubManagementStage.edit ||
    ClubManagementStage.edited => ('동호회 관리로 돌아가기', '동호회 정보 수정'),
    ClubManagementStage.close ||
    ClubManagementStage.blocked => ('동호회 관리로 돌아가기', '동호회 종료'),
    ClubManagementStage.closed => ('내 모임으로', '동호회 운영 종료'),
    ClubManagementStage.schedules => ('동호회 관리로 돌아가기', '동호회 모임 일정'),
  };
  Widget _application(ClubApplication r, {bool actions = true}) =>
      ClubApplicationCard(
        application: r,
        showActions: actions,
        onApprove: () {
          if (!_locked) {
            setState(() {
              _selected = r;
              _stage = ClubManagementStage.approve;
              _error = null;
            });
          }
        },
        onReject: () {
          if (!_locked) {
            setState(() {
              _selected = r;
              _stage = ClubManagementStage.reject;
              _error = null;
            });
          }
        },
      );
  List<Widget> _content() {
    final club = _club;
    final pending = _requests.where((r) => r.status == 'pending').toList();
    final done = _requests
        .where((r) => ['approved', 'rejected'].contains(r.status))
        .toList();
    switch (_stage) {
      case ClubManagementStage.manage:
        return [
          _panel([
            _text(club!.name, medium: true),
            _text('회장으로 관리 중이에요'),
            _text(club.region),
          ]),
          SiniearCardLink(
            label: '가입 신청 관리',
            help: '대기 중인 신청 ${pending.length}건',
            onTap: () => _go(ClubManagementStage.applications),
          ),
          SiniearCardLink(
            label: '동호회 정보 수정',
            help: '이름과 소개 및 활동 지역 변경',
            onTap: () {
              _fill();
              _go(ClubManagementStage.edit);
            },
          ),
          SiniearCardLink(
            label: '동호회 뱃지 관리',
            help: '동호회 명함에 표시할 이미지',
            onTap: _badge,
          ),
          SiniearCardLink(
            label: '동호회 모임 일정',
            help: '등록된 모임과 일정 확인',
            onTap: _schedule,
          ),
          _button('동호회 운영 종료', () => _schedule(closing: true), secondary: true),
        ];
      case ClubManagementStage.applications:
        final rows = _processed ? done : pending;
        return [
          _text(club!.name, medium: true),
          if (_notice != null) _panel([_text(_notice!)]),
          Builder(
            builder: (c) {
              final tabs = [
                for (final processed in [false, true])
                  SiniearChoiceButton(
                    label: processed
                        ? '처리 완료 ${done.length}'
                        : '대기 중 ${pending.length}',
                    selected: _processed == processed,
                    formTypography: true,
                    onPressed: () {
                      if (_locked) return;
                      setState(() {
                        _processed = processed;
                        _notice = null;
                      });
                    },
                  ),
              ];
              return MediaQuery.textScalerOf(c).scale(24) > 32 ||
                      MediaQuery.sizeOf(c).width < 348
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _spaced(tabs, 8),
                    )
                  : Row(
                      children: [
                        Expanded(child: tabs[0]),
                        const SizedBox(width: 8),
                        Expanded(child: tabs[1]),
                      ],
                    );
            },
          ),
          if (_processed && widget.repository.limitedHistory)
            _text('이 관리 화면에서 처리한 신청만 표시돼요.', muted: true),
          if (rows.isEmpty)
            _panel([
              _text(
                _processed ? '아직 처리한 신청이 없어요' : '대기 중인 신청이 없어요',
                medium: true,
              ),
              _text(
                _processed
                    ? '승인하거나 거절한 신청은\n여기에서 확인할 수 있어요'
                    : '새 가입 신청이 도착하면\n여기에서 확인할 수 있어요',
              ),
            ], color: SiniearColors.soft)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _spaced([
                for (final r in rows) _application(r, actions: !_processed),
              ], 16),
            ),
        ];
      case ClubManagementStage.approve:
      case ClubManagementStage.reject:
        final approve = _stage == ClubManagementStage.approve;
        return [
          _text(approve ? '회원으로 승인할까요?' : '가입 신청을 거절할까요?', medium: true),
          if (_selected != null) _application(_selected!, actions: false),
          _panel([
            _text(
              approve
                  ? '승인 후 동호회 모임에 참여하고\n새 모임도 만들 수 있어요'
                  : '거절한 신청은 처리 완료 목록에서\n확인할 수 있어요',
            ),
          ], color: approve ? SiniearColors.tint : SiniearColors.soft),
        ];
      case ClubManagementStage.create:
      case ClubManagementStage.edit:
        return [
          _text(
            _stage == ClubManagementStage.create
                ? '이름과 소개 및 활동 지역을 입력해 주세요'
                : '회원에게 표시할 동호회 정보를 수정해요',
          ),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _spaced([
                SiniearProfileField(
                  label: '동호회 이름 *',
                  controller: _name,
                  hintText: '동호회 이름을 입력해 주세요',
                  maxLength: 100,
                  enabled: !_locked,
                  onChanged: (_) => _dirty = true,
                  validator: (s) =>
                      (s ?? '').trim().isEmpty ? '동호회 이름을 입력해 주세요.' : null,
                ),
                GestureDetector(
                  key: const ValueKey('club-region-picker'),
                  onTap: _chooseRegion,
                  child: AbsorbPointer(
                    child: SiniearProfileField(
                      label: '활동 지역 *',
                      controller: _region,
                      hintText: '활동 지역을 선택해 주세요',
                      readOnly: true,
                      validator: (_) =>
                          _regionCode.isEmpty ? '활동 지역을 선택해 주세요.' : null,
                    ),
                  ),
                ),
                SiniearProfileField(
                  label: '관심사',
                  controller: _interests,
                  hintText: '예: 산책 / 건강',
                  enabled: !_locked,
                  onChanged: (_) => _dirty = true,
                  validator: (_) =>
                      _interestValues.length > 20 ||
                          _interestValues.any((s) => s.runes.length > 50)
                      ? '관심사는 20개까지, 각각 50자 이내로 입력해 주세요.'
                      : null,
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _text('동호회 소개 *'),
                    const SizedBox(height: 8),
                    Container(
                      height:
                          64 + MediaQuery.textScalerOf(context).scale(24) * 5,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: SiniearColors.border),
                        borderRadius: SiniearRadii.field,
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _description,
                              enabled: !_locked,
                              style: SiniearTypography.formRegular,
                              maxLines: null,
                              expands: true,
                              textAlignVertical: TextAlignVertical.top,
                              keyboardType: TextInputType.multiline,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(5000),
                              ],
                              onChanged: (_) => _dirty = true,
                              validator: (s) => (s ?? '').trim().isEmpty
                                  ? '동호회 소개를 입력해 주세요.'
                                  : null,
                              decoration: const InputDecoration(
                                hintText: '동호회를 소개해 주세요',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ValueListenableBuilder(
                            valueListenable: _description,
                            builder: (c, value, child) => Align(
                              alignment: Alignment.centerRight,
                              child: _text(
                                '${value.text.characters.length} / 5,000',
                                muted: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ], 24),
            ),
          ),
          _text(
            _stage == ClubManagementStage.create
                ? '동호회를 만든 분이 회장이 돼요\n뱃지는 생성 후 관리 화면에서 등록할 수 있어요'
                : '변경한 정보는 동호회 소개에 반영돼요',
            muted: true,
          ),
        ];
      case ClubManagementStage.created:
        return [
          _panel([
            _text(club!.name, medium: true),
            _text(club.region),
            _text(club.interests.join(' / ')),
          ]),
          _text('새로운 만남을 시작해 보세요', medium: true),
          _text('동호회 회장으로 등록됐어요\n첫 모임을 열고 이웃을 만나보세요'),
          _button('첫 모임 만들기', _firstMeeting, secondary: true),
        ];
      case ClubManagementStage.edited:
        return [
          _panel([
            _text('정보를 저장했어요', medium: true),
            _text('변경한 동호회 정보를 확인해 주세요'),
          ]),
          _panel([
            _text(club!.name, medium: true),
            _text(club.region),
            _text(club.interests.join(' / ')),
            _text(club.description),
          ], color: SiniearColors.soft),
        ];
      case ClubManagementStage.close:
        return [
          _text('동호회 운영을 종료할까요?', medium: true),
          _panel([_text(club!.name, medium: true), _text('예정된 모임 없음')]),
          _text('종료 후에는 새 가입 신청과\n모임 생성을 할 수 없어요'),
          _text('동호회 활동 기록은 삭제되지 않아요', muted: true),
        ];
      case ClubManagementStage.blocked:
        return [
          _panel([
            _text('예정된 모임이 있어요', medium: true),
            _text('예정된 모임 ${_meetings.length}개를 먼저 취소한 뒤\n동호회를 종료해 주세요'),
          ]),
          for (final m in _meetings)
            SiniearCardLink(
              label: m.title,
              help: m.when,
              onTap: () => _openMeeting(m),
            ),
        ];
      case ClubManagementStage.closed:
        return [
          _panel([
            _text('운영 종료', medium: true),
            _text(club!.name, medium: true),
          ]),
          _text('새 가입 신청과 모임 생성이 중단됐어요\n지난 활동 기록은 그대로 남아 있어요'),
        ];
      case ClubManagementStage.schedules:
        return [
          _text(club!.name, medium: true),
          if (_meetings.isEmpty)
            _panel([_text('등록된 모임이 없어요')], color: SiniearColors.soft),
          for (final m in _meetings)
            SiniearCardLink(
              label: m.title,
              help: m.when,
              onTap: () => _openMeeting(m),
            ),
        ];
    }
  }

  Widget _footer() => switch (_stage) {
    ClubManagementStage.manage => _button(
      widget.manageBackLabel,
      _back,
      secondary: true,
    ),
    ClubManagementStage.applications => _button(
      '동호회 관리로',
      () => _go(ClubManagementStage.manage),
      secondary: true,
    ),
    ClubManagementStage.approve => _button(
      '가입 승인',
      _selected == null ? null : _review,
      loading: _busy,
    ),
    ClubManagementStage.reject => _button(
      '가입 거절',
      _selected == null ? null : _review,
      danger: true,
      loading: _busy,
    ),
    ClubManagementStage.create => _button('동호회 만들기', _save, loading: _busy),
    ClubManagementStage.edit => _button('변경 내용 저장', _save, loading: _busy),
    ClubManagementStage.created => _button('동호회 관리하기', () async {
      _go(ClubManagementStage.manage);
      await _refreshApplications();
    }),
    ClubManagementStage.edited => _button(
      '동호회 관리로',
      () => _go(ClubManagementStage.manage),
    ),
    ClubManagementStage.close => _button(
      '동호회 종료하기',
      _close,
      danger: true,
      loading: _busy,
    ),
    ClubManagementStage.blocked => _button('동호회 일정 확인', () => _schedule()),
    ClubManagementStage.closed => _button('내 모임으로', _myMeetings),
    ClubManagementStage.schedules => _button(
      '동호회 관리로',
      () => _go(ClubManagementStage.manage),
      secondary: true,
    ),
  };
  @override
  Widget build(BuildContext context) {
    final heading = _heading;
    final bottomReturn = switch (_stage) {
      ClubManagementStage.approve || ClubManagementStage.reject => '돌아가기',
      ClubManagementStage.close => '계속 운영하기',
      ClubManagementStage.blocked => '관리 화면으로 돌아가기',
      _ => null,
    };
    return PopScope(
      canPop:
          !_busy &&
          (_stage == ClubManagementStage.manage ||
              (_stage == ClubManagementStage.create && !_dirty)),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: LayoutBuilder(
                builder: (c, constraints) => SingleChildScrollView(
                  key: ValueKey(_stage),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 32).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: _busy ? null : _back,
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 24),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: SiniearColors.text,
                                    textStyle: SiniearTypography.formRegular,
                                  ),
                                  child: Text('‹  ${heading.$1}'),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                heading.$2,
                                style: SiniearTypography.formTitle,
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          if (_loading)
                            const Center(child: CircularProgressIndicator())
                          else if (_ready &&
                              (_club != null ||
                                  _stage == ClubManagementStage.create))
                            ..._spaced(_content(), 24),
                          if (_error != null || !_sameAccount) ...[
                            const SizedBox(height: 24),
                            Semantics(
                              liveRegion: true,
                              child: _text(
                                !_sameAccount
                                    ? '계정이 변경됐어요. 이 화면을 닫고 다시 열어 주세요.'
                                    : _error!,
                              ),
                            ),
                            if (!_busy &&
                                _sameAccount &&
                                !(_uncertain &&
                                    _stage == ClubManagementStage.create))
                              TextButton(
                                onPressed: _load,
                                child: Text(
                                  _uncertain ? '현재 상태 다시 확인' : '다시 불러오기',
                                ),
                              ),
                          ],
                          if (bottomReturn != null) ...[
                            const Spacer(),
                            const SizedBox(height: 24),
                            _button(bottomReturn, _back, secondary: true),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: _footer(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ClubApplicationCard extends StatelessWidget {
  const ClubApplicationCard({
    super.key,
    required this.application,
    this.showActions = true,
    this.onApprove,
    this.onReject,
  });
  final ClubApplication application;
  final bool showActions;
  final VoidCallback? onApprove, onReject;
  @override
  Widget build(BuildContext context) {
    final r = application, pending = application.status == 'pending';
    return SiniearSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(r.name, style: SiniearTypography.formMedium),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: r.status == 'rejected'
                      ? SiniearColors.soft
                      : SiniearColors.tint,
                  borderRadius: SiniearRadii.field,
                ),
                child: Text(
                  r.statusLabel,
                  style: SiniearTypography.formRegular.copyWith(
                    color: r.status == 'rejected'
                        ? SiniearColors.navInactive
                        : SiniearColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            r.when,
            style: SiniearTypography.formRegular.copyWith(
              color: SiniearColors.navInactive,
            ),
          ),
          if (pending && r.message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(r.message, style: SiniearTypography.formRegular),
          ],
          if (pending && showActions) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SiniearButton(
                    label: '거절',
                    onPressed: onReject,
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SiniearButton(
                    label: '승인',
                    onPressed: onApprove,
                    formTypography: true,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
