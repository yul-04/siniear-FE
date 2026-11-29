import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../design_system.dart';
import 'icons.dart';
import 'selection_components.dart';

enum SiniearPersonalCardStyle {
  basic('기본형'),
  pattern('패턴형'),
  gradient('그라데이션형');

  const SiniearPersonalCardStyle(this.label);
  final String label;
}

/// A print-like canvas: scale text and exported artwork together on narrow screens.
class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.children, this.onTap, this.dark = false});
  final List<Widget> children;
  final VoidCallback? onTap;
  final bool dark;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 352 / 200,
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 352,
        height: 200,
        child: MediaQuery.withNoTextScaling(
          child: Material(
            color: dark ? const Color(0xFF101113) : SiniearColors.background,
            borderRadius: SiniearRadii.field,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  ...children,
                  if (!dark)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: SiniearColors.border),
                            borderRadius: SiniearRadii.field,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _cardText(
  String text, {
  bool name = false,
  bool dark = false,
  bool muted = false,
  TextAlign align = TextAlign.start,
  int maxLines = 1,
}) => Text(
  text,
  textAlign: align,
  maxLines: maxLines,
  overflow: TextOverflow.ellipsis,
  style:
      (dark
              ? (name
                    ? SiniearTypography.gradientCardName
                    : SiniearTypography.gradientCardBody)
              : (name
                    ? SiniearTypography.cardName
                    : SiniearTypography.cardBody))
          .copyWith(
            color: dark
                ? (muted ? const Color(0xFFCCDED1) : const Color(0xFFF7FCF7))
                : SiniearColors.text,
          ),
);

Widget _avatar(ImageProvider? image, [Widget? avatar]) => ClipOval(
  child: avatar != null
      ? SizedBox(width: 48, height: 48, child: avatar)
      : image != null
      ? Image(
          image: image,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        )
      : const SizedBox.square(
          key: ValueKey('card-default-avatar'),
          dimension: 48,
          child: ColoredBox(
            color: SiniearColors.tint,
            child: Center(
              child: SiniearRedesignSvg(SiniearRedesignIcon.person),
            ),
          ),
        ),
);

class _CardGlow extends StatelessWidget {
  const _CardGlow({
    required this.color,
    required this.bottom,
    required this.back,
  });
  final Color color;
  final bool bottom;
  final bool back;
  @override
  Widget build(BuildContext context) => Positioned(
    left: bottom ? -146.67 : null,
    right: bottom ? null : -140.8,
    top: bottom ? null : -111.11,
    bottom: bottom ? -111.11 : null,
    width: bottom ? 293.34 : 281.6,
    height: 222.22,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          transform: const _EllipticalGradient(),
          colors: [
            color.withValues(
              alpha: bottom
                  ? (back ? .69804 : .85098)
                  : (back ? .78039 : .94902),
            ),
            color.withValues(
              alpha: bottom
                  ? (back ? .27843 : .34118)
                  : (back ? .39216 : .47843),
            ),
            color.withValues(alpha: 0),
          ],
          stops: [0, bottom ? .4 : .42, 1],
        ),
      ),
    ),
  );
}

class _EllipticalGradient extends GradientTransform {
  const _EllipticalGradient();
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.identity()
        ..translateByDouble(bounds.center.dx, bounds.center.dy, 0, 1)
        ..scaleByDouble(bounds.width / bounds.height, 1, 1, 1)
        ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
}

List<Widget> _background(
  SiniearPersonalCardStyle style,
  SiniearCardColor color, {
  bool back = false,
}) => switch (style) {
  SiniearPersonalCardStyle.basic => [
    Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ColoredBox(color: color.color, child: const SizedBox(height: 8)),
    ),
  ],
  SiniearPersonalCardStyle.pattern => [
    Positioned(
      left: 0,
      top: 0,
      child: SvgPicture.asset(
        'assets/cards/${color.name}-frame.svg',
        width: 352,
        height: 200,
        excludeFromSemantics: true,
      ),
    ),
  ],
  SiniearPersonalCardStyle.gradient => [
    _CardGlow(color: color.color, bottom: false, back: back),
    _CardGlow(color: color.color, bottom: true, back: back),
  ],
};

