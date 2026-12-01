import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import '../profile/personal_card_repository.dart';
import '../profile/group_card_repository.dart';

class ShareCardChoice {
  const ShareCardChoice({this.personal, this.group});
  final PersonalCard? personal;
  final GroupCardData? group;
  String get id => personal?.id ?? group!.id;
  String get name => personal?.name ?? group!.groupName;
  String get label => '${personal != null ? '개인' : '모임'} 명함 · $name';
  String get subtitle => personal != null
      ? PersonalCardContent.saved(personal!).text('job_title')
      : '회원 · ${group!.membershipLabel(koreaNow()).split(' · ').first}';
  String get selectionTitle => personal != null ? '개인 명함' : name;
  String get selectionHelp =>
      personal != null ? '$name · 나의 두 번째 명함' : '모임 명함 · $subtitle';

  static Future<List<ShareCardChoice>> load(
    PersonalCardRepository personalCards,
    GroupCardRepository groupCards,
  ) async {
    final result = await Future.wait<Object?>([
      personalCards.load(),
      groupCards.load(),
    ]);
    return [
      if (result[0] != null)
        ShareCardChoice(personal: result[0] as PersonalCard),
      for (final group in result[1] as List<GroupCardData>)
        ShareCardChoice(group: group),
    ];
  }
}

class ShareCardSelectionPage extends StatefulWidget {
  const ShareCardSelectionPage({
    super.key,
    required this.personalCards,
    required this.groupCards,
    this.selectedCardId,
    this.account,
    this.onSelected,
    this.onCancel,
  });
  final PersonalCardRepository personalCards;
  final GroupCardRepository groupCards;
  final String? selectedCardId;
  final String Function()? account;
  final ValueChanged<ShareCardChoice>? onSelected;
  final VoidCallback? onCancel;
  @override
  State<ShareCardSelectionPage> createState() => _ShareCardSelectionPageState();
}

class _ShareCardSelectionPageState extends State<ShareCardSelectionPage> {
  List<ShareCardChoice> _choices = [];
  String? _error;
  bool _loading = true;
  bool _leaving = false;
  int _request = 0;
  late String _account;
  String get _currentAccount => widget.account?.call() ?? 'local';
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ShareCardSelectionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.personalCards != widget.personalCards ||
        oldWidget.groupCards != widget.groupCards ||
        _account != _currentAccount) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    _account = _currentAccount;
    setState(() {
      _loading = true;
      _choices = [];
      _error = null;
    });
    try {
      final choices = await ShareCardChoice.load(
        widget.personalCards,
        widget.groupCards,
      );
      if (!mounted || request != _request) return;
      if (_account != _currentAccount) {
        throw const ApiException('계정이 변경됐어요. 명함을 다시 불러와 주세요.');
      }
      setState(() => _choices = choices);
    } on Object catch (e) {
      if (mounted && request == _request) {
        setState(
          () => _error = e is ApiException ? e.message : '공유할 명함을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _cancel() {
    if (_leaving) return;
    _leaving = true;
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.pop(context);
    }
  }

  void _select(ShareCardChoice choice) {
    if (_leaving || _loading) return;
    if (_account != _currentAccount) {
      _load();
      return;
    }
    _leaving = true;
    if (widget.onSelected != null) {
      widget.onSelected!(choice);
    } else {
      Navigator.pop(context, choice);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: _cancel,
                      child: const Text(
                        '‹  명함 교환으로 돌아가기',
                        style: SiniearTypography.formRegular,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('공유할 명함 선택', style: SiniearTypography.formTitle),
                  const SizedBox(height: 16),
                  const Text(
                    '이번에 공유할 명함을 골라주세요\n명함마다 보여주는 정보와 QR이 달라요',
                    style: SiniearTypography.formRegular,
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_error != null) ...[
                    Text(_error!, style: SiniearTypography.formRegular),
                    TextButton(onPressed: _load, child: const Text('다시 불러오기')),
                  ] else if (_choices.isEmpty)
                    const Text(
                      '공유할 명함이 아직 없어요. 먼저 내 명함을 만들어 주세요.',
                      style: SiniearTypography.formRegular,
                    )
                  else
                    for (final choice in _choices) ...[
                      Semantics(
                        selected: choice.id == widget.selectedCardId,
                        child: SiniearCardLink(
                          label: choice.selectionTitle,
                          help: choice.selectionHelp,
                          onTap: () => _select(choice),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SiniearButton(
                label: '선택 취소',
                formTypography: true,
                onPressed: _cancel,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
