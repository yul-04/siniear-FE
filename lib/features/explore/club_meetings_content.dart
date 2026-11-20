import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import 'club_meetings_data.dart';

class ClubMeetingsContent extends StatelessWidget {
  const ClubMeetingsContent({
    super.key,
    required this.data,
    required this.selectedClubId,
    required this.onClubSelected,
    required this.onSearch,
    required this.onCreateMeeting,
  });

  final ClubMeetingsData data;
  final String? selectedClubId;
  final ValueChanged<String?> onClubSelected;
  final VoidCallback onSearch;
  final ValueChanged<ClubMembership> onCreateMeeting;

  void _createMeeting(BuildContext context) {
    final clubs = data.managedClubs;
    if (clubs.isEmpty) return;
    onCreateMeeting(
      clubs.firstWhere(
        (club) => club.id == selectedClubId,
        orElse: () => clubs.first,
      ),
    );
  }

  void _showMeeting(
    BuildContext context,
    ClubMeeting meeting,
    ClubMembership club,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: SiniearColors.background,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${club.name} · 회원 전용',
                style: SiniearTypography.formRegular,
              ),
              const SizedBox(height: 8),
              Text(meeting.title, style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              Text(meeting.when, style: SiniearTypography.formRegular),
              const SizedBox(height: 8),
              Text(meeting.members, style: SiniearTypography.formRegular),
              const SizedBox(height: 24),
              SiniearButton(
                label: '닫기',
                formTypography: true,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clubs = data.approvedClubs;
    final meetings = data.meetingsFor(selectedClubId);
    final clubsById = {for (final club in clubs) club.id: club};
    final spacing = data.canCreateMeeting ? 16.0 : 24.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (clubs.isNotEmpty) ...[
          SiniearFilterRow(
            key: const PageStorageKey('club-filters'),
            children: [
              SiniearChoiceButton(
                label: '전체',
                selected: selectedClubId == null,
                textStyle: SiniearTypography.formMedium,
                onPressed: () => onClubSelected(null),
              ),
              for (final club in clubs)
                SiniearChoiceButton(
                  key: ValueKey('club-filter-${club.id}'),
                  label: club.filterLabel,
                  selected: selectedClubId == club.id,
                  minWidth: 128,
                  textStyle: SiniearTypography.formMedium,
                  onPressed: () => onClubSelected(club.id),
                ),
            ],
          ),
          SizedBox(height: spacing),
        ],
        ClubSearchButton(onPressed: onSearch),
        SizedBox(height: spacing),
        const Text('가입 동호회 모임', style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        if (meetings.isEmpty)
          _EmptyClubMeetings(
            hasApprovedClubs: clubs.isNotEmpty,
            hasPendingClubs: data.memberships.any(
              (club) => club.status == ClubMembershipStatus.pending,
            ),
            onSearch: onSearch,
            onShowAll: () => onClubSelected(null),
          )
        else
          for (var index = 0; index < meetings.length; index++) ...[
            if (index > 0) const SizedBox(height: 16),
            SiniearMeetingCard.club(
              key: ValueKey(meetings[index].id),
              category: '${clubsById[meetings[index].clubId]!.name} · 회원 전용',
              title: meetings[index].title,
              when: meetings[index].when,
              where: meetings[index].members,
              onTap: () => _showMeeting(
                context,
                meetings[index],
                clubsById[meetings[index].clubId]!,
              ),
            ),
          ],
        if (data.canCreateMeeting) ...[
          const SizedBox(height: 16),
          const Text('모임장 계정 · 일정 작성 가능', style: SiniearTypography.formRegular),
          const SizedBox(height: 16),
          SiniearButton(
            label: '＋ 동호회 모임 만들기',
            formTypography: true,
            onPressed: () => _createMeeting(context),
          ),
        ],
      ],
    );
  }
}

class _EmptyClubMeetings extends StatelessWidget {
  const _EmptyClubMeetings({
    required this.hasApprovedClubs,
    required this.hasPendingClubs,
    required this.onSearch,
    required this.onShowAll,
  });
  final bool hasApprovedClubs;
  final bool hasPendingClubs;
  final VoidCallback onSearch;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: const BoxDecoration(
      color: SiniearColors.soft,
      borderRadius: SiniearRadii.control,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          hasApprovedClubs ? '예정된 모임이 없어요.' : '아직 가입한 동호회가 없어요.',
          style: SiniearTypography.formMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          hasApprovedClubs
              ? '다른 가입 동호회의 모임도 확인해 보세요.'
              : hasPendingClubs
              ? '가입 승인 후 동호회 모임을 볼 수 있어요.'
              : '관심 있는 동호회를 찾아보세요.',
          style: SiniearTypography.formRegular,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        SiniearButton(
          label: hasApprovedClubs ? '전체 동호회 모임 보기' : '다른 동호회 찾기',
          formTypography: true,
          variant: SiniearButtonVariant.secondary,
          onPressed: hasApprovedClubs ? onShowAll : onSearch,
        ),
      ],
    ),
  );
}

class ClubSearchButton extends StatelessWidget {
  const ClubSearchButton({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 56),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.centerLeft,
      foregroundColor: SiniearColors.navInactive,
      textStyle: SiniearTypography.formRegular,
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
    ),
    child: const Text('다른 동호회 이름이나 관심사 검색'),
  );
}