class SiniearFavoriteButton extends StatelessWidget {
  const SiniearFavoriteButton({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final bool selected;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: selected,
    child: IconButton(
      tooltip: selected ? '즐겨찾기 해제' : '즐겨찾기 추가',
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: const EdgeInsets.all(12),
      onPressed: onChanged == null ? null : () => onChanged!(!selected),
      icon: SiniearRedesignSvg(
        selected
            ? SiniearRedesignIcon.favoriteOn
            : SiniearRedesignIcon.favoriteOff,
      ),
    ),
  );
}

class SiniearPersonalCardFront extends StatelessWidget {
  const SiniearPersonalCardFront({
    super.key,
    required this.displayName,
    required this.job,
    required this.headline,
    this.ageGroup,
    this.style = SiniearPersonalCardStyle.basic,
    this.cardColor = SiniearCardColor.green,
    this.avatarImage,
    this.avatar,
    this.showAvatar = true,
    this.onTap,
    this.favorite = false,
    this.onFavoriteChanged,
  });
  final String displayName;
  final String job;
  final String headline;
  final String? ageGroup;
  final SiniearPersonalCardStyle style;
  final SiniearCardColor cardColor;
  final ImageProvider? avatarImage;
  final Widget? avatar;
  final bool showAvatar;
  final VoidCallback? onTap;
  final bool favorite;
  final ValueChanged<bool>? onFavoriteChanged;
  @override
  Widget build(BuildContext context) {
    final centered = style == SiniearPersonalCardStyle.pattern;
    final dark = style == SiniearPersonalCardStyle.gradient;
    final align = centered ? TextAlign.center : TextAlign.start;
    final left = centered ? 56.0 : 32.0;
    final width = centered ? 240.0 : 208.0;
    return _CardFrame(
      onTap: onTap,
      dark: dark,
      children: [
        ..._background(style, cardColor),
        Positioned(
          left: centered ? 63.97 : 34.11,
          top: centered ? 35.79 : 16.13,
          child: Opacity(
            opacity: centered ? .04 : (dark ? .10 : .08),
            child: SvgPicture.asset(
              'assets/cards/watermark${centered
                  ? '-pattern'
                  : dark
                  ? '-gradient'
                  : ''}.svg',
              width: centered ? 218.134 : 89.3537,
              height: centered ? 119.173 : 49.7688,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Positioned(
          left: left,
          top: 72,
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _cardText(displayName, name: true, dark: dark, align: align),
              SizedBox(
                height: 8,
                child: Center(
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: centered
                        ? SiniearColors.border
                        : dark
                        ? Colors.white.withValues(alpha: .28)
                        : cardColor.color,
                  ),
                ),
              ),
              if (ageGroup != null && ageGroup!.isNotEmpty)
                _cardText(ageGroup!, dark: dark, muted: true, align: align),
              if (job.isNotEmpty)
                _cardText(job, dark: dark, muted: true, align: align),
            ],
          ),
        ),
        Positioned(
          left: left,
          top: 148,
          width: centered ? 240 : 232,
          child: _cardText(headline, dark: dark, align: align, maxLines: 2),
        ),
        if (showAvatar)
          Positioned(
            left: centered ? 272 : 264,
            top: 112,
            child: _avatar(avatarImage, avatar),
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
    );
  }
}

class SiniearPersonalCardBack extends StatelessWidget {
  const SiniearPersonalCardBack({
    super.key,
    required this.job,
    required this.activityGoals,
    required this.interests,
    this.style = SiniearPersonalCardStyle.basic,
    this.cardColor = SiniearCardColor.green,
    this.hideEmptyFields = false,
    this.reserveJobSpace = true,
  });
  final String job;
  final String activityGoals;
  final String interests;
  final SiniearPersonalCardStyle style;
  final SiniearCardColor cardColor;
  final bool hideEmptyFields;
  final bool reserveJobSpace;
  @override
  Widget build(BuildContext context) {
    final centered = style == SiniearPersonalCardStyle.pattern;
    final dark = style == SiniearPersonalCardStyle.gradient;
    final left = centered ? 48.0 : 32.0;
    final valueWidth = centered ? 168.0 : 200.0;
    Widget row(String label, String value, {int lines = 1}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: _cardText(
            label,
            dark: dark,
            muted: dark,
            align: centered ? TextAlign.center : TextAlign.start,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: valueWidth,
          child: _cardText(
            value,
            dark: dark,
            align: centered ? TextAlign.center : TextAlign.start,
            maxLines: lines,
          ),
        ),
      ],
    );
    return _CardFrame(
      dark: dark,
      children: [
        ..._background(style, cardColor, back: true),
        Positioned(
          left: left,
          top: 88,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!hideEmptyFields || job.isNotEmpty)
                row('직무', job)
              else if (reserveJobSpace)
                const SizedBox(height: 20),
              if (!hideEmptyFields || job.isNotEmpty || reserveJobSpace)
                const SizedBox(height: 8),
              if (!hideEmptyFields || activityGoals.isNotEmpty)
                row('앞으로의 활동', activityGoals, lines: 2),
            ],
          ),
        ),
        if (!hideEmptyFields || interests.isNotEmpty)
          Positioned(left: left, top: 164, child: row('관심사', interests)),
      ],
    );
  }
}

