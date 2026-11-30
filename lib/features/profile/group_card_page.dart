import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import 'group_card_repository.dart';
import 'group_card_edit_page.dart';
import 'new_title_dialog.dart';
import '../card_book/card_qr_page.dart';
import '../meetings/encouragement_inbox.dart';

/// N04/N08 share this screen; the selected group's badge determines the artwork.
class GroupCardPage extends StatefulWidget {
  const GroupCardPage({
    super.key,
    required this.repository,
    this.initialGroupId,
    this.onPersonalCard,
    this.now,
    this.openEditorOnStart = false,
    this.newTitleNotice,
    this.encouragementInboxRepository,
  });
  final GroupCardRepository repository;
  final String? initialGroupId;
  final Future<void> Function()? onPersonalCard;
  final DateTime Function()? now;
  final bool openEditorOnStart;
  final NewTitleNotice? newTitleNotice;
  final EncouragementInboxRepository? encouragementInboxRepository;
  @override
  State<GroupCardPage> createState() => _GroupCardPageState();
}

class _GroupCardPageState extends State<GroupCardPage> {
  List<GroupCardData> _cards = [];
  GroupCardData? _selected;
  List<GroupCardTitle> _titles = [];
  Uint8List? _badge, _photo;
  bool _loading = true, _loadingTitles = false;
  String? _error, _badgeError, _photoError, _titlesError;
  int? _encouragementCount;
  bool _loadingEncouragementCount = false;
  String? _encouragementCountError;
  int _request = 0;
  Future<void>? _refreshing;
  bool _openedEditor = false;
  bool _openedNotice = false;
  final _scroll = ScrollController();
  final _titlesAnchor = GlobalKey();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _showNotice(GroupCardData card) async {
    final notice = widget.newTitleNotice;
    if (notice == null ||
        _selected?.id != card.id ||
        _openedNotice ||
        card.membershipId != notice.membershipId) {
      return;
    }
    final titles = _titles.where((t) => t.id == notice.titleId);
    if (titles.isEmpty || ModalRoute.of(context)?.isCurrent != true) return;
    _openedNotice = true;
    final action = notice.showPopup
        ? await showNewTitleDialog(
            context,
            groupName: card.groupName,
            title: titles.first.label,
            tier: titles.first.tier?.name,
          )
        : NewTitleAction.viewTitles;
    if (!mounted ||
        action != NewTitleAction.viewTitles ||
        _selected?.id != card.id) {
      return;
    }
    if (_titlesAnchor.currentContext == null && _scroll.hasClients) {
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    final target = _titlesAnchor.currentContext;
    if (mounted && target != null && target.mounted) {
      await Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
        alignment: 0,
      );
    }
  }

