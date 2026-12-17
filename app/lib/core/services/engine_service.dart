import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'endpoint.dart';

/// Loads the on-device ML weights and score-calibration assets if
/// present. Each loads independently: a missing/corrupt weights asset
/// means rules-only scoring, and a missing/corrupt calibration asset
/// means the raw ranking score is used uncalibrated (pre-v0.3
/// behavior). This must never crash the app: a degraded check is far
/// better than no check.
///
/// With calibration loaded, `AnalysisResult.score` is the calibrated
/// estimated P(scam) — which is also what the brake consumes as its
/// probability — and middle-band, no-evidence results come back as
/// `cantTell` ("We can't tell").
Future<ScamEngine> loadEngine() async {
  MlScorer? mlScorer;
  try {
    final raw = await rootBundle.loadString('assets/model_weights.json');
    final weights = jsonDecode(raw) as Map<String, dynamic>;
    mlScorer = MlScorer.fromJson(weights);
  } catch (_) {
    mlScorer = null;
  }
  CalibrationMap? calibration;
  try {
    final raw = await rootBundle.loadString('assets/calibration.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    calibration = CalibrationMap.fromJson(json);
  } catch (_) {
    calibration = null;
  }
  return ScamEngine(mlScorer: mlScorer, calibration: calibration);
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

  static const _maxResponseBytes = 256 * 1024;

  Future<BackendVerdict?> check({
    required String baseUrl,
    required String apiKey,
    required String text,
  }) async {
    // https only: this request carries the text of the message.
    final base = serverBaseUri(baseUrl);
    if (base == null) return null;
    final uri = endpointUri(base, '/v1/check');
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
      // Cap the response: a misbehaving server must not exhaust memory.
      final bytes = <int>[];
      await for (final chunk in response.timeout(
        const Duration(seconds: 15),
      )) {
        bytes.addAll(chunk);
        if (bytes.length > _maxResponseBytes) return null;
      }
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      return BackendVerdict(
        score: ((json['score'] as num?)?.toDouble() ?? 0)
            .clamp(0.0, 1.0)
            .toDouble(),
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
