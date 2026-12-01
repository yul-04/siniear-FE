import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../../design_system/design_system.dart';
import 'club_management_page.dart';
import 'club_management_repository.dart';

const clubManagementScreens = {
  'M24': '동호회 관리',
  'M25': '가입 신청 관리',
  'M25-B': '처리 내역 없음',
  'M26': '가입 승인 확인',
  'M27': '승인 후 대기 목록',
  'M27-B': '승인 처리 내역',
  'M28': '가입 거절 확인',
  'M29': '거절 후 대기 목록',
  'M29-B': '처리 완료 목록',
  'M30': '동호회 만들기',
  'M31': '동호회 생성 완료',
  'M32': '동호회 정보 수정',
  'M33': '정보 저장 완료',
  'M34': '운영 종료 확인',
  'M35': '예정 모임으로 종료 불가',
  'M36': '운영 종료 완료',
};

ClubManagementPage localClubManagementPreview(String code) {
  final repo = LocalClubManagementRepository(
    processed: ['M27', 'M27-B', 'M28'].contains(code)
        ? 1
        : ['M29', 'M29-B'].contains(code)
        ? 2
        : 0,
    hasMeetings: code == 'M35',
  );
  if (code == 'M36') {
    repo.group = ManagedClub({...repo.group.values, 'status': 'closed'});
  }
  if (code == 'M33') {
    repo.group = ManagedClub({
      ...repo.group.values,
      'description':
          '매주 목요일 동네 공원을 함께 걸어요\n천천히 걷고 이야기를 나누며 친해져요\n처음 오시는 이웃도 환영합니다',
    });
  }
  return ClubManagementPage(
    repository: repo,
    groupId: 'walking',
    preview: true,
    initialStage: switch (code) {
      'M25' ||
      'M25-B' ||
      'M27' ||
      'M27-B' ||
      'M29' ||
      'M29-B' => ClubManagementStage.applications,
      'M26' => ClubManagementStage.approve,
      'M28' => ClubManagementStage.reject,
      'M30' => ClubManagementStage.create,
      'M31' => ClubManagementStage.created,
      'M32' => ClubManagementStage.edit,
      'M33' => ClubManagementStage.edited,
      'M34' => ClubManagementStage.close,
      'M35' => ClubManagementStage.blocked,
      'M36' => ClubManagementStage.closed,
      _ => ClubManagementStage.manage,
    },
    processedTab: code.endsWith('-B'),
    initialNotice: switch (code) {
      'M27' => '느린걸음님의 가입을 승인했어요',
      'M29' => '들꽃님의 가입 신청을 거절했어요',
      _ => null,
    },
  );
}

class ClubManagementPreviewApp extends StatelessWidget {
  const ClubManagementPreviewApp({super.key, required this.screen});
  final String screen;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: localClubManagementPreview(screen),
  );
}
