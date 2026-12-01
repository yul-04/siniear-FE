import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../profile/personal_card_repository.dart';
import '../profile/group_card_repository.dart';
import 'share_card_selection_page.dart';
import 'card_book_navigation.dart';
import 'card_book_repository.dart';
import 'card_exchange_repository.dart';

/// QR contains only a server-issued exchange token, never a login token.
String cardQrData(String token) {
  if (exchangeToken(token) == null) {
    throw const ApiException('교환 토큰을 확인해 주세요.');
  }
  return token;
}

Future<void> openCardQr(BuildContext context, {String? cardId}) async {
  final routes = context.findAncestorWidgetOfExactType<MaterialApp>()?.routes;
  if (routes?.containsKey('/card-exchange') ?? false) {
    await Navigator.pushNamed(context, '/card-exchange', arguments: cardId);
  } else {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('명함 교환 화면을 열 수 없어요.')));
  }
}

class CardQrPage extends StatefulWidget {
  const CardQrPage({
    super.key,
    required this.personalCards,
    required this.groupCards,
    this.initialCardId,
    this.onScan,
    this.exchanges,
  });
  final PersonalCardRepository personalCards;
  final GroupCardRepository groupCards;
  final String? initialCardId;
  final VoidCallback? onScan;
  final CardExchangeRepository? exchanges;
  @override
  State<CardQrPage> createState() => _CardQrPageState();
}

