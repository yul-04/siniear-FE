import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart' show apiKoreaTime;
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'encouragement_repository.dart' show encouragementTags;

class EncouragementInboxData {
  EncouragementInboxData(Map<String, dynamic> data) {
    if (data['items'] is! List ||
        data['tag_counts'] is! List ||
        (data['next_cursor'] != null && data['next_cursor'] is! String)) {
      throw const ApiException('받은 응원 정보를 확인하지 못했어요.');
    }
    try {
      items = (data['items'] as List).map((item) {
        final value = Map<String, dynamic>.from(item as Map);
        final tags = (value['tags'] as List).cast<String>();
        if (value['id'] is! String ||
            tags.isEmpty ||
            tags.any((tag) => !encouragementTags.containsKey(tag)) ||
            (value['text'] != null && value['text'] is! String)) {
          throw const FormatException();
        }
        apiKoreaTime(value['created_at'] as String);
        return value;
      }).toList();
      counts = {};
      for (final row in data['tag_counts'] as List) {
        final tag = row['tag'];
        final count = row['count'];
        if (tag is! String ||
            !encouragementTags.containsKey(tag) ||
            count is! int ||
            count < 0 ||
            counts.containsKey(tag)) {
          throw const FormatException();
        }
        counts[tag] = count;
      }
      if (counts.length != encouragementTags.length) {
        throw const FormatException();
      }
      nextCursor = data['next_cursor'] as String?;
    } on Object {
      throw const ApiException('받은 응원 응답 형식을 확인해 주세요.');
    }
  }
  late final List<Map<String, dynamic>> items;
  late final Map<String, int> counts;
  late final String? nextCursor;
  int get totalCount => counts.values.fold<int>(0, (sum, count) => sum + count);
}

abstract class EncouragementInboxRepository {
  String get account;
  Future<EncouragementInboxData> load(String groupId, {String? cursor});
}

class ApiEncouragementInboxRepository extends EncouragementInboxRepository {
  ApiEncouragementInboxRepository(this.api, {this.memberId});
  final ApiClient api;
  final String? memberId;
  @override
  String get account =>
      '${api.config.origin}|${api.config.userId}|${api.config.seniorId}';
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) async {
    final original = account;
    final data = await api.request(
      'GET',
      memberId == null
          ? 'groups/$groupId/me/encouragements'
          : 'groups/$groupId/members/$memberId/encouragements',
      query: {'limit': '20', if (cursor != null) 'cursor': cursor},
    );
    if (account != original) {
      throw const ApiException('로그인 계정이 변경됐어요. 다시 열어 주세요.');
    }
    if (data is! Map) throw const ApiException('받은 응원 정보를 확인하지 못했어요.');
    return EncouragementInboxData(Map<String, dynamic>.from(data));
  }
}

/// R05: the signed-in member's received encouragements in one group.
class EncouragementInboxPage extends StatefulWidget {
  const EncouragementInboxPage({
    super.key,
    required this.repository,
    required this.groupId,
    required this.card,
    this.refreshCard,
    this.title = '내 명함의 응원',
    this.backLabel = '내 동호회 명함으로',
    this.onBack,
    this.onCountChanged,
  });
  final EncouragementInboxRepository? repository;
  final String groupId;
  final Widget card;
  final Future<Widget> Function()? refreshCard;
  final String title, backLabel;
  final VoidCallback? onBack;
  final ValueChanged<int>? onCountChanged;
  @override
  State<EncouragementInboxPage> createState() => _EncouragementInboxPageState();
}

