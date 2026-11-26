import 'package:flutter/foundation.dart';

class ApiConfig {
  const ApiConfig({
    required this.origin,
    required this.userId,
    required this.seniorId,
    required this.token,
    this.account = 'custom',
    this.regionCode = '11110',
    this.regionLabel = '테스트 지역',
  });
  final String origin;
  final String userId;
  final String seniorId;
  final String token;
  final String account;
  final String regionCode;
  final String regionLabel;
  ApiConfig copyWith({
    String? token,
    String? userId,
    String? seniorId,
    String? regionCode,
    String? regionLabel,
  }) => ApiConfig(
    origin: origin,
    token: token ?? this.token,
    userId: userId ?? this.userId,
    seniorId: seniorId ?? this.seniorId,
    account: account,
    regionCode: regionCode ?? this.regionCode,
    regionLabel: regionLabel ?? this.regionLabel,
  );
  static const accounts = {
    'owner': (
      'dde53251-facf-5910-bc25-27d6e173e2d7',
      '20a05358-dde7-5622-8e1f-3a6c0959cbff',
    ),
    'member': (
      'c51eaf38-fc16-5a00-8333-39067c9d715e',
      '015f8477-5c20-594f-aa2a-a275d11454aa',
    ),
    'other': (
      'aea82339-7718-5c0d-b6d0-30caa8a66e29',
      '506bd338-aff2-5ccd-a965-f8717c0d4394',
    ),
    'unverified': (
      'c67028cb-6505-558f-831a-0e340a77fabc',
      'a16f6f73-07f4-5115-9117-ec0822797c6f',
    ),
  };
  factory ApiConfig.fromEnvironment() {
    const account = String.fromEnvironment(
      'DEV_ACCOUNT',
      defaultValue: 'member',
    );
    final fixture = kDebugMode && const bool.fromEnvironment('DEV_AUTH')
        ? accounts[account]
        : null;
    final user = const String.fromEnvironment('API_USER_ID').isNotEmpty
        ? const String.fromEnvironment('API_USER_ID')
        : fixture?.$1 ?? '';
    return ApiConfig(
      origin: const String.fromEnvironment(
        'API_ORIGIN',
        defaultValue:
            'https://rebate-reverse-universities-ping.trycloudflare.com',
      ),
      userId: user,
      seniorId: const String.fromEnvironment('API_SENIOR_ID').isNotEmpty
          ? const String.fromEnvironment('API_SENIOR_ID')
          : fixture?.$2 ?? '',
      token: const String.fromEnvironment('API_TOKEN').isNotEmpty
          ? const String.fromEnvironment('API_TOKEN')
          : (kDebugMode &&
                    const bool.fromEnvironment('DEV_AUTH') &&
                    user.isNotEmpty
                ? 'dev:$user'
                : ''),
      account: account,
      regionCode: const String.fromEnvironment(
        'API_REGION_CODE',
        defaultValue: '11110',
      ),
      regionLabel: const String.fromEnvironment(
        'API_REGION_LABEL',
        defaultValue: '테스트 지역',
      ),
    );
  }
}
