import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import '../profile/group_card_repository.dart'
    show formatGroupCardTitle, TitleTier;
import 'card_book_repository.dart';

class ReceivedCardView extends StatefulWidget {
  const ReceivedCardView({
    super.key,
    required this.card,
    required this.repository,
    this.back = false,
    this.favorite,
    this.favoriteBusy = false,
    this.onFavorite,
    this.onTap,
    this.showSubtitle = true,
    this.loadPhoto = true,
  });
  final ReceivedCard card;
  final CardBookRepository repository;
  final bool back, favoriteBusy;
  final bool? favorite;
  final ValueChanged<bool>? onFavorite;
  final VoidCallback? onTap;
  final bool showSubtitle;
  final bool loadPhoto;
  @override
  State<ReceivedCardView> createState() => _ReceivedCardViewState();
}

class _ReceivedCardViewState extends State<ReceivedCardView> {
  ImageProvider? _photo, _badge;
  String? _error;
  int _request = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReceivedCardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card != widget.card ||
        oldWidget.repository != widget.repository) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    if (mounted) {
      setState(() {
        _photo = null;
        _badge = null;
        _error = null;
      });
    }
    if (widget.back) return;
    try {
      final data = await Future.wait([
        widget.loadPhoto
            ? widget.repository.photo(widget.card)
            : Future.value(null),
        widget.repository.badge(widget.card),
      ]);
      if (mounted && request == _request) {
        setState(() {
          _photo = data[0] == null ? null : MemoryImage(data[0]!);
          _badge = data[1] == null ? null : MemoryImage(data[1]!);
        });
      }
    } on Object {
      if (mounted && request == _request) {
        setState(() => _error = '명함 이미지를 불러오지 못했어요.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card, settings = widget.card.settings;
    final avatar = card.text('photo_url').isNotEmpty && _photo == null
        ? const SiniearProfileAvatar(size: 48)
        : card.text('avatar_key') == 'leaf'
        ? SvgPicture.asset(
            'assets/icons/meeting_leaf.svg',
            width: 48,
            height: 48,
          )
        : null;
    final face = card.isGroup
        ? widget.back
              ? SiniearGroupCardBack(
                  role: card.text('role'),
                  introduction: card.text('group_intro'),
                )
              : SiniearGroupCard(
                  group: card.group!['name'] as String,
                  displayName: card.name,
                  membership: card.membershipLabel(koreaNow()),
                  activityTitle: formatGroupCardTitle(
                    card.text('title'),
                    card.text('title').isEmpty ||
                            card.text('title_tier').isEmpty
                        ? null
                        : TitleTier.decode(card.text('title_tier')),
                  ),
                  ageGroup: card.text('age_band').isEmpty
                      ? null
                      : card.text('age_band'),
                  badgeImage: _badge,
                  avatarImage: _photo,
                  avatar: avatar,
                  showAvatar:
                      card.fields.containsKey('avatar_key') ||
                      card.text('photo_url').isNotEmpty,
                  onTap: widget.onTap,
                )
        : widget.back
        ? SiniearPersonalCardBack(
            style: settings.style,
            cardColor: settings.color,
            job: card.text('job_title'),
            activityGoals: card.text('activity_goals'),
            interests: card.text('interests', separator: ' · '),
            hideEmptyFields: true,
            reserveJobSpace: false,
          )
        : SiniearPersonalCardFront(
            displayName: card.name,
            job: widget.showSubtitle ? card.subtitle : '',
            headline: card.text('intro'),
            style: settings.style,
            cardColor: settings.color,
            avatarImage: _photo,
            avatar: avatar,
            showAvatar:
                card.fields.containsKey('avatar_key') ||
                card.text('photo_url').isNotEmpty,
            onTap: widget.onTap,
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = constraints.maxWidth / 352;
            return Stack(
              children: [
                face,
                if (!widget.back && widget.favorite != null)
                  Positioned(
                    right: 0,
                    top: 8 * scale,
                    width: 48 * scale,
                    height: 48 * scale,
                    child: FittedBox(
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: SiniearFavoriteButton(
                          selected: widget.favorite!,
                          onChanged: widget.favoriteBusy
                              ? null
                              : widget.onFavorite,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (_error != null)
          TextButton(onPressed: _load, child: Text('$_error 다시 불러오기')),
      ],
    );
  }
}
