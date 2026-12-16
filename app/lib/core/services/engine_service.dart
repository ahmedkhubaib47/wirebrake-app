import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Loads the on-device ML weights asset if present. If the asset is
/// missing or unreadable, the engine runs rules-only. This must never
/// crash the app: a rules-only check is far better than no check.
Future<ScamEngine> loadEngine() async {
  try {
    final raw = await rootBundle.loadString('assets/model_weights.json');
    final weights = jsonDecode(raw) as Map<String, dynamic>;
    return ScamEngine(mlScorer: MlScorer.fromJson(weights));
  } catch (_) {
    return ScamEngine();
  }
}

/// Result from the optional backend second opinion.
class BackendVerdict {
  const BackendVerdict({
    required this.score,
    required this.level,
    required this.headline,
  });

  final double score;
  final String level;
  final String headline;
}

/// Optional, opt-in cloud second opinion. Off by default; only called when
/// the user turns it on in Settings and provides a server URL. Any failure
/// returns null so the on-device result stands on its own.
class BackendClient {
  BackendClient({HttpClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? HttpClient.new;

  final HttpClient Function() _clientFactory;

  Future<BackendVerdict?> check({
    required String baseUrl,
    required String apiKey,
    required String text,
  }) async {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse('$trimmed/v1/check');
    if (uri == null || !uri.hasScheme) return null;
    HttpClient? client;
    try {
      client = _clientFactory();
      client.connectionTimeout = const Duration(seconds: 10);
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      if (apiKey.isNotEmpty) {
        request.headers.set('X-API-Key', apiKey);
      }
      request.write(jsonEncode({'text': text}));
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      return BackendVerdict(
        score: (json['score'] as num?)?.toDouble() ?? 0,
        level: json['level'] as String? ?? 'unknown',
        headline: json['headline'] as String? ?? '',
      );
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }
}
