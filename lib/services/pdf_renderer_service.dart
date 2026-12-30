import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PdfRendererService {
  static const _channel = MethodChannel('com.brickcode/pdf');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<int> getPageCount(String path) async {
    if (!isSupported) return 0;
    final count = await _channel.invokeMethod<int>('getPageCount', {
      'path': path,
    });
    return count ?? 0;
  }

  static Future<Uint8List?> renderPage(
    String path,
    int pageIndex, {
    int width = 1280,
  }) async {
    if (!isSupported) return null;
    final bytes = await _channel.invokeMethod<Uint8List>('renderPage', {
      'path': path,
      'pageIndex': pageIndex,
      'width': width,
    });
    return bytes;
  }
}
