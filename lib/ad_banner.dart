// google_mobile_ads と dart:io は Web で使えないため、実装を切り替える。
export 'ad_banner_web.dart' if (dart.library.io) 'ad_banner_io.dart';
