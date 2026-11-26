import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../meetings/meeting_create_page.dart';
import '../meetings/meeting_data.dart';
import '../meetings/meeting_repository.dart';
import 'club_account_scope.dart';
import 'club_meetings_data.dart';
import 'club_directory_page.dart';

class ClubSelectionPage extends StatefulWidget {
  const ClubSelectionPage({
    super.key,
    this.data = ClubMeetingsData.sample,
    this.repository,
    this.initialClubId,
    this.district = '동작구',
  });
  final ClubMeetingsData data;
  final MeetingRepository? repository;
  final String? initialClubId;
  final String district;
  @override
  State<ClubSelectionPage> createState() => _ClubSelectionPageState();
}

class _ClubSelectionPageState extends State<ClubSelectionPage> {
  late String? _selectedId = widget.initialClubId;
  ClubMeetingsData get _data =>
      ClubAccountScope.maybeOf(context) ?? widget.data;
  void _search() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          ClubDirectoryPage(data: _data, repository: widget.repository),
    ),
  );
  Future<void> _continue(String id) async {
    if (!_data.approvedClubs.any((club) => club.id == id)) return;
    final result = await Navigator.push<MeetingDetail>(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: '/clubs/create', arguments: id),
        builder: (_) => MeetingCreatePage(
          clubId: id,
          clubData: _data,
          repository: widget.repository,
          district: widget.district,
        ),
      ),
    );
    if (mounted && result != null) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final clubs = _data.approvedClubs;
    final empty = clubs.isEmpty;
    final selected = clubs.any((club) => club.id == _selectedId)
        ? _selectedId
        : (empty ? null : clubs.first.id);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.chevron_left, size: 12),
                    label: const Text('동호회 탐색으로 돌아가기'),
                    style: TextButton.styleFrom(
                      foregroundColor: SiniearColors.text,
                      textStyle: SiniearTypography.formRegular,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  empty ? '가입한 동호회' : '동호회 선택',
                  style: SiniearTypography.formTitle,
                ),
                const SizedBox(height: 24),
                Text(
                  empty
                      ? '가입한 동호회에서 모임을 만들 수 있어요\n먼저 동호회를 찾아 가입해 보세요'
                      : '가입 승인된 동호회를 선택해 주세요\n일반 회원도 모임을 만들 수 있어요',
                  style: SiniearTypography.formRegular,
                ),
                const SizedBox(height: 24),
                if (empty) ...[
                  Container(
                    key: const ValueKey('empty-managed-clubs'),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: SiniearColors.tint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '가입한 동호회가 없어요',
                          style: SiniearTypography.formMedium,
                        ),
                        SizedBox(height: 16),
                        Text(
                          '가입 승인 후 동호회 모임을 만들고\n다른 회원들과 함께 참여할 수 있어요',
                          style: SiniearTypography.formRegular,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '번개모임은 누구나 만들 수 있어요\n동호회가 없어도 새로운 만남을 열어 보세요',
                    style: SiniearTypography.formRegular,
                  ),
                  const SizedBox(height: 24),
                  SiniearButton(
                    label: '번개모임 만들기',
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MeetingCreatePage(repository: widget.repository),
                      ),
                    ),
                  ),
                ] else ...[
                  Text(
                    '가입한 동호회 ${clubs.length}개',
                    style: SiniearTypography.formMedium,
                  ),
                  const SizedBox(height: 16),
                  for (final club in clubs) ...[
                    Semantics(
                      selected: club.id == selected,
                      child: Material(
                        color: club.id == selected
                            ? SiniearColors.tint
                            : SiniearColors.background,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: club.id == selected
                                ? SiniearColors.primary
                                : SiniearColors.border,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => _selectedId = club.id),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 168),
                            padding: const EdgeInsets.all(17),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${club.interest} · ${club.region}',
                                  style: SiniearTypography.formRegular,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  club.name,
                                  style: SiniearTypography.formMedium,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  club.description,
                                  style: SiniearTypography.formRegular,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  club.id == selected
                                      ? '${club.role == ClubRole.leader ? '모임장' : '회원'} · 선택됨'
                                      : '${club.role == ClubRole.leader ? '모임장' : '회원'} · 선택 가능',
                                  style: SiniearTypography.formRegular,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  SiniearButton(
                    label: '동호회 찾아보기',
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                    onPressed: _search,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '가입 승인된 동호회에서 모임을 만들 수 있어요',
                    style: SiniearTypography.formRegular,
                  ),
                ],
              ],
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SiniearButton(
                label: empty ? '동호회 찾아보기' : '선택한 동호회로 계속',
                formTypography: true,
                onPressed: empty ? _search : () => _continue(selected!),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
