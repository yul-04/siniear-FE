import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/api/api_meeting_repository.dart';
import 'package:siniear_fe/api/api_search.dart';
import 'package:siniear_fe/features/auth/activity_region.dart';
import 'package:siniear_fe/features/explore/club_management_repository.dart';

void main() {
  test(
    'Joined clubs display Jungnang instead of a raw code outside the account region',
    () {
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          token: 'token',
          userId: 'user',
          seniorId: 'senior',
          regionCode: '11110',
          regionLabel: '서울 종로구',
        ),
      );
      addTearDown(api.close);
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      repo.cacheGroup({
        'id': 'club',
        'name': '중랑구 산책 동호회',
        'region_code': '11260',
        'description': '동네에서 함께 걸어요',
        'interests': ['산책'],
        'status': 'active',
        'my_membership_status': 'member',
        'owner_id': 'other',
      });
      expect(repo.joinedClubs.memberships.single.region, '서울 중랑구');
      expect(repo.regionLabel('1126010100'), '서울 중랑구');
      expect(repo.regionLabel('11110'), '서울 종로구');
      expect(repo.regionLabel('99999'), '지역 99999');
    },
  );

  test(
    'Search retains server region names and resolves known districts missing from metadata',
    () {
      final page = SearchPageData({
        'items': [],
        'total_count': 0,
        'next_cursor': null,
        'regions': [
          {'region_code': '11260', 'name': '서울특별시 중랑구'},
        ],
      });
      expect(page.regionName('11260'), '서울특별시 중랑구');
      expect(page.regionName('1126010100'), '서울특별시 중랑구');
      final withoutMetadata = SearchPageData({
        'items': [],
        'total_count': 0,
        'next_cursor': null,
        'regions': [],
      });
      expect(withoutMetadata.regionName('11260'), '서울 중랑구');
      expect(withoutMetadata.regionName('1126010100'), '서울 중랑구');
      expect(withoutMetadata.regionName('99999'), '지역 99999');
    },
  );

  test(
    'Management and shared district lookup handle both district and neighborhood codes',
    () {
      expect(ActivityRegions.forCode('11260')?.district, '중랑구');
      expect(ActivityRegions.forCode('1126010100')?.district, '중랑구');
      expect(ActivityRegions.forCode('11260invalid'), isNull);
      final club = ManagedClub({
        'id': 'club',
        'name': '중랑구 모임',
        'status': 'active',
        'region_code': '1126010100',
      });
      expect(club.region, '서울 중랑구');
    },
  );
}
