import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/api/api_meeting_repository.dart';

void main() {
  test(
    'Live GCP read-only contract check',
    () async {
      final repo = ApiMeetingRepository(ApiClient(ApiConfig.fromEnvironment()));
      addTearDown(repo.dispose);
      await repo.refreshHome();
      expect(repo.meetings, isNotEmpty);
      expect(repo.groups, isNotEmpty);
      final detail = await repo.load(repo.meetings.first);
      expect(detail.meeting.id, repo.meetings.first.id);
      // No POST, PATCH or DELETE is performed against shared data.
    },
    skip: !const bool.fromEnvironment('LIVE_API'),
  );
}
