import 'package:flutter/material.dart';
import '../design_system.dart';
import 'icons.dart';
import 'profile_components.dart';
import 'selection_components.dart';

enum SiniearPersonalCardStyle { connection, centered, newStart }

/// Figma's two elliptical radial gradients, kept behind dynamic card content.
class _CardGlow extends StatelessWidget {
  const _CardGlow({
    required this.color,
    required this.opacity,
    required this.middleOpacity,
    required this.stop,
  });
  final Color color;
  final double opacity;
  final double middleOpacity;
  final double stop;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.fill,
    child: SizedBox.square(
      dimension: 222.222,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: middleOpacity),
              color.withValues(alpha: 0),
            ],
            stops: [0, stop, 1],
          ),
        ),
      ),
    ),
  );
}

class SiniearFavoriteButton extends StatelessWidget {
  const SiniearFavoriteButton({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final bool selected;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: selected,
    child: IconButton(
      tooltip: selected ? '즐겨찾기 해제' : '즐겨찾기 추가',
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: const EdgeInsets.all(12),
      onPressed: () => onChanged(!selected),
      icon: SiniearRedesignSvg(
        selected
            ? SiniearRedesignIcon.favoriteOn
            : SiniearRedesignIcon.favoriteOff,
      ),
    ),
  );
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.child,
    this.color = SiniearColors.background,
    this.gradient,
    this.stripe,
    this.onTap,
    this.bordered = true,
  });
  final Widget child;
  final Color color;
  final Gradient? gradient;
  final Color? stripe;
  final VoidCallback? onTap;
  final bool bordered;
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: SiniearRadii.field,
    clipBehavior: Clip.antiAlias,
    child: Ink(
      decoration: BoxDecoration(
        gradient: gradient,
        border: bordered ? Border.all(color: SiniearColors.border) : null,
        borderRadius: SiniearRadii.field,
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 200),
          child: Stack(
            children: [
              child,
              if (stripe != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SizedBox(height: 8, child: ColoredBox(color: stripe!)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SiniearPersonalCardFront extends StatelessWidget {
  const SiniearPersonalCardFront({
    super.key,
    required this.displayName,
    required this.region,
    required this.headline,
    this.ageGroup,
    this.style = SiniearPersonalCardStyle.connection,
    this.cardColor = SiniearCardColor.green,
    this.avatarImage,
    this.onTap,
    this.favorite = false,
    this.onFavoriteChanged,
  });
  final String displayName;
  final String region;
  final String headline;
  final String? ageGroup;
  final SiniearPersonalCardStyle style;
  final SiniearCardColor cardColor;
  final ImageProvider? avatarImage;
  final VoidCallback? onTap;
  final bool favorite;
  final ValueChanged<bool>? onFavoriteChanged;

  @override
  Widget build(BuildContext context) {
    final centered = style == SiniearPersonalCardStyle.centered;
    final dark = style == SiniearPersonalCardStyle.newStart;
    final foreground = dark ? const Color(0xFFF7FCF7) : SiniearColors.text;
    final regular = SiniearTypography.formRegular.copyWith(color: foreground);
    final detailStyle = regular.copyWith(
      color: dark ? const Color(0xFFCCDED1) : SiniearColors.text,
    );
    final align = centered ? TextAlign.center : TextAlign.start;
    return _CardFrame(
      onTap: onTap,
      color: dark ? const Color(0xFF101113) : SiniearColors.background,
      bordered: !dark,
      stripe: style == SiniearPersonalCardStyle.connection
          ? cardColor.color
          : null,
      child: Stack(
        children: [
          if (dark) ...[
            Positioned(
              right: -140.8,
              top: -111.111,
              width: 281.6,
              height: 222.222,
              child: _CardGlow(
                color: cardColor.color,
                opacity: .94902,
                middleOpacity: .47843,
                stop: .42,
              ),
            ),
            Positioned(
              left: -146.67,
              bottom: -111.111,
              width: 293.34,
              height: 222.222,
              child: _CardGlow(
                color: cardColor.color,
                opacity: .85098,
                middleOpacity: .34118,
                stop: .4,
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '신이어  新이어',
                  textAlign: align,
                  style: regular.copyWith(
                    color: dark ? const Color(0xFFC7F5C9) : cardColor.color,
                  ),
                ),
                if (centered) const SizedBox(height: 8),
                Padding(
                  padding: EdgeInsets.only(right: centered ? 0 : 80),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        displayName,
                        textAlign: align,
                        style: SiniearTypography.formTitle.copyWith(
                          color: foreground,
                        ),
                      ),
                      if (ageGroup != null)
                        Text(ageGroup!, textAlign: align, style: detailStyle),
                      Text(region, textAlign: align, style: detailStyle),
                    ],
                  ),
                ),
                SizedBox(
                  height: ageGroup == null
                      ? 32
                      : centered
                      ? 0
                      : 8,
                ),
                Text(headline, textAlign: align, style: regular),
              ],
            ),
          ),
          Positioned(
            right: 24,
            top: centered ? 8 : 56,
            child: SiniearProfileAvatar(size: 48, image: avatarImage),
          ),
          if (onFavoriteChanged != null)
            Positioned(
              right: 0,
              top: 8,
              child: SiniearFavoriteButton(
                selected: favorite,
                onChanged: onFavoriteChanged!,
              ),
            ),
        ],
      ),
    );
  }
}

class SiniearPersonalCardBack extends StatelessWidget {
  const SiniearPersonalCardBack({
    super.key,
    required this.share,
    required this.learn,
    required this.interests,
    this.centered = false,
    this.cardColor = SiniearCardColor.green,
  });
  final String share;
  final String learn;
  final String interests;
  final bool centered;
  final SiniearCardColor cardColor;
  @override
  Widget build(BuildContext context) => _CardFrame(
    stripe: centered ? null : cardColor.color,
    child: Padding(
      padding: EdgeInsets.fromLTRB(24, centered ? 8 : 16, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (centered)
            Text(
              '신이어',
              textAlign: TextAlign.center,
              style: SiniearTypography.formRegular.copyWith(
                color: cardColor.color,
              ),
            ),
          if (centered)
            const Text(
              '경험과 다음 시작',
              textAlign: TextAlign.center,
              style: SiniearTypography.formMedium,
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Text('경험과 다음 시작', style: SiniearTypography.formMedium),
                ),
                Text(
                  '신이어',
                  style: SiniearTypography.formRegular.copyWith(
                    color: cardColor.color,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            thickness: 1,
            color: centered ? SiniearColors.border : cardColor.color,
          ),
          SizedBox(height: centered ? 8 : 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _cardInfo('직무', share)),
              const SizedBox(width: 16),
              Expanded(child: _cardInfo('앞으로의 활동', learn)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            interests,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: SiniearTypography.formRegular,
          ),
        ],
      ),
    ),
  );
  Widget _cardInfo(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: SiniearTypography.formRegular,
      ),
      const SizedBox(height: 8),
      Text(
        value,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: SiniearTypography.formRegular,
      ),
    ],
  );
}

