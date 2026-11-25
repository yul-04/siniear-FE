import 'package:flutter/material.dart';
import '../../design_system/redesign/redesign.dart';
import 'my_meetings_page.dart';
import 'meeting_repository.dart';

/// The new meeting-area navigation; profile/card screens migrate separately.
class MeetingNavigation extends StatelessWidget {
  const MeetingNavigation({
    super.key,
    required this.repository,
    this.onMeetings,
  });
  final MeetingRepository repository;
  final VoidCallback? onMeetings;
  @override
  Widget build(BuildContext context) => SiniearProfileNavigation(
    selected: SiniearProfileDestination.meetings,
    dimInactiveLabels: true,
    roundedSelection: false,
    onSelected: (destination) {
      switch (destination) {
        case SiniearProfileDestination.home:
          Navigator.of(context).popUntil((route) => route.isFirst);
        case SiniearProfileDestination.meetings:
          if (onMeetings != null) {
            onMeetings!();
          } else {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => MyMeetingsPage(repository: repository),
              ),
            );
          }
        case SiniearProfileDestination.cards:
        case SiniearProfileDestination.profile:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${destination.label} 화면을 준비하고 있어요.')),
          );
      }
    },
  );
}
