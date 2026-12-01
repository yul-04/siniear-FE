import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/design_system.dart';
import 'card_book_repository.dart';
import 'card_book_controller.dart';
import 'received_card_view.dart';
import 'received_card_page.dart';
import 'card_book_navigation.dart';
import 'card_qr_page.dart';

class CardBookPage extends StatefulWidget {
  const CardBookPage({
    super.key,
    required this.repository,
    this.onExchange,
    this.initialFavoritesOnly = false,
  });
  final CardBookRepository repository;
  final VoidCallback? onExchange;
  final bool initialFavoritesOnly;
  @override
  State<CardBookPage> createState() => _CardBookPageState();
}

class _CardBookPageState extends State<CardBookPage> {
  late CardBookController _book;
  late String _account;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    _account = widget.repository.account;
    _book = CardBookController(widget.repository)..addListener(_changed);
    _book.filter(widget.initialFavoritesOnly);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CardBookPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        _account != widget.repository.account) {
      _book.dispose();
      _search.clear();
      _init();
    }
  }

  @override
  void dispose() {
    _book.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(BookItem item) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/card-book/detail'),
        builder: (_) => ReceivedCardPage(
          repository: widget.repository,
          cardId: item.card.id,
        ),
      ),
    );
    if (mounted) await _book.refresh();
  }

  Future<void> _exchange() async {
    if (widget.onExchange != null) {
      widget.onExchange!();
      return;
    }
    await openCardQr(context);
    if (mounted) await _book.refresh();
  }

  Widget _tab(bool favorite) => OutlinedButton(
    onPressed: () => _book.filter(favorite),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(double.infinity, 56),
      textStyle: SiniearTypography.formRegular,
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
      side: BorderSide(
        color: favorite == _book.favoritesOnly
            ? SiniearColors.primary
            : SiniearColors.border,
      ),
      backgroundColor: favorite == _book.favoritesOnly
          ? SiniearColors.tint
          : SiniearColors.background,
    ),
    child: Text(
      favorite
          ? '즐겨찾기${_book.page == null ? '' : ' ${_book.page!.favorites}'}'
          : '전체${_book.page == null ? '' : ' ${_book.page!.total}'}',
    ),
  );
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
              onRefresh: _book.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  const Text(
                    '신이어 · 명함으로 이어진 이웃',
                    style: SiniearTypography.formRegular,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('명함첩', style: SiniearTypography.formTitle),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 112,
                        child: OutlinedButton(
                          onPressed: _exchange,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(112, 48),
                            padding: const EdgeInsets.all(8),
                            textStyle: SiniearTypography.formRegular,
                            shape: const RoundedRectangleBorder(
                              borderRadius: SiniearRadii.field,
                            ),
                          ),
                          child: const Text('명함 교환'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    style: SiniearTypography.formRegular,
                    inputFormatters: [LengthLimitingTextInputFormatter(200)],
                    textInputAction: TextInputAction.search,
                    onChanged: _book.search,
                    onSubmitted: (value) {
                      _book.keyword = value;
                      _book.refresh();
                    },
                    decoration: InputDecoration(
                      hintText: '이름, 동호회로 명함 찾기',
                      hintStyle: SiniearTypography.formRegular.copyWith(
                        color: SiniearColors.navInactive,
                      ),
                      fillColor: SiniearColors.soft,
                      contentPadding: const EdgeInsets.all(16),
                      border: const OutlineInputBorder(
                        borderRadius: SiniearRadii.field,
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: const OutlineInputBorder(
                        borderRadius: SiniearRadii.field,
                        borderSide: BorderSide.none,
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 56,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                        child: SvgPicture.asset(
                          'assets/icons/redesign/search.svg',
                          width: 24,
                          height: 24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (MediaQuery.textScalerOf(context).scale(16) > 24) ...[
                    _tab(false),
                    const SizedBox(height: 8),
                    _tab(true),
                  ] else
                    Row(
                      children: [
                        Expanded(child: _tab(false)),
                        const SizedBox(width: 16),
                        Expanded(child: _tab(true)),
                      ],
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${_book.favoritesOnly ? '즐겨찾기한 명함' : '받은 명함'}${_book.page == null ? '' : ' ${_book.favoritesOnly ? _book.page!.favorites : _book.page!.total}장'}',
                        style: SiniearTypography.formMedium,
                      ),
                      SizedBox(
                        width: 112,
                        child: Text(
                          '최근 교환순',
                          style: SiniearTypography.formRegular.copyWith(
                            color: SiniearColors.navInactive,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_book.actionError != null)
                    Text(
                      _book.actionError!,
                      style: SiniearTypography.formRegular,
                    ),
                  if (_book.error != null) ...[
                    Text(
                      _book.error!.message,
                      style: SiniearTypography.formRegular,
                    ),
                    TextButton(
                      onPressed: _book.loading
                          ? null
                          : _book.items.isEmpty
                          ? _book.refresh
                          : _book.more,
                      child: const Text('다시 불러오기'),
                    ),
                  ],
                  if (!_book.loading &&
                      _book.error == null &&
                      _book.items.isEmpty)
                    Text(
                      _book.favoritesOnly
                          ? '즐겨찾기한 명함이 없어요.'
                          : '아직 조건에 맞는 명함이 없어요.',
                      style: SiniearTypography.formRegular,
                    ),
                  for (final item in _book.items) ...[
                    ReceivedCardView(
                      key: ValueKey(item.card.id),
                      card: item.card,
                      repository: widget.repository,
                      favorite: item.favorite,
                      favoriteBusy: _book.busyFavorites.contains(item.card.id),
                      onFavorite: (value) => _book.favorite(item, value),
                      onTap: () => _open(item),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_book.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_book.cursor != null)
                    SiniearButton(
                      label: '더 보기',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed: _book.more,
                    ),
                  Text(
                    '서로 나눈 명함만 여기에 모여요',
                    style: SiniearTypography.formRegular.copyWith(
                      color: SiniearColors.navInactive,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CardBookNavigation(),
    ),
  );
}