class SiniearGroupCard extends StatelessWidget {
  const SiniearGroupCard({
    super.key,
    required this.group,
    required this.displayName,
    required this.membership,
    this.ageGroup,
    this.activityTitle = '회원',
    this.badgeImage,
    this.avatarImage,
    this.onTap,
  });
  final String group;
  final String displayName;
  final String membership;
  final String? ageGroup;
  final String activityTitle;
  final ImageProvider? badgeImage;
  final ImageProvider? avatarImage;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _CardFrame(
    onTap: onTap,
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        SiniearColors.primaryGradient,
        Color(0xFFD9EFD8),
        Colors.white,
        Colors.white,
      ],
      stops: [0, .28, .6, 1],
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              badgeImage == null
                  ? const SiniearRedesignSvg(SiniearRedesignIcon.clubBadge)
                  : ClipRRect(
                      borderRadius: SiniearRadii.field,
                      child: Image(
                        image: badgeImage!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
              const SizedBox(width: 16),
              Expanded(child: Text(group, style: SiniearTypography.formMedium)),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: SiniearTypography.formTitle),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (ageGroup != null)
                            Text(
                              ageGroup!,
                              style: SiniearTypography.formRegular,
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: const BoxDecoration(
                              color: SiniearColors.tint,
                              borderRadius: SiniearRadii.control,
                            ),
                            child: Text(
                              activityTitle,
                              style: SiniearTypography.formRegular,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SiniearProfileAvatar(size: 48, image: avatarImage),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(membership, style: SiniearTypography.formRegular),
          ),
        ],
      ),
    ),
  );
}

class SiniearGroupCardBack extends StatelessWidget {
  const SiniearGroupCardBack({
    super.key,
    required this.role,
    required this.introduction,
  });
  final String role;
  final String introduction;
  @override
  Widget build(BuildContext context) => _CardFrame(
    gradient: const LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        SiniearColors.primaryGradient,
        Color(0xFFD9EFD8),
        Colors.white,
        Colors.white,
      ],
      stops: [0, .28, .6, 1],
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                const Expanded(
                  child: Text('모임에서의 나', style: SiniearTypography.formMedium),
                ),
                Text(
                  '신이어',
                  style: SiniearTypography.formRegular.copyWith(
                    color: SiniearColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(role, style: SiniearTypography.formRegular),
          const SizedBox(height: 8),
          const Text('한 줄 소개 (선택)', style: SiniearTypography.formRegular),
          const SizedBox(height: 8),
          Text(introduction, style: SiniearTypography.formRegular),
        ],
      ),
    ),
  );
}
