import 'package:flutter/material.dart';

import 'tokens.dart';

abstract final class SiniearTheme {
  static final light = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: SiniearColors.background,
    colorScheme: const ColorScheme.light(
      primary: SiniearColors.primary,
      onPrimary: SiniearColors.onPrimary,
      secondary: SiniearColors.tint,
      onSecondary: SiniearColors.text,
      surface: SiniearColors.background,
      onSurface: SiniearColors.text,
      outline: SiniearColors.border,
      error: SiniearColors.danger,
      onError: SiniearColors.onDanger,
    ),
    textTheme: const TextTheme(
      headlineLarge: SiniearTypography.title,
      titleLarge: SiniearTypography.medium,
      bodyLarge: SiniearTypography.regular,
      bodyMedium: SiniearTypography.regular,
      labelLarge: SiniearTypography.medium,
    ),
    filledButtonTheme: FilledButtonThemeData(style: primaryButton),
    outlinedButtonTheme: OutlinedButtonThemeData(style: secondaryButton),
    datePickerTheme: const DatePickerThemeData(
      // Korean dates must fit the picker's narrower landscape header.
      headerHeadlineStyle: SiniearTypography.medium,
      headerHelpStyle: SiniearTypography.regular,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: SiniearColors.background,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: SiniearTypography.formRegular,
      border: _fieldBorder,
      enabledBorder: _fieldBorder,
      disabledBorder: _fieldBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: SiniearRadii.field,
        borderSide: BorderSide(color: SiniearColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: SiniearRadii.field,
        borderSide: BorderSide(color: SiniearColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: SiniearRadii.field,
        borderSide: BorderSide(color: SiniearColors.danger, width: 2),
      ),
    ),
  );

  static const _fieldBorder = OutlineInputBorder(
    borderRadius: SiniearRadii.field,
    borderSide: BorderSide(color: SiniearColors.border),
  );

  static final primaryButton = _buttonStyle(
    SiniearColors.primary,
    foreground: SiniearColors.onPrimary,
  );
  static final secondaryButton = _buttonStyle(SiniearColors.background)
      .copyWith(
        side: const WidgetStatePropertyAll(
          BorderSide(color: SiniearColors.border),
        ),
      );

  static ButtonStyle _buttonStyle(
    Color background, {
    Color foreground = SiniearColors.text,
  }) => ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? SiniearColors.soft
          : background,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? SiniearColors.navInactive
          : foreground,
    ),
    textStyle: const WidgetStatePropertyAll(SiniearTypography.medium),
    minimumSize: const WidgetStatePropertyAll(Size(0, 56)),
    padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: SiniearRadii.control),
    ),
    elevation: const WidgetStatePropertyAll(0),
    tapTargetSize: MaterialTapTargetSize.padded,
  );
}
