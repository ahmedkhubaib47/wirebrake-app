import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

CalibrationMap mapOf(List<(double, double)> points,
        {double lo = 0.35, double hi = 0.65}) =>
    CalibrationMap(
      version: 'test',
      method: 'test',
      points: points,
      middleBandLo: lo,
      middleBandHi: hi,
    );

void main() {
  group('CalibrationMap.apply', () {
    final map = mapOf([(0.0, 0.0), (0.5, 0.25), (1.0, 1.0)]);

    test('interpolates linearly between points', () {
      expect(map.apply(0.0), 0.0);
      expect(map.apply(0.25), closeTo(0.125, 1e-12));
      expect(map.apply(0.5), 0.25);
      expect(map.apply(0.75), closeTo(0.625, 1e-12));
      expect(map.apply(1.0), 1.0);
    });

    test('clamps outside the fitted range', () {
      final shifted = mapOf([(0.2, 0.1), (0.8, 0.9)]);
      expect(shifted.apply(0.0), 0.1);
      expect(shifted.apply(-1.0), 0.1);
      expect(shifted.apply(0.99), 0.9);
      expect(shifted.apply(2.0), 0.9);
    });

    test('flat segments stay flat and monotone overall', () {
      final flat = mapOf([(0.0, 0.1), (0.4, 0.1), (0.6, 0.7), (1.0, 0.7)]);
      var prev = -1.0;
      for (var x = 0.0; x <= 1.0001; x += 0.01) {
        final y = flat.apply(x);
        expect(y, greaterThanOrEqualTo(prev), reason: 'x=$x');
        prev = y;
      }
      expect(flat.apply(0.2), 0.1);
      expect(flat.apply(0.5), closeTo(0.4, 1e-12));
    });

    test('NaN throws', () {
      expect(() => map.apply(double.nan), throwsArgumentError);
    });

    test('middle band is [lo, hi)', () {
      expect(map.isMiddleBand(0.349), isFalse);
      expect(map.isMiddleBand(0.35), isTrue);
      expect(map.isMiddleBand(0.649), isTrue);
      expect(map.isMiddleBand(0.65), isFalse);
    });
  });

  group('CalibrationMap validation', () {
    test('rejects non-monotone points', () {
      expect(() => mapOf([(0.0, 0.5), (1.0, 0.4)]), throwsArgumentError);
    });

    test('rejects non-increasing raw values', () {
      expect(() => mapOf([(0.5, 0.5), (0.5, 0.6)]), throwsArgumentError);
    });

    test('rejects out-of-range points and bad bands', () {
      expect(() => mapOf([(0.0, 0.0), (1.0, 1.2)]), throwsArgumentError);
      expect(() => mapOf([(0.0, 0.0), (1.0, 1.0)], lo: 0.65, hi: 0.35),
          throwsArgumentError);
      expect(() => mapOf([(0.0, 0.0)]), throwsArgumentError);
    });

    test('fromJson rejects schema violations', () {
      expect(
          () => CalibrationMap.fromJson({'version': 'x'}), throwsArgumentError);
      expect(
          () => CalibrationMap.fromJson({
                'version': 'x',
                'method': 'm',
                'points': [
                  [0.0, 0.9],
                  [1.0, 0.1]
                ],
                'middle_band': [0.35, 0.65],
              }),
          throwsArgumentError);
      expect(
          () => CalibrationMap.fromJson({
                'version': 'x',
                'method': 'm',
                'points': [
                  [0.0, 0.0],
                  [1.0, 1.0]
                ],
                'middle_band': [0.35],
              }),
          throwsArgumentError);
    });

    test('toJson round-trips through fromJson', () {
      final map = mapOf([(0.0, 0.02), (0.4, 0.3), (1.0, 0.98)]);
      final back = CalibrationMap.fromJson(
          jsonDecode(jsonEncode(map.toJson())) as Map<String, dynamic>);
      for (final x in [0.0, 0.2, 0.4, 0.7, 1.0]) {
        expect(back.apply(x), closeTo(map.apply(x), 1e-12));
      }
      expect(back.middleBandLo, map.middleBandLo);
      expect(back.middleBandHi, map.middleBandHi);
    });
  });

  group('engine calibration wiring', () {
    const scam = 'Hi Grandma, it is me, I lost my phone. I am in jail '
        'and need \$2,000 by wire transfer for bail right now. '
        'Please do not tell Mom.';

    test('without a map, score is the raw score', () {
      final result = ScamEngine().analyze(scam);
      expect(result.rawScore, isNotNull);
      expect(result.score, result.rawScore);
      expect(result.cantTell, isFalse);
    });

    test('with a map, score is calibrated and rawScore is kept', () {
      final map = mapOf([(0.0, 0.05), (1.0, 0.95)]);
      final engine = ScamEngine(calibration: map);
      final result = engine.analyze(scam);
      expect(result.score, closeTo(map.apply(result.rawScore!), 1e-12));
      expect(result.score, isNot(result.rawScore));
      expect(result.level, RiskLevel.danger);
    });

    test('level thresholds apply to the calibrated score', () {
      // A map that pulls everything below suspicious: even a classic
      // scam text must then read low, proving thresholds follow the
      // calibrated score (the shipped map is far gentler than this).
      final map = mapOf([(0.0, 0.0), (1.0, 0.2)]);
      // No amount in this variant: an extracted large amount would
      // floor the level at suspicious by design, masking the test.
      final result = ScamEngine(calibration: map)
          .analyze('This is Microsoft support. There was suspicious activity, '
              'so act now and stay on this call while we connect to your '
              'computer. Pay immediately by money order.');
      expect(result.rawScore, greaterThan(ScamEngine.dangerThreshold));
      expect(result.score, lessThan(ScamEngine.suspiciousThreshold));
      expect(result.level, RiskLevel.low);
    });
  });

  group("can't tell", () {
    test('middle band + no evidence -> cantTell, suspicious, verify', () {
      // Map sends the raw 0 of an ordinary message into the band.
      final map = mapOf([(0.0, 0.5), (1.0, 0.9)]);
      final result = ScamEngine(calibration: map)
          .analyze('Hi Mom, Sunday lunch is at one. Love, Sarah');
      expect(result.hits, isEmpty);
      expect(result.score, 0.5);
      expect(result.cantTell, isTrue);
      expect(result.level, RiskLevel.suspicious);
      expect(result.headline, 'I can’t tell if this is safe');
      expect(
          result.nextStep, contains('Check using a number you already trust'));
    });

    test('middle band WITH evidence keeps the suspicious verdict', () {
      final identity = mapOf([(0.0, 0.0), (1.0, 1.0)]);
      final result = ScamEngine(calibration: identity)
          .analyze("Please don't tell anyone, send the money right now.");
      expect(result.hits, isNotEmpty);
      expect(
          result.score, inInclusiveRange(ScamEngine.suspiciousThreshold, 0.65));
      expect(result.cantTell, isFalse);
      expect(result.level, RiskLevel.suspicious);
      expect(result.headline, 'Be careful — warning signs found');
    });

    test('outside the band is never cantTell', () {
      final low = mapOf([(0.0, 0.1), (1.0, 0.2)]);
      final lowResult =
          ScamEngine(calibration: low).analyze('Lunch at one, love Sarah');
      expect(lowResult.cantTell, isFalse);
      expect(lowResult.level, RiskLevel.low);

      final high = mapOf([(0.0, 0.9), (1.0, 0.99)]);
      final highResult =
          ScamEngine(calibration: high).analyze('Lunch at one, love Sarah');
      expect(highResult.cantTell, isFalse);
      // v6: a high score with no sign to show is a warning, not "danger".
      expect(highResult.level, RiskLevel.suspicious);
    });

    test('custom middle band is honored', () {
      final map = mapOf([(0.0, 0.2), (1.0, 0.9)], lo: 0.15, hi: 0.3);
      final result = ScamEngine(calibration: map)
          .analyze('Hi Mom, Sunday lunch is at one. Love, Sarah');
      expect(result.score, 0.2);
      expect(result.cantTell, isTrue);
      // Level is forced to suspicious even though 0.2 < 0.35.
      expect(result.level, RiskLevel.suspicious);
    });
  });

  group('shipped calibration.json', () {
    // dart test runs from engine/, so ../data is the repo data dir.
    final dataFile = File('../data/calibration.json');
    final assetFile = File('../app/assets/calibration.json');

    test('exists, parses, and the app copy is identical', () {
      expect(dataFile.existsSync(), isTrue,
          reason: 'run tools/calibrate.py to generate calibration');
      expect(assetFile.existsSync(), isTrue);
      expect(assetFile.readAsStringSync(), dataFile.readAsStringSync());
    });

    test('schema: version, method, monotone points, middle band', () {
      final json =
          jsonDecode(dataFile.readAsStringSync()) as Map<String, dynamic>;
      expect(json['version'], isA<String>());
      expect(json['method'], isA<String>());
      expect(json['split'], isA<String>(),
          reason: 'split/leakage description ships with the artifact');
      final map = CalibrationMap.fromJson(json);
      expect(map.middleBandLo, 0.35);
      expect(map.middleBandHi, 0.65);
      var prev = -1.0;
      for (var x = 0.0; x <= 1.0001; x += 0.005) {
        final y = map.apply(x);
        expect(y, inInclusiveRange(0.0, 1.0), reason: 'x=$x');
        expect(y, greaterThanOrEqualTo(prev), reason: 'x=$x');
        prev = y;
      }
      // Sanity bounds on the shipped map: a raw 0 must not read as
      // probable scam, and a raw near-1 must read as likely scam.
      expect(map.apply(0.0), lessThan(0.35));
      expect(map.apply(0.99), greaterThan(0.65));
    });
  });
}