const _groupGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    SiniearColors.primaryGradient,
    Color(0xFFD9EFD8),
    Colors.white,
    Colors.white,
  ],
  stops: [0, .28, .6, 1],
);

Widget _registeredGroupBadge(Widget child) => Container(
  width: 56,
  height: 56,
  clipBehavior: Clip.antiAlias,
  decoration: const BoxDecoration(
    color: SiniearColors.background,
    borderRadius: SiniearRadii.field,
  ),
  foregroundDecoration: BoxDecoration(
    borderRadius: SiniearRadii.field,
    border: Border.all(color: SiniearColors.tint, width: 2),
  ),
  child: child,
);

class SiniearGroupCard extends StatelessWidget {
  const SiniearGroupCard({
    super.key,
    required this.group,
    required this.displayName,
    required this.membership,
    this.activityTitle = '회원',
    this.activityTier,
    this.badgeImage,
    this.badge,
    this.defaultBadge,
    this.avatarImage,
    this.avatar,
    this.showAvatar = true,
    this.onTap,
  });
  final String group;
  final String displayName;
  final String membership;
  final String activityTitle;
  final String? activityTier;
  final ImageProvider? badgeImage;
  final Widget? badge;
  final Widget? defaultBadge;
  final ImageProvider? avatarImage;
  final Widget? avatar;
  final bool showAvatar;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _CardFrame(
    onTap: onTap,
    children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: _groupGradient),
        ),
      ),
      Positioned(
        left: 16,
        top: 24,
        child: badge != null
            ? _registeredGroupBadge(badge!)
            : (badgeImage == null
                  ? defaultBadge ??
                        const SiniearRedesignSvg(SiniearRedesignIcon.clubBadge)
                  : _registeredGroupBadge(
                      Image(
                        image: badgeImage!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    )),
      ),
      Positioned(
        left: 88,
        top: 44,
        width: 240,
        child: _cardText(group, name: true),
      ),
      Positioned(
        left: 32,
        top: 112,
        width: 232,
        child: _cardText(displayName, name: true),
      ),
      if (activityTitle.isNotEmpty)
        Positioned(
          left: 32,
          top: 134,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 184),
            child: SiniearCardTitleBadge(
              title: activityTitle,
              tier: activityTier,
            ),
          ),
        ),
      if (showAvatar)
        Positioned(left: 280, top: 112, child: _avatar(avatarImage, avatar)),
      Positioned(left: 32, top: 164, width: 288, child: _cardText(membership)),
    ],
  );
}

/// Grade artwork and label are separate from the earned title on the card.
class SiniearCardTitleBadge extends StatelessWidget {
  const SiniearCardTitleBadge({super.key, required this.title, this.tier});
  final String title;
  final String? tier;
  @override
  Widget build(BuildContext context) {
    final grade = switch (tier) {
      'silver' => (SiniearRedesignIcon.titleSilver, '실버'),
      'gold' => (SiniearRedesignIcon.titleGold, '골드'),
      'diamond' => (SiniearRedesignIcon.titleDiamond, '다이아'),
      _ => null,
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: SiniearColors.tint,
        borderRadius: SiniearRadii.control,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: _cardText(title)),
          if (grade != null) ...[
            const SizedBox(width: 8),
            SiniearRedesignSvg(grade.$1),
            const SizedBox(width: 8),
            Text(
              grade.$2,
              style: SiniearTypography.cardBody.copyWith(
                color: SiniearColors.navInactive,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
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
    children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: _groupGradient.colors,
              stops: _groupGradient.stops,
            ),
          ),
        ),
      ),
      Positioned(
        left: 32,
        top: 104,
        width: 288,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (role.isNotEmpty) _cardText(role),
            if (role.isNotEmpty && introduction.isNotEmpty)
              const SizedBox(height: 8),
            if (introduction.isNotEmpty) _cardText(introduction, maxLines: 2),
          ],
        ),
      ),
    ],
  );
}
