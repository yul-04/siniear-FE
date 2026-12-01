import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'card_book_repository.dart';
import 'received_card_view.dart';
import 'card_book_navigation.dart';

class ReceivedCardPage extends StatefulWidget {
  const ReceivedCardPage({
    super.key,
    required this.repository,
    required this.cardId,
  });
  final CardBookRepository repository;
  final String cardId;
  @override
  State<ReceivedCardPage> createState() => _ReceivedCardPageState();
}

class _ReceivedCardPageState extends State<ReceivedCardPage> {
  BookItem? _item;
  bool _loading = true, _saving = false;
  String? _error, _favoriteError;
  int _request = 0;
  String? _account;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReceivedCardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.cardId != widget.cardId ||
        _account != widget.repository.account) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request, account = widget.repository.account;
    _account = account;
    setState(() {
      _loading = true;
      _item = null;
      _error = null;
    });
    try {
      final item = await widget.repository.read(widget.cardId);
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(() => _item = item);
      }
    } on Object catch (e) {
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(
          () => _error = e is ApiException && [403, 404].contains(e.status)
              ? '더 이상 열람할 수 없는 명함이에요.'
              : e is ApiException
              ? e.message
              : '받은 명함을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _favorite() async {
    if (_saving || _item == null) return;
    final item = _item!,
        account = widget.repository.account,
        request = _request;
    setState(() {
      _saving = true;
      _favoriteError = null;
    });
    try {
      final value = await widget.repository.favorite(
        item.card.id,
        !item.favorite,
      );
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(() => _item = item.withFavorite(value));
      }
    } on Object catch (e) {
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(() {
          if (e is ApiException && [403, 404].contains(e.status)) {
            _item = null;
            _error = '더 이상 열람할 수 없는 명함이에요.';
          } else {
            _favoriteError = e is ApiException ? e.message : '즐겨찾기를 저장하지 못했어요.';
          }
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return AnnotatedRegion<SystemUiOverlayStyle>(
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
                      child: TextButton(
                        onPressed: () => returnToCardBook(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: SiniearColors.text,
                          textStyle: SiniearTypography.formRegular,
                        ),
                        child: const Text('‹  명함첩으로 돌아가기'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item == null ? '받은 명함 상세' : '${item.card.name}의 명함',
                      style: SiniearTypography.formTitle,
                    ),
                    const SizedBox(height: 16),
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (_error != null) ...[
                      Text(_error!, style: SiniearTypography.formRegular),
                      TextButton(
                        onPressed: _load,
                        child: const Text('다시 불러오기'),
                      ),
                    ] else if (item != null) ...[
                      const Text(
                        '상대가 공개한 명함 정보예요\n경험과 관심사로 대화를 시작해보세요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 16),
                      ReceivedCardView(
                        card: item.card,
                        repository: widget.repository,
                      ),
                      const SizedBox(height: 16),
                      ReceivedCardView(
                        card: item.card,
                        repository: widget.repository,
                        back: true,
                      ),
                      const SizedBox(height: 16),
                      SiniearSurface(
                        color: SiniearColors.soft,
                        bordered: false,
                        minHeight: 96,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              item.context,
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.dateLabel,
                              style: SiniearTypography.formRegular.copyWith(
                                color: SiniearColors.navInactive,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _saving ? null : _favorite,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 56),
                          backgroundColor: item.favorite
                              ? SiniearColors.tint
                              : SiniearColors.background,
                          textStyle: SiniearTypography.formRegular,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SiniearRedesignSvg(
                              item.favorite
                                  ? SiniearRedesignIcon.favoriteOn
                                  : SiniearRedesignIcon.favoriteOff,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                item.favorite ? '즐겨찾기 해제' : '즐겨찾기 추가',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_favoriteError != null)
                        Text(
                          _favoriteError!,
                          style: SiniearTypography.formRegular,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: const CardBookNavigation(detail: true),
      ),
    );
  }
}