class _EncouragementInboxPageState extends State<EncouragementInboxPage> {
  late final _account = widget.repository?.account;
  late Widget _card = widget.card;
  final _items = <Map<String, dynamic>>[];
  final _seenCursors = <String>{};
  Map<String, int>? _counts;
  String? _cursor, _error;
  bool _loading = false, _retryReset = false;
  int get _total => _counts?.values.fold<int>(0, (a, b) => a + b) ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(reset: true);
    });
  }

  void _checkAccount() {
    if (widget.repository?.account != _account) {
      throw const ApiException('로그인 계정이 변경됐어요. 화면을 다시 열어 주세요.');
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _checkAccount();
      final repo = widget.repository;
      if (repo == null) {
        throw const ApiException('서버에 로그인하면 받은 응원을 확인할 수 있어요.');
      }
      final card = reset && widget.refreshCard != null
          ? await widget.refreshCard!()
          : _card;
      _checkAccount();
      final data = await repo.load(
        widget.groupId,
        cursor: reset ? null : _cursor,
      );
      _checkAccount();
      if (!mounted) return;
      if (!reset &&
          data.nextCursor != null &&
          _seenCursors.contains(data.nextCursor)) {
        throw const ApiException(
          '응원 목록을 처음부터 다시 불러와 주세요.',
          code: 'INVALID_CURSOR',
        );
      }
      setState(() {
        if (reset) {
          _items.clear();
          _seenCursors.clear();
        }
        _card = card;
        final ids = _items.map((item) => item['id']).toSet();
        _items.addAll(data.items.where((item) => ids.add(item['id'])));
        // tag_counts already covers all meetings and pages for this member.
        _counts = data.counts;
        _cursor = data.nextCursor;
        if (_cursor != null) {
          _seenCursors.add(_cursor!);
        }
        _retryReset = false;
      });
      widget.onCountChanged?.call(data.totalCount);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException
              ? switch (e.code) {
                  'GROUP_MEMBER_NOT_FOUND' => '현재 동호회 회원인지 회원 목록에서 다시 확인해 주세요.',
                  'MEMBERSHIP_REQUIRED' ||
                  'ENCOURAGEMENT_FORBIDDEN' => '같은 동호회의 현재 회원만 응원을 확인할 수 있어요.',
                  _ => e.message,
                }
              : '받은 응원을 불러오지 못했어요.';
          _retryReset = reset;
          if ((e is ApiException && e.code == 'INVALID_CURSOR') ||
              widget.repository?.account != _account) {
            _cursor = null;
            _counts = null;
            _items.clear();
            _seenCursors.clear();
            _retryReset = true;
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Widget _muted(String text) => Text(
    text,
    style: SiniearTypography.formRegular.copyWith(
      color: SiniearColors.navInactive,
    ),
  );

  Widget _message(Map<String, dynamic> item) {
    final date = apiKoreaTime(item['created_at'] as String);
    return SiniearSurface(
      color: SiniearColors.tint,
      bordered: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The supplied MessageView has no author name. Never infer one from
          // the recipient or from a nickname match in an unrelated member list.
          _muted('${date.year}년 ${date.month}월 ${date.day}일'),
          const SizedBox(height: 8),
          Text(item['text'] as String, style: SiniearTypography.formRegular),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in item['tags'] as List)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: SiniearColors.background,
                    border: Border.all(color: SiniearColors.border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    encouragementTags[tag]!,
                    style: SiniearTypography.formRegular,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countedTags = encouragementTags.entries
        .where((tag) => (_counts?[tag.key] ?? 0) > 0)
        .toList();
    final messages = _items
        .where((item) => (item['text'] as String? ?? '').trim().isNotEmpty)
        .toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: RefreshIndicator(
              onRefresh: () => _load(reset: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed:
                          widget.onBack ?? () => Navigator.maybePop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: SiniearColors.text,
                        textStyle: SiniearTypography.formRegular,
                      ),
                      child: Text('‹ ${widget.backLabel}'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(widget.title, style: SiniearTypography.formTitle),
                  const SizedBox(height: 24),
                  KeyedSubtree(
                    key: const ValueKey('encouragement-own-card'),
                    child: _card,
                  ),
                  const SizedBox(height: 24),
                  if (_counts != null) ...[
                    if (_total == 0)
                      SiniearSurface(
                        color: SiniearColors.tint,
                        bordered: false,
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '아직 받은 응원이 없어요',
                              style: SiniearTypography.formMedium,
                            ),
                            SizedBox(height: 8),
                            Text(
                              '이 동호회에서 받은 태그 0개\n응원이 쌓이면 이곳에서 볼 수 있어요',
                              style: SiniearTypography.formRegular,
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              '받은 응원 태그',
                              style: SiniearTypography.formMedium,
                            ),
                            const SizedBox(height: 8),
                            _muted('이 동호회에서 받은 태그 $_total개'),
                            const SizedBox(height: 8),
                            for (final tag in countedTags) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tag.value,
                                        style: SiniearTypography.formRegular,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Text(
                                      '${_counts![tag.key]}개',
                                      style: SiniearTypography.formMedium
                                          .copyWith(
                                            color: SiniearColors.primary,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (tag.key != countedTags.last.key)
                                const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        '받은 응원 문구',
                        style: SiniearTypography.formMedium,
                      ),
                      const SizedBox(height: 24),
                      for (final item in messages) ...[
                        _message(item),
                        const SizedBox(height: 24),
                      ],
                      if (messages.isEmpty && _cursor == null)
                        _muted('아직 받은 응원 문구가 없어요.'),
                    ],
                  ],
                  if (_error != null) ...[
                    Text(_error!, style: SiniearTypography.formRegular),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => _load(reset: _retryReset),
                      child: const Text('다시 불러오기'),
                    ),
                  ],
                  if (_loading)
                    const Center(child: CircularProgressIndicator()),
                  if (_cursor != null && _error == null && !_loading)
                    SiniearButton(
                      label: '더 보기',
                      variant: SiniearButtonVariant.secondary,
                      formTypography: true,
                      onPressed: () => _load(),
                    ),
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
                label: widget.backLabel,
                variant: SiniearButtonVariant.secondary,
                borderColor: SiniearColors.border,
                formTypography: true,
                onPressed: widget.onBack ?? () => Navigator.maybePop(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
