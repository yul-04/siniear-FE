import 'package:flutter/widgets.dart';
import 'club_meetings_data.dart';

class ClubAccountScope extends InheritedWidget {
  const ClubAccountScope({super.key, required this.data, required super.child});
  final ClubMeetingsData data;
  static ClubMeetingsData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ClubAccountScope>()?.data;
  @override
  bool updateShouldNotify(ClubAccountScope oldWidget) => data != oldWidget.data;
}
