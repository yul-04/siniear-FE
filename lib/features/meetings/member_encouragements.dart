import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../card_book/card_book_navigation.dart' show returnToCardBook;
import 'encouragement_inbox.dart';

class EncouragementMember {
  const EncouragementMember(this.seniorId, this.nickname);
  final String seniorId, nickname;
}

class EncouragementMemberPage {
  const EncouragementMemberPage(this.items, this.cursor);
  final List<EncouragementMember> items;
  final String? cursor;
}

abstract class MemberEncouragementRepository {
  String get account;
  String? get currentSeniorId => null;
  Future<EncouragementMemberPage> members(String groupId, {String? cursor});
  EncouragementInboxRepository inbox(String seniorId);
}

class ApiMemberEncouragementRepository extends MemberEncouragementRepository {
  ApiMemberEncouragementRepository(this.api);
  final ApiClient api;
  @override
  String get account =>
      '${api.config.origin}|${api.config.userId}|${api.config.seniorId}';
  @override
  String get currentSeniorId => api.config.seniorId;
  @override
  Future<EncouragementMemberPage> members(
    String groupId, {
    String? cursor,
  }) async {
    final original = account;
    final data = await api.request(
      'GET',
      'groups/$groupId/members',
      query: {'limit': '20', if (cursor != null) 'cursor': cursor},
    );
    if (original != account) {
      throw const ApiException('로그인 계정이 변경됐어요. 다시 열어 주세요.');
    }
    if (data is! Map ||
        data['items'] is! List ||
        (data['next_cursor'] != null && data['next_cursor'] is! String)) {
      throw const ApiException('동호회 회원 목록을 확인하지 못했어요.');
    }
    final rows = <EncouragementMember>[];
    for (final item in data['items'] as List) {
      if (item is! Map ||
          item['senior_id'] is! String ||
          item['nickname'] is! String ||
          (item['senior_id'] as String).isEmpty ||
          (item['nickname'] as String).trim().isEmpty) {
        throw const ApiException('동호회 회원 정보를 확인하지 못했어요.');
      }
      rows.add(EncouragementMember(item['senior_id'], item['nickname']));
    }
    return EncouragementMemberPage(rows, data['next_cursor'] as String?);
  }

  @override
  EncouragementInboxRepository inbox(String seniorId) =>
      ApiEncouragementInboxRepository(api, memberId: seniorId);
}

/// Only the confirmed group/name from GroupMember are used as card data.
/// The API does not link a member's senior_id to an exchanged card_id.
EncouragementInboxPage memberEncouragementPage({
  required String groupId,
  required String groupName,
  required EncouragementMember member,
  required EncouragementInboxRepository repository,
  Widget? card,
  VoidCallback? onBack,
}) => EncouragementInboxPage(
  key: ValueKey('member-encouragement-$groupId-${member.seniorId}'),
  groupId: groupId,
  repository: repository,
  title: '${member.nickname} 님의 응원',
  backLabel: '명함첩으로',
  onBack: onBack,
  card:
      card ??
      SiniearGroupCard(
        group: groupName,
        displayName: member.nickname,
        membership: '',
        activityTitle: '',
        showAvatar: false,
      ),
);

class MemberEncouragementsPage extends StatefulWidget {
  const MemberEncouragementsPage({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.repository,
  });
  final String groupId, groupName;
  final MemberEncouragementRepository? repository;
  @override
  State<MemberEncouragementsPage> createState() =>
      _MemberEncouragementsPageState();
}

class _MemberEncouragementsPageState extends State<MemberEncouragementsPage> {
  late String? _account = widget.repository?.account;
  int _request = 0;
  final _members = <EncouragementMember>[];
  final _seen = <String>{};
  String? _cursor, _error;
  bool _loading = false, _retryReset = false;
  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant MemberEncouragementsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId ||
        oldWidget.repository != widget.repository ||
        _account != widget.repository?.account) {
      _request++;
      _loading = false;
      _members.clear();
      _seen.clear();
      _cursor = null;
      _account = widget.repository?.account;
      _load(reset: true);
    }
  }

  void _check() {
    if (_account != widget.repository?.account) {
      throw const ApiException('로그인 계정이 변경됐어요. 다시 열어 주세요.');
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = widget.repository;
      if (repo == null) {
        throw const ApiException('서버에 로그인하면 동호회 회원의 응원을 확인할 수 있어요.');
      }
      _check();
      final page = await repo.members(
        widget.groupId,
        cursor: reset ? null : _cursor,
      );
      if (!mounted || request != _request) return;
      _check();
      if (!mounted) return;
      if (!reset && page.cursor != null && _seen.contains(page.cursor)) {
        throw const ApiException(
          '회원 목록을 처음부터 다시 불러와 주세요.',
          code: 'INVALID_CURSOR',
        );
      }
      setState(() {
        if (reset) {
          _members.clear();
          _seen.clear();
        }
        final ids = _members.map((m) => m.seniorId).toSet();
        _members.addAll(
          page.items.where(
            (m) => m.seniorId != repo.currentSeniorId && ids.add(m.seniorId),
          ),
        );
        _cursor = page.cursor;
        if (_cursor != null) {
          _seen.add(_cursor!);
        }
        _retryReset = false;
      });
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = e is ApiException ? e.message : '회원 목록을 불러오지 못했어요.';
          _retryReset = reset;
          if ((e is ApiException && e.code == 'INVALID_CURSOR') ||
              _account != widget.repository?.account) {
            _members.clear();
            _seen.clear();
            _cursor = null;
            _retryReset = true;
          }
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _open(EncouragementMember member) async {
    final repo = widget.repository;
    final groupId = widget.groupId, groupName = widget.groupName;
    if (repo == null) return;
    try {
      _check();
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          settings: const RouteSettings(
            name: '/groups/member-encouragements/detail',
          ),
          builder: (routeContext) => memberEncouragementPage(
            groupId: groupId,
            groupName: groupName,
            member: member,
            repository: repo.inbox(member.seniorId),
            onBack: () => returnToCardBook(routeContext),
          ),
        ),
      );
      if (mounted && groupId == widget.groupId) await _load(reset: true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('회원이 받은 응원')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                Text(widget.groupName, style: SiniearTypography.formMedium),
                const SizedBox(height: 16),
                const Text(
                  '응원을 확인할 회원을 선택해 주세요',
                  style: SiniearTypography.formRegular,
                ),
                const SizedBox(height: 24),
                for (final member in _members) ...[
                  SiniearCardLink(
                    key: ValueKey('encouragement-member-${member.seniorId}'),
                    label: member.nickname,
                    help: '받은 응원 보기',
                    onTap: () => _open(member),
                  ),
                  const SizedBox(height: 16),
                ],
                if (!_loading &&
                    _error == null &&
                    _members.isEmpty &&
                    _cursor == null)
                  const Text(
                    '아직 응원을 확인할 다른 회원이 없어요.',
                    style: SiniearTypography.formRegular,
                  ),
                if (_error != null) ...[
                  Text(_error!, style: SiniearTypography.formRegular),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => _load(reset: _retryReset),
                    child: const Text('다시 불러오기'),
                  ),
                ],
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (_cursor != null && _error == null && !_loading)
                  SiniearButton(
                    label: '회원 더 보기',
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                    onPressed: () => _load(),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
