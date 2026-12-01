import 'package:flutter/material.dart';

/// Values from Figma's 신이어 component library.
abstract final class SiniearColors {
  static const primary = Color(0xFF166534);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryGradient = Color(0xA6166534);
  static const background = Color(0xFFFFFFFF);
  static const text = Color(0xFF000000);
  static const border = Color(0xFFDDE4DC);
  static const tint = Color(0xFFEFF7EF);
  static const soft = Color(0xFFF7F8F6);
  static const navInactive = Color(0xFF818181);
  static const danger = Color(0xFFDC3535);
  static const destructiveAction = Color(0xFF9F3038);
  static const onDanger = Color(0xFFFFFFFF);
  static const kakao = Color(0xFFFEE500);
}

abstract final class SiniearSpacing {
  static const small = 8.0;
  static const medium = 16.0;
  static const large = 24.0;
}

abstract final class SiniearRadii {
  static const field = BorderRadius.all(Radius.circular(8));
  static const control = BorderRadius.all(Radius.circular(16));
}

abstract final class SiniearTypography {
  static const cardName = TextStyle(
    fontFamily: 'IBM Plex Sans KR',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 20 / 16,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const cardBody = TextStyle(
    fontFamily: 'IBM Plex Sans KR',
    fontSize: 12,
    fontWeight: FontWeight.w300,
    height: 20 / 12,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const gradientCardName = TextStyle(
    fontFamily: 'NanumGothic',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 20 / 16,
    letterSpacing: 0,
    color: Color(0xFFF7FCF7),
  );
  static const gradientCardBody = TextStyle(
    fontFamily: 'NanumGothic',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 20 / 12,
    letterSpacing: 0,
    color: Color(0xFFF7FCF7),
  );
  static const regular = TextStyle(
    fontFamily: 'Pretendard',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const medium = TextStyle(
    fontFamily: 'Pretendard',
    fontSize: 24,
    fontWeight: FontWeight.w500,
    height: 32 / 24,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const title = TextStyle(
    fontFamily: 'Pretendard',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 48 / 32,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const formRegular = TextStyle(
    fontFamily: 'Noto Sans KR',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const formMedium = TextStyle(
    fontFamily: 'Noto Sans KR',
    fontSize: 24,
    fontWeight: FontWeight.w500,
    height: 32 / 24,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
  static const formTitle = TextStyle(
    fontFamily: 'Noto Sans KR',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 48 / 32,
    letterSpacing: 0,
    color: SiniearColors.text,
  );
}