class _CardQrPageState extends State<CardQrPage> {
  ShareCardChoice? _selected;
  bool _loading = true;
  String? _error, _mediaError;
  Uint8List? _badge;
  int _request = 0, _mediaRequest = 0;
  int _offerRequest = 0;
  CardExchangeOffer? _offer;
  String? _offerError;
  bool _issuing = false;
  Timer? _expiryTimer;
  String? _offerAccount;
  late String _account;
  late final _localOffers = LocalCardExchangeRepository(
    book: LocalCardBookRepository(),
    cards: [],
  );
  CardExchangeRepository get _exchange => widget.exchanges ?? _localOffers;

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  Future<void> _issue(ShareCardChoice choice) async {
    final request = ++_offerRequest, account = _exchange.account;
    _expiryTimer?.cancel();
    setState(() {
      _offer = null;
      _offerError = null;
      _issuing = true;
    });
    try {
      final offer = await _exchange.offer(choice.id);
      if (!mounted ||
          request != _offerRequest ||
          account != _exchange.account) {
        return;
      }
      if (offer.expired) throw const ApiException('교환 QR이 만료됐어요. 새로 만들어 주세요.');
      setState(() {
        _offer = offer;
        _offerAccount = account;
      });
      _expiryTimer = Timer(
        offer.expiresAt.difference(DateTime.now().toUtc()),
        () {
          if (mounted && request == _offerRequest) {
            setState(() {
              _offer = null;
              _offerError = '교환 QR이 만료됐어요. 새로 만들어 주세요.';
            });
          }
        },
      );
    } on Object catch (e) {
      if (mounted && request == _offerRequest) {
        setState(
          () =>
              _offerError = e is ApiException ? e.message : '교환 QR을 만들지 못했어요.',
        );
      }
    } finally {
      if (mounted && request == _offerRequest) setState(() => _issuing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _account = _exchange.account;
    _load();
  }

  @override
  void didUpdateWidget(covariant CardQrPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.personalCards != widget.personalCards ||
        oldWidget.groupCards != widget.groupCards ||
        oldWidget.initialCardId != widget.initialCardId ||
        oldWidget.exchanges != widget.exchanges ||
        _account != _exchange.account) {
      _account = _exchange.account;
      _selected = null;
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    _offerRequest++;
    _expiryTimer?.cancel();
    _mediaRequest++;
    final wanted = _selected?.id ?? widget.initialCardId;
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
      _badge = null;
      _mediaError = null;
      _offer = null;
    });
    try {
      final choices = await ShareCardChoice.load(
        widget.personalCards,
        widget.groupCards,
      );
      if (!mounted || request != _request) return;
      final matches = choices.where((c) => c.id == wanted);
      if (wanted != null && matches.isEmpty) {
        throw const ApiException('선택한 명함을 공유할 수 없어요. 명함 정보를 확인해 주세요.');
      }
      setState(() {
        _loading = false;
      });
      if (choices.isNotEmpty) {
        await _select(matches.isEmpty ? choices.first : matches.first);
      }
    } on Object catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = e is ApiException ? e.message : '명함을 불러오지 못했어요.';
        });
      }
    }
  }

  Future<void> _select(ShareCardChoice choice, {bool renew = true}) async {
    final request = ++_mediaRequest;
    setState(() {
      _selected = choice;
      _badge = null;
      _mediaError = null;
    });
    if (renew) unawaited(_issue(choice));
    final group = choice.group;
    if (group == null || !group.hasBadge || group.badgeAsset != null) return;
    try {
      final bytes = await widget.groupCards.badge(group);
      if (bytes == null) throw const ApiException('배지를 불러오지 못했어요.');
      if (mounted && request == _mediaRequest) setState(() => _badge = bytes);
    } on Object {
      if (mounted && request == _mediaRequest) {
        setState(() => _mediaError = '동호회 배지를 불러오지 못했어요. 다시 불러오기');
      }
    }
  }

  Future<void> _choose() async {
    final account = _exchange.account;
    final choice = await Navigator.push<ShareCardChoice>(
      context,
      MaterialPageRoute<ShareCardChoice>(
        settings: const RouteSettings(name: '/card-choice'),
        builder: (_) => ShareCardSelectionPage(
          personalCards: widget.personalCards,
          groupCards: widget.groupCards,
          selectedCardId: _selected?.id,
          account: () => _exchange.account,
        ),
      ),
    );
    if (!mounted || choice == null || account != _exchange.account) return;
    final renew =
        choice.id != _selected?.id || _offer == null || _offer!.expired;
    await _select(choice, renew: renew);
  }

  void _scan() {
    if (widget.onScan != null) {
      widget.onScan!();
    } else if (context
            .findAncestorWidgetOfExactType<MaterialApp>()
            ?.routes
            ?.containsKey('/card-scan') ??
        false) {
      Navigator.pushNamed(
        context,
        '/card-scan',
        arguments: CardScanArguments(myCardId: _selected?.id),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR 스캔은 다음 화면에서 지원할 예정이에요.')),
      );
    }
  }

  Widget _tab(String label, {bool selected = false}) => OutlinedButton(
    onPressed: selected ? () {} : _scan,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(double.infinity, 56),
      padding: const EdgeInsets.all(8),
      textStyle: SiniearTypography.formRegular,
      backgroundColor: selected ? SiniearColors.tint : SiniearColors.background,
      side: BorderSide(
        color: selected ? SiniearColors.primary : SiniearColors.border,
      ),
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _avatar(ShareCardChoice choice) {
    if (choice.personal != null) return const SiniearProfileAvatar();
    final group = choice.group!;
    return SizedBox.square(
      dimension: 64,
      child: Center(
        child: group.badgeAsset != null
            ? Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: SiniearColors.tint,
                  border: Border.all(color: SiniearColors.primary),
                  borderRadius: SiniearRadii.field,
                ),
                child: SvgPicture.asset(
                  group.badgeAsset!,
                  width: 48,
                  height: 48,
                ),
              )
            : _badge != null
            ? ClipRRect(
                borderRadius: SiniearRadii.field,
                child: Image.memory(
                  _badge!,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
              )
            : SvgPicture.asset(
                'assets/cards/qr-group-badge-default.svg',
                width: 48,
                height: 48,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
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
                      child: InkWell(
                        onTap: () => returnToCardBook(context),
                        child: const Text(
                          '‹  명함첩으로 돌아가기',
                          style: SiniearTypography.formRegular,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('명함 교환', style: SiniearTypography.formTitle),
                    const SizedBox(height: 16),
                    if (MediaQuery.textScalerOf(context).scale(16) > 24) ...[
                      _tab('내 QR 보여주기', selected: true),
                      const SizedBox(height: 8),
                      _tab('QR 스캔하기'),
                    ] else
                      Row(
                        children: [
                          Expanded(child: _tab('내 QR 보여주기', selected: true)),
                          const SizedBox(width: 16),
                          Expanded(child: _tab('QR 스캔하기')),
                        ],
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
                    ] else if (selected == null) ...[
                      const Text(
                        '공유할 명함이 아직 없어요. 먼저 명함을 만들어 주세요.',
                        style: SiniearTypography.formRegular,
                      ),
                      TextButton(
                        onPressed: () async {
                          await Navigator.pushNamed(context, '/personal-card');
                          if (mounted) await _load();
                        },
                        child: const Text('내 명함 만들기'),
                      ),
                    ] else ...[
                      OutlinedButton(
                        onPressed: _choose,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 56),
                          textStyle: SiniearTypography.formRegular,
                          padding: const EdgeInsets.all(8),
                          shape: const RoundedRectangleBorder(
                            borderRadius: SiniearRadii.field,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                selected.label,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_drop_down, size: 16),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SiniearSurface(
                        minHeight: 96,
                        child: Row(
                          children: [
                            _avatar(selected),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selected.name,
                                    style: SiniearTypography.formMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    selected.subtitle,
                                    style: SiniearTypography.formRegular,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_mediaError != null)
                        TextButton(
                          onPressed: () => _select(selected),
                          child: Text(_mediaError!),
                        ),
                      const SizedBox(height: 16),
                      SiniearSurface(
                        child: Column(
                          children: [
                            if (_issuing)
                              const SizedBox(
                                height: 256,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else if (_offer == null ||
                                _offer!.expired ||
                                _offerAccount != _exchange.account)
                              SizedBox(
                                height: 256,
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _offerError ?? '교환 QR이 만료됐어요.',
                                        style: SiniearTypography.formRegular,
                                      ),
                                      TextButton(
                                        onPressed: () => _issue(selected),
                                        child: const Text('QR 새로 만들기'),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              LayoutBuilder(
                                builder: (context, constraints) => QrImageView(
                                  key: ValueKey(selected.id),
                                  data: cardQrData(_offer!.token),
                                  size: constraints.maxWidth < 256
                                      ? constraints.maxWidth
                                      : 256,
                                  padding: const EdgeInsets.all(24),
                                  backgroundColor: Colors.white,
                                  semanticsLabel: '${selected.name} 교환 QR',
                                  errorStateBuilder: (_, _) => const Text(
                                    'QR을 만들지 못했어요. 교환 QR을 새로 만들어 주세요.',
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '공개한 명함 정보만 공유돼요',
                                style: SiniearTypography.formRegular,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '상대방 카메라로 QR을 스캔하면\n내 명함을 확인하고 저장할 수 있어요',
                        style: SiniearTypography.formRegular,
                      ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: SiniearButton(
                  label: 'QR 스캔하기',
                  formTypography: true,
                  onPressed: _scan,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
