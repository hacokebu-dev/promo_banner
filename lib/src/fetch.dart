import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

/// promo.json을 받는다. 실패·시간 초과·200이 아닌 응답이면 null(배너를 띄우지 않을 뿐 앱에는 영향 없음).
Future<String?> fetchManifest(Uri url, {Duration timeout = const Duration(seconds: 3)}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    return await () async {
      final request = await client.getUrl(url);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return null;
      }
      return response.transform(utf8.decoder).join();
    }().timeout(timeout);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// 이미지를 끝까지 받아 메모리에 올린다. 다 받기 전에는 시트를 띄우지 않는다(반쯤 그려진 배너를 보이지 않게).
/// 실패하거나 [timeout]을 넘기면 null.
Future<ImageProvider?> preloadImage(
  ImageProvider provider, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  final completer = Completer<bool>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, _) {
      if (!completer.isCompleted) completer.complete(true);
    },
    onError: (_, _) {
      if (!completer.isCompleted) completer.complete(false);
    },
  );
  stream.addListener(listener);
  try {
    final ok = await completer.future.timeout(timeout, onTimeout: () => false);
    return ok ? provider : null;
  } finally {
    stream.removeListener(listener);
  }
}