  Future<void> _edit(GroupCardData card) async {
    final saved = await Navigator.push<GroupCardData>(
      context,
      MaterialPageRoute<GroupCardData>(
        settings: const RouteSettings(name: '/group-card/edit'),
        builder: (_) => GroupCardEditPage(
          repository: widget.repository,
          card: card,
          badge: _badge,
          photo: _photo,
          now: widget.now,
        ),
      ),
    );
    if (saved != null && mounted) {
      setState(
        () => _cards = [
          for (final item in _cards) item.id == saved.id ? saved : item,
        ],
      );
      await _extras(saved);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refreshEncouragementCount = true}) =>
      _refreshing ??= _fetch(
        refreshEncouragementCount: refreshEncouragementCount,
      ).whenComplete(() => _refreshing = null);
  Future<void> _fetch({required bool refreshEncouragementCount}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    _request++;
    try {
      final rows = await widget.repository.load();
      if (!mounted) return;
      final noticeCards = rows.where(
        (c) => c.membershipId == widget.newTitleNotice?.membershipId,
      );
      final wanted =
          _selected?.groupId ??
          (noticeCards.isNotEmpty
              ? noticeCards.first.groupId
              : widget.initialGroupId);
      final matches = rows.where((c) => c.groupId == wanted);
      final selected = matches.isNotEmpty
          ? matches.first
          : rows.isEmpty
          ? null
          : rows.first;
      setState(() {
        _cards = rows;
        _selected = selected;
        _loading = false;
      });
      if (selected != null) {
        await _extras(
          selected,
          refreshEncouragementCount: refreshEncouragementCount,
        );
      }
      if (mounted &&
          selected != null &&
          widget.openEditorOnStart &&
          !_openedEditor) {
        _openedEditor = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _edit(selected);
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e is ApiException
              ? e.message
              : '모임 명함을 불러오지 못했어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  void _update(int request, VoidCallback action) {
    if (mounted && request == _request) setState(action);
  }

  EncouragementInboxRepository? get _encouragementRepository {
    final source = widget.repository;
    return widget.encouragementInboxRepository ??
        (source is ApiGroupCardRepository
            ? ApiEncouragementInboxRepository(source.api)
            : null);
  }

  Future<void> _loadEncouragementCount(GroupCardData card, int request) async {
    if (_loadingEncouragementCount) return;
    final repo = _encouragementRepository;
    if (repo == null) return;
    final account = repo.account;
    _update(request, () {
      _loadingEncouragementCount = true;
      _encouragementCountError = null;
    });
    try {
      final data = await repo.load(card.groupId);
      if (account != repo.account) throw const ApiException('로그인 계정이 변경됐어요.');
      _update(request, () => _encouragementCount = data.totalCount);
    } catch (_) {
      _update(request, () {
        _encouragementCount = null;
        _encouragementCountError = '받은 태그 수를 불러오지 못했어요';
      });
    } finally {
      _update(request, () => _loadingEncouragementCount = false);
    }
  }

  Future<void> _extras(
    GroupCardData card, {
    bool refreshEncouragementCount = true,
  }) async {
    final request = ++_request;
    setState(() {
      if (refreshEncouragementCount || _selected?.id != card.id) {
        _encouragementCount = null;
        _encouragementCountError = null;
      }
      _loadingEncouragementCount = false;
      _selected = card;
      _badge = null;
      _photo = null;
      _titles = [];
      _badgeError = null;
      _photoError = null;
      _titlesError = null;
      _loadingTitles = true;
    });
    await Future.wait([
      if (refreshEncouragementCount) _loadEncouragementCount(card, request),
      (() async {
        try {
          final titles = await widget.repository.titles(card);
          _update(request, () => _titles = titles);
        } on Object {
          _update(request, () => _titlesError = '활동 칭호를 불러오지 못했어요.');
        } finally {
          _update(request, () => _loadingTitles = false);
        }
      })(),
      (() async {
        if (!card.hasBadge || card.badgeAsset != null) return;
        try {
          final badge = await widget.repository.badge(card);
          if (badge == null) throw const ApiException('배지 이미지 없음');
          _update(request, () => _badge = badge);
        } on Object {
          _update(request, () => _badgeError = '동호회 배지를 불러오지 못했어요.');
        }
      })(),
      (() async {
        if (card.text('photo_url').isEmpty) return;
        try {
          final photo = await widget.repository.photo(card);
          if (photo == null) throw const ApiException('프로필 사진 없음');
          _update(request, () => _photo = photo);
        } on Object {
          _update(request, () => _photoError = '프로필 사진을 불러오지 못했어요.');
        }
      })(),
    ]);
    if (mounted && request == _request && widget.newTitleNotice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && request == _request) _showNotice(card);
      });
    }
  }

  Future<void> _choose() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .5,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text('동호회 선택', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              for (final card in _cards)
                ListTile(
                  title: Text(
                    card.groupName,
                    style: SiniearTypography.formRegular,
                  ),
                  selected: card.id == _selected?.id,
                  onTap: () => Navigator.pop(context, card.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id == null || !mounted || id == _selected?.id) return;
    await _extras(_cards.firstWhere((card) => card.id == id));
  }

  void _upcoming(String title) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$title 화면을 준비하고 있어요.')));

  void _returnToProfile() {
    final navigator = Navigator.of(context);
    final routes = context.findAncestorWidgetOfExactType<MaterialApp>()?.routes;
    if (!(routes?.containsKey('/profile') ?? false)) {
      navigator.maybePop();
      return;
    }
    var found = false;
    navigator.popUntil((route) {
      found = route.settings.name == '/profile';
      return found || route.isFirst;
    });
    if (!found) navigator.pushNamed('/profile');
  }

  Future<void> _personal() async {
    if (widget.onPersonalCard == null) {
      _upcoming('개인 명함');
      return;
    }
    await widget.onPersonalCard!();
    if (mounted) await _load();
  }

  Widget _titlePanel(GroupCardData card) => SiniearSurface(
    key: const ValueKey('group-card-titles'),
    color: SiniearColors.soft,
    bordered: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('받은 활동 칭호', style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        Text(
          '명함에는 한 개만 표시돼요',
          style: SiniearTypography.formRegular.copyWith(
            color: SiniearColors.navInactive,
          ),
        ),
        const SizedBox(height: 16),
        if (_loadingTitles)
          const Center(child: CircularProgressIndicator())
        else if (_titlesError != null) ...[
          Text(_titlesError!, style: SiniearTypography.formRegular),
          TextButton(
            onPressed: () => _extras(card),
            child: const Text('다시 불러오기'),
          ),
        ] else if (_titles.isEmpty)
          const Text('아직 받은 활동 칭호가 없어요.', style: SiniearTypography.formRegular)
        else
          for (var i = 0; i < _titles.length; i++) ...[
            if (i != 0) const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _titles[i].id == card.selectedTitleId
                    ? SiniearColors.tint
                    : SiniearColors.background,
                borderRadius: SiniearRadii.field,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SiniearActivityTitle(
                      title: _titles[i].label,
                      tier: _titles[i].tier?.name,
                    ),
                  ),
                  if (_titles[i].id == card.selectedTitleId) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '선택됨',
                        textAlign: TextAlign.end,
                        style: SiniearTypography.formRegular,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
      ],
    ),
  );

  Widget _front(GroupCardData card) {
    final title = card.titleFor(_titles);
    return SiniearGroupCard(
      group: card.groupName,
      displayName: card.name,
      membership: card.membershipLabel((widget.now ?? koreaNow)()),
      activityTitle: title.label,
      activityTier: title.tier?.name,
      badgeImage: _badge == null ? null : MemoryImage(_badge!),
      badge: card.badgeAsset == null
          ? null
          : SvgPicture.asset(
              card.badgeAsset!,
              width: 56,
              height: 56,
              excludeFromSemantics: true,
            ),
      showAvatar: card.has('avatar_key') || card.has('photo_url'),
      avatarImage: _photo == null ? null : MemoryImage(_photo!),
      avatar: _photo == null && card.text('avatar_key') == 'leaf'
          ? FittedBox(
              child: SvgPicture.asset(
                'assets/icons/meeting_leaf.svg',
                width: 64,
                height: 64,
              ),
            )
          : null,
    );
  }

  Future<void> _encouragements(GroupCardData card) async {
    final repo = _encouragementRepository;
    final account = repo?.account;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/group-card/encouragements'),
        builder: (_) => EncouragementInboxPage(
          repository: repo,
          groupId: card.groupId,
          card: _front(card),
          onCountChanged: (total) {
            if (mounted &&
                _selected?.id == card.id &&
                repo?.account == account) {
              setState(() {
                _encouragementCount = total;
                _encouragementCountError = null;
                _loadingEncouragementCount = false;
              });
            }
          },
          refreshCard: () async {
            await _load(refreshEncouragementCount: false);
            final fresh = _selected;
            if (!mounted ||
                fresh == null ||
                fresh.groupId != card.groupId ||
                _error != null ||
                _badgeError != null ||
                _photoError != null ||
                _titlesError != null) {
              throw const ApiException('현재 소속 명함을 다시 확인해 주세요.');
            }
            return _front(fresh);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = _selected;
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
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _returnToProfile,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: SiniearColors.text,
                          textStyle: SiniearTypography.formRegular,
                        ),
                        child: const Text('‹  내 프로필로 돌아가기'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('모임 소속 명함', style: SiniearTypography.formTitle),
                    const SizedBox(height: 24),
                    const Text(
                      '새로운 모임에 속한 나를 소개해요\n개인 명함과 모임 소속 명함은 따로 쓸 수 있어요',
                      style: SiniearTypography.formRegular,
                    ),
                    const SizedBox(height: 24),
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_error != null)
                      SiniearSurface(
                        child: Column(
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
                    else if (card == null)
                      SiniearSurface(
                        child: Column(
                          children: [
                            const Text(
                              '아직 모임 소속 명함이 없어요.',
                              style: SiniearTypography.formMedium,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              '동호회 가입이 승인되면 소속 명함을 확인할 수 있어요.',
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 16),
                            SiniearButton(
                              label: '동호회 찾아보기',
                              formTypography: true,
                              variant: SiniearButtonVariant.secondary,
                              onPressed: () =>
                                  Navigator.pushNamed(context, '/clubs').then((
                                    _,
                                  ) {
                                    if (mounted) _load();
                                  }),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      SiniearButton(
                        label: card.groupName,
                        trailing: const Icon(Icons.arrow_drop_down, size: 20),
                        formTypography: true,
                        variant: SiniearButtonVariant.secondary,
                        onPressed: _choose,
                      ),
                      const SizedBox(height: 24),
                      _front(card),
                      if (_badgeError != null || _photoError != null)
                        TextButton(
                          onPressed: () => _extras(card),
                          child: Text('${_badgeError ?? _photoError} 다시 불러오기'),
                        ),
                      const SizedBox(height: 24),
                      SiniearGroupCardBack(
                        role: card.text('role'),
                        introduction: card.text('group_intro'),
                      ),
                      const SizedBox(height: 24),
                      SiniearButton(
                        label: '모임 명함 꾸미기',
                        formTypography: true,
                        onPressed: () => _edit(card),
                      ),
                      const SizedBox(height: 24),
                      SiniearButton(
                        label: 'QR로 공유',
                        formTypography: true,
                        variant: SiniearButtonVariant.secondary,
                        borderColor: SiniearColors.primary,
                        onPressed: () => openCardQr(context, cardId: card.id),
                      ),
                      const SizedBox(height: 24),
                      SiniearCardLink(
                        key: const ValueKey('group-card-encouragements'),
                        label: '동호회에서 받은 응원',
                        help: _loadingEncouragementCount
                            ? '받은 태그 불러오는 중'
                            : _encouragementCountError ??
                                  (_encouragementCount == null
                                      ? '받은 태그 수 확인하기'
                                      : '동호회 전체 태그 $_encouragementCount개'),
                        onTap: () => _encouragements(card),
                      ),
                      if (_encouragementCountError != null)
                        TextButton(
                          onPressed: _loadingEncouragementCount
                              ? null
                              : () => _loadEncouragementCount(card, _request),
                          child: const Text('받은 태그 수 다시 불러오기'),
                        ),
                      const SizedBox(height: 24),
                      KeyedSubtree(
                        key: _titlesAnchor,
                        child: _titlePanel(card),
                      ),
                      const SizedBox(height: 24),
                      SiniearButton(
                        label: '개인 명함 보기',
                        formTypography: true,
                        variant: SiniearButtonVariant.secondary,
                        onPressed: _personal,
                      ),
                    ],
                  ],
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
              constraints: const BoxConstraints(maxWidth: 400),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: SiniearButton(
                  label: '내 프로필로 돌아가기',
                  formTypography: true,
                  onPressed: _returnToProfile,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
