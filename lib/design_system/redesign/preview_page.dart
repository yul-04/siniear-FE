import 'package:flutter/material.dart';
import '../design_system.dart';
import 'redesign.dart';

/// Local interactive catalogue, without server reads or writes.
class RedesignPreviewPage extends StatefulWidget {
  const RedesignPreviewPage({super.key});
  @override
  State<RedesignPreviewPage> createState() => _RedesignPreviewPageState();
}

class _RedesignPreviewPageState extends State<RedesignPreviewPage> {
  var _destination = SiniearProfileDestination.profile;
  var _color = SiniearCardColor.green;
  var _style = SiniearPersonalCardStyle.connection;
  var _public = true;
  var _favorite = false;
  var _expanded = false;
  var _title = '창립 멤버';
  final _name = TextEditingController(text: '햇살산책');
  final _intro = TextEditingController(text: '고치는 경험을 나누고,\n새로운 것을 함께 배우는 사람');
  @override
  void dispose() {
    _name.dispose();
    _intro.dispose();
    super.dispose();
  }

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              const Text(
                '신이어 · 02 페이지 컴포넌트',
                style: SiniearTypography.formRegular,
              ),
              const SizedBox(height: 8),
              const Text('새로운 나의 시작', style: SiniearTypography.formTitle),
              _section('프로필'),
              const Row(
                children: [
                  SiniearProfileAvatar(),
                  SizedBox(width: 16),
                  SiniearProfileAvatar(size: 48),
                  SizedBox(width: 16),
                  SiniearProfileAvatar(size: 48, initial: '산'),
                  SizedBox(width: 8),
                  SiniearProfileAvatar(size: 32, initial: '햇'),
                ],
              ),
              const SizedBox(height: 16),
              const SiniearProfileInfo(
                label: '나눌 수 있는 것',
                value: '기계 수리 · 공구 사용',
              ),
              const SizedBox(height: 16),
              SiniearProfileField(
                label: '명함 이름',
                controller: _name,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              SiniearProfileField(
                label: '한 줄 소개',
                controller: _intro,
                multiline: true,
              ),
              const SizedBox(height: 16),
              SiniearAIProfileEntry(
                onTap: () => _notice('AI 대화 화면 연결 전 미리보기입니다.'),
              ),
              const SizedBox(height: 16),
              SiniearCardLink(
                label: '개인 명함',
                help: '경험과 앞으로 하고 싶은 일',
                onTap: () => _notice('아래에서 개인 명함을 확인할 수 있어요.'),
              ),
              const SizedBox(height: 16),
              const SiniearProfileChatBubble(message: '어떤 일을 하셨나요'),
              const SizedBox(height: 8),
              const SiniearProfileChatBubble(
                message: '설비 관리를 했어요',
                isUser: true,
              ),
              _section('개인 명함'),
              SiniearFilterRow(
                children: [
                  for (final (style, label) in const [
                    (SiniearPersonalCardStyle.connection, '연결'),
                    (SiniearPersonalCardStyle.centered, '단정'),
                    (SiniearPersonalCardStyle.newStart, '새출발'),
                  ])
                    SiniearChoiceButton(
                      label: label,
                      selected: _style == style,
                      formTypography: true,
                      minWidth: 112,
                      onPressed: () => setState(() => _style = style),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SiniearCardColorSelector(
                selected: _color,
                onChanged: (v) => setState(() => _color = v),
              ),
              const SizedBox(height: 16),
              SiniearPersonalCardFront(
                displayName: _name.text,
                region: '서울 동작구 · 설비 관리',
                ageGroup: '60대',
                headline: '고치는 손길로\n이웃을 잇는 사람',
                style: _style,
                cardColor: _color,
              ),
              const SizedBox(height: 16),
              SiniearPersonalCardBack(
                share: '설비 관리\n30년간의 경험',
                learn: '생활용품 만들기\n이웃과 배움 나누기',
                interests: '관심사 : 목공 · 스마트폰 사진',
                centered: _style == SiniearPersonalCardStyle.centered,
                cardColor: _color,
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: SiniearVisibilityToggle(
                  isPublic: _public,
                  onChanged: (v) => setState(() => _public = v),
                ),
              ),
              _section('모임 소속 명함'),
              SiniearActivityTitleSelector(
                options: const ['창립 멤버', '프로참석러', '번개모임마스터'],
                selected: _title,
                onChanged: (v) => setState(() => _title = v),
              ),
              const SizedBox(height: 16),
              SiniearGroupCard(
                group: '우리동네 공작소',
                displayName: _name.text,
                ageGroup: '60대',
                activityTitle: _title,
                membership: '가입 1년차 · 2026.11.01 가입',
              ),
              const SizedBox(height: 16),
              const SiniearGroupCardBack(
                role: '역할 · 도구 사용 도우미',
                introduction: '만들고 고치는 경험을\n이웃과 나누고 싶어요',
              ),
              _section('받은 명함과 즐겨찾기'),
              SiniearPersonalCardFront(
                displayName: '햇살산책',
                region: '서울 동작구 · 설비 관리',
                headline: '고치는 손길로\n이웃을 잇는 사람',
                favorite: _favorite,
                onFavoriteChanged: (v) => setState(() => _favorite = v),
              ),
              _section('다음 모임'),
              const SiniearNextMeetingCard(
                category: '참가 확정 · 다음 일정',
                title: '아침 공원 산책',
                when: '11월 12일 (목) 오전 10시',
                location: '보라매공원 정문 앞 · 6명 참여',
              ),
              _section('댓글'),
              SiniearCommentEntry(
                initial: '햇',
                onTap: () => _notice('댓글 작성 화면 연결 전 미리보기입니다.'),
              ),
              const SizedBox(height: 24),
              SiniearCommentItem(
                initial: '산',
                author: '동네산책 · 작성자',
                content: '편한 신발로 오세요!\n물 한 병도 챙겨오시면 좋아요',
                time: '1시간 전',
                onReply: () => _notice('답글 작성'),
                replyCount: 1,
                repliesExpanded: _expanded,
                onToggleReplies: () => setState(() => _expanded = !_expanded),
                replies: [
                  SiniearCommentItem(
                    initial: '햇',
                    author: '햇살산책',
                    content: '알려주셔서 고마워요',
                    time: '방금 전',
                    isReply: true,
                    onReply: () => _notice('답글 작성'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SiniearCommentItem(
                initial: '햇',
                author: '햇살산책 · 나',
                content: '집 근처라서 반갑네요',
                time: '방금 전',
                onReply: () => _notice('답글 작성'),
                onAction: (v) =>
                    _notice(v == SiniearCommentAction.edit ? '수정 선택' : '삭제 선택'),
              ),
              _section('공유 화면 아이콘'),
              const Center(
                child: SiniearRedesignSvg(SiniearRedesignIcon.scanGuide),
              ),
              const SizedBox(height: 16),
              const Center(
                child: SiniearRedesignSvg(SiniearRedesignIcon.savedCheck),
              ),
              const SizedBox(height: 16),
              const Center(
                child: SiniearRedesignSvg(SiniearRedesignIcon.connection),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: SiniearProfileNavigation(
      selected: _destination,
      onSelected: (v) => setState(() => _destination = v),
    ),
  );
  Widget _section(String label) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 16),
    child: Text(label, style: SiniearTypography.formMedium),
  );
}
