import 'package:flutter/foundation.dart';

/// The development browser can reach the project’s loopback AI proxy.
abstract final class AiConfig {
  static Uri? get localProxy {
    final origin = Uri.base;
    if (!kIsWeb ||
        !kDebugMode ||
        origin.scheme != 'http' ||
        origin.port != 3000 ||
        !const ['localhost', '127.0.0.1'].contains(origin.host)) {
      return null;
    }
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: 3801,
      path: '/ai-search',
    );
  }
}
