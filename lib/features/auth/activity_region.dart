/// Five-digit district codes used by the profile API.
/// Reference: Seoul Open Data Plaza, district-level datasets:
/// https://data.seoul.go.kr/dataList/OA-15379/S/1/datasetView.do
class ActivityRegion {
  const ActivityRegion(
    this.code,
    this.district, {
    this.province = '서울특별시',
    this.provinceLabel = '서울',
  });
  final String code;
  final String district;
  final String province;
  final String provinceLabel;
  String get label => '$provinceLabel $district'.trim();
}

abstract final class ActivityRegions {
  static const dongjak = ActivityRegion('11590', '동작구');
  static const seoul = [
    ActivityRegion('11110', '종로구'),
    ActivityRegion('11140', '중구'),
    ActivityRegion('11170', '용산구'),
    ActivityRegion('11200', '성동구'),
    ActivityRegion('11215', '광진구'),
    ActivityRegion('11230', '동대문구'),
    ActivityRegion('11260', '중랑구'),
    ActivityRegion('11290', '성북구'),
    ActivityRegion('11305', '강북구'),
    ActivityRegion('11320', '도봉구'),
    ActivityRegion('11350', '노원구'),
    ActivityRegion('11380', '은평구'),
    ActivityRegion('11410', '서대문구'),
    ActivityRegion('11440', '마포구'),
    ActivityRegion('11470', '양천구'),
    ActivityRegion('11500', '강서구'),
    ActivityRegion('11530', '구로구'),
    ActivityRegion('11545', '금천구'),
    ActivityRegion('11560', '영등포구'),
    dongjak,
    ActivityRegion('11620', '관악구'),
    ActivityRegion('11650', '서초구'),
    ActivityRegion('11680', '강남구'),
    ActivityRegion('11710', '송파구'),
    ActivityRegion('11740', '강동구'),
  ];
  static ActivityRegion? forCode(String code) {
    // Meeting/search responses can contain a ten-digit neighborhood code.
    final districtCode = RegExp(r'^\d{10}$').hasMatch(code)
        ? code.substring(0, 5)
        : code;
    for (final region in seoul) {
      if (region.code == districtCode) return region;
    }
    return null;
  }
}
