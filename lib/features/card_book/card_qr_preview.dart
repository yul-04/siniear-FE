import '../profile/group_card_repository.dart';

/// Q01's uploaded badge illustration, isolated from older screen previews.
LocalGroupCardRepository qrPreviewGroups() => LocalGroupCardRepository(
  cards: [
    for (final card in LocalGroupCardRepository.preview().cards)
      GroupCardData(
        card.values,
        badgeAsset: card.hasBadge
            ? 'assets/cards/group-badge-preview-48.svg'
            : null,
      ),
  ],
);
