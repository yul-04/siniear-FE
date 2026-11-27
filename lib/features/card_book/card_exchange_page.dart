import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'card_book_navigation.dart';
import 'card_book_repository.dart';
import 'card_exchange_repository.dart';
import 'received_card_view.dart';

class CardExchangePage extends StatefulWidget {
  const CardExchangePage({
    super.key,
    required this.token,
    required this.repository,
    required this.book,
    this.initialSaved,
    this.myCardId,
  });
  final String token;
  final String? myCardId;
  final CardExchangeRepository repository;
  final CardBookRepository book;

  /// Provided only by local Q04 previews or a confirmed save result.
  final SavedCardExchange? initialSaved;
  @override
  State<CardExchangePage> createState() => _CardExchangePageState();
}

class _CardExchangePageState extends State<CardExchangePage> {
  ReceivedCard? _card;
  SavedCardExchange? _saved;
  String? _error;
  bool _loading = false, _saving = false;
  int _request = 0;
  late String _account;
  @override
  void initState() {
    super.initState();
    _account = widget.repository.account;
    _saved = widget.initialSaved;
    _card = _saved?.item.card;
    if (_saved == null) _load();
  }

  @override
  void didUpdateWidget(covariant CardExchangePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.token != widget.token ||
        _account != widget.repository.account) {
      _account = widget.repository.account;
      _saved = null;
      _saving = false;
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request, account = widget.repository.account;
    setState(() {
      _loading = true;
      _error = null;
      _card = null;
    });
    try {
      final card = await widget.repository.preview(widget.token);
      if (!mounted ||
          request != _request ||
          account != widget.repository.account) {
        return;
      }
      setState(() => _card = card);
    } on Object catch (e) {
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : '명함을 불러오지 못했어요. 다시 시도해 주세요.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _loading || _card == null || _saved != null) return;
    final request = _request, account = widget.repository.account;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.save(
        widget.token,
        myCardId: widget.myCardId,
      );
      if (!mounted ||
          request != _request ||
          account != widget.repository.account) {
        return;
      }
      if (saved.item.card.id != _card!.id) {
        throw const ApiException('저장한 명함을 확인하지 못했어요.');
      }
      setState(() {
        _saved = saved;
        _card = saved.item.card;
      });
    } on Object catch (e) {
      if (mounted &&
          request == _request &&
          account == widget.repository.account) {
        setState(() {
          _error = e is ApiException ? e.message : '명함을 저장하지 못했어요. 다시 시도해 주세요.';
          if (e is ApiException &&
              ([403, 404, 410].contains(e.status) ||
                  (e.code ?? '').toLowerCase().contains('expired'))) {
            _card = null;
          }
        });
      }
    } finally {
      if (mounted && request == _request) setState(() => _saving = false);
    }
  }

  void _back() {
    if (_saved != null) {
      returnToCardBook(context);
    } else if (!_saving) {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _card, saved = _saved;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: !_saving,
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        onTap: _saving ? null : _back,
                        child: Text(
                          saved == null ? '‹  다시 스캔하기' : '‹  명함첩으로 돌아가기',
                          style: SiniearTypography.formRegular,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      saved == null
                          ? '명함 확인'
                          : saved.alreadySaved
                          ? '이미 저장한 명함이에요'
                          : '명함을 저장했어요',
                      style: SiniearTypography.formTitle,
                    ),
                    SizedBox(height: saved == null ? 16 : 24),
                    if (_loading)
                      const Center(child: CircularProgressIndicator()),
                    if (_error != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: SiniearTypography.formRegular,
                        ),
                      ),
                      if (card == null)
                        TextButton(
                          onPressed: _loading ? null : _load,
                          child: const Text('다시 불러오기'),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (card != null && saved == null) ...[
                      Text(
                        '${card.name}님의 명함이 맞나요?\n내용을 확인한 뒤 명함첩에 저장해요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 16),
                      ReceivedCardView(
                        card: card,
                        repository: widget.book,
                        showSubtitle: false,
                        loadPhoto: false,
                      ),
                      const SizedBox(height: 16),
                      ReceivedCardView(
                        card: card,
                        repository: widget.book,
                        back: true,
                      ),
                      const SizedBox(height: 16),
                      ColoredBox(
                        color: SiniearColors.soft,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'QR로 받은 ${card.isGroup ? '모임' : '개인'} 명함',
                            style: SiniearTypography.formMedium,
                          ),
                        ),
                      ),
                    ] else if (saved != null && card != null) ...[
                      const SizedBox(
                        height: 96,
                        child: Center(
                          child: SiniearRedesignSvg(
                            SiniearRedesignIcon.savedCheck,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        saved.alreadySaved
                            ? '${card.name}님의 명함이 명함첩에 있어요'
                            : '${card.name}님의 명함이 명함첩에 추가됐어요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 24),
                      ReceivedCardView(
                        card: card,
                        repository: widget.book,
                        showSubtitle: false,
                      ),
                      const SizedBox(height: 24),
                      ColoredBox(
                        color: SiniearColors.tint,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                saved.alreadySaved
                                    ? '다시 만난 이웃이에요'
                                    : '새로운 이웃과 이어졌어요',
                                style: SiniearTypography.formMedium,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                '명함첩에서 언제든 다시 볼 수 있어요',
                                style: SiniearTypography.formRegular,
                              ),
                            ],
                          ),
                        ),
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
                constraints: const BoxConstraints(maxWidth: 400),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: SiniearButton(
                    label: saved == null ? '명함첩에 저장' : '명함첩으로 이동',
                    formTypography: true,
                    isLoading: _saving,
                    onPressed: saved != null
                        ? () => returnToCardBook(context)
                        : card == null || _loading
                        ? null
                        : _save,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
