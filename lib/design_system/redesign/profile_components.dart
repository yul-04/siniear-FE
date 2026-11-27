import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design_system.dart';
import 'icons.dart';

/// Shared bordered/tinted container; dimensions grow with text accessibility.
class SiniearSurface extends StatelessWidget {
  const SiniearSurface({
    super.key,
    required this.child,
    this.onTap,
    this.color = SiniearColors.background,
    this.bordered = true,
    this.padding = const EdgeInsets.all(16),
    this.minHeight = 0,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final bool bordered;
  final EdgeInsetsGeometry padding;
  final double minHeight;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: SiniearRadii.control,
      side: bordered
          ? const BorderSide(color: SiniearColors.border)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class SiniearProfileAvatar extends StatelessWidget {
  const SiniearProfileAvatar({
    super.key,
    this.size = 64,
    this.image,
    this.initial,
  });
  final double size;
  final ImageProvider? image;
  final String? initial;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      color: SiniearColors.tint,
      shape: BoxShape.circle,
    ),
    child: image != null
        ? Image(image: image!, fit: BoxFit.cover)
        : Center(
            child: initial != null
                ? Text(initial!, style: SiniearTypography.formRegular)
                : const SiniearRedesignSvg(SiniearRedesignIcon.person),
          ),
  );
}

class SiniearProfileInfo extends StatelessWidget {
  const SiniearProfileInfo({
    super.key,
    required this.label,
    required this.value,
    this.emphasized = false,
  });
  final String label;
  final String value;
  final bool emphasized;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: emphasized
            ? SiniearTypography.formMedium
            : SiniearTypography.formRegular,
      ),
      const SizedBox(height: 8),
      Text(value, style: SiniearTypography.formRegular),
    ],
  );
}

/// Figma ProfileField / ProfileMultiline, composed from the existing input.
class SiniearProfileField extends StatelessWidget {
  const SiniearProfileField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.onChanged,
    this.validator,
    this.multiline = false,
    this.enabled = true,
    this.readOnly = false,
    this.maxLength,
  });
  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final bool multiline;
  final bool enabled;
  final bool readOnly;
  final int? maxLength;
  @override
  Widget build(BuildContext context) => SiniearTextField(
    label: label,
    controller: controller,
    hintText: hintText,
    onChanged: onChanged,
    validator: validator,
    enabled: enabled,
    readOnly: readOnly,
    maxLength: multiline ? null : maxLength,
    counterText: multiline || maxLength == null ? null : '',
    inputFormatters: multiline && maxLength != null
        ? [LengthLimitingTextInputFormatter(maxLength)]
        : null,
    multiline: multiline,
    multilineMinLines: 2,
    multilineMinHeight: 96,
    contentPadding: multiline
        ? const EdgeInsets.fromLTRB(15, 15, 15, 33)
        : const EdgeInsets.all(15),
  );
}

class SiniearCardLink extends StatelessWidget {
  const SiniearCardLink({
    super.key,
    required this.label,
    required this.help,
    required this.onTap,
  });
  final String label;
  final String help;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SiniearSurface(
    onTap: onTap,
    minHeight: 88,
    child: Row(
      children: [
        Expanded(
          child: SiniearProfileInfo(label: label, value: help),
        ),
        const SizedBox(width: 16),
        const SizedBox(
          width: 48,
          child: Center(child: SiniearRedesignSvg(SiniearRedesignIcon.arrow)),
        ),
      ],
    ),
  );
}

class SiniearAIProfileEntry extends StatelessWidget {
  const SiniearAIProfileEntry({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SiniearSurface(
    color: SiniearColors.tint,
    bordered: false,
    minHeight: 96,
    onTap: onTap,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('AI로 프로필 채우기', style: SiniearTypography.formMedium),
        SizedBox(height: 8),
        Text('약력과 관심사를 함께 정리해요', style: SiniearTypography.formRegular),
      ],
    ),
  );
}

class SiniearProfileChatBubble extends StatelessWidget {
  const SiniearProfileChatBubble({
    super.key,
    required this.message,
    this.isUser = false,
  });
  final String message;
  final bool isUser;
  @override
  Widget build(BuildContext context) => Align(
    alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: isUser
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: SiniearColors.tint,
                borderRadius: SiniearRadii.control,
              ),
              child: Text(message, style: SiniearTypography.formRegular),
            )
          : Text(message, style: SiniearTypography.formRegular),
    ),
  );
}
