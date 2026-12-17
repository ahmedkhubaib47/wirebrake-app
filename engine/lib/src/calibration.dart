/// Score calibration (v0.3): maps the engine's raw ranking score to an
/// estimated probability that the checked text is a scam.
///
/// The raw score is a hand-weighted combination of rule, typology, and
/// ML evidence. It ranks well, but a raw 0.50 does not mean "50% likely
/// a scam" — the legitimate median on held-out benchmark controls was
/// ~0.16, and the brake's expected-loss arithmetic wants a probability,
/// not a ranking. [CalibrationMap] is a monotone piecewise-linear map
/// fitted offline by `tools/calibrate.py` (isotonic regression on
/// cross-fitted scores; see `results/v0.3_calibration.md` for the split
/// design and leakage analysis) and shipped as `data/calibration.json`
/// (app copy: `app/assets/calibration.json`).
///
/// Honesty bounds: the map is calibrated against the mixture of
/// synthetic benchmark scenarios, synthetic hard negatives, and old
/// real SMS spam used to fit it, at that mixture's prevalence. It is an
/// estimate for ranking friction and for the "can't tell" band, not a
/// measured real-world probability for any individual message. A low
/// calibrated score still never proves a message is safe.
library;

/// A monotone piecewise-linear calibration map: raw score -> estimated
/// scam probability.
///
/// Points are `(raw, calibrated)` pairs with strictly increasing raw
/// values and non-decreasing calibrated values, both in 0..1.
/// [apply] interpolates linearly between points and clamps to the end
/// values outside the fitted range (isotonic regression with
/// out-of-bounds clipping, exported as points).
class CalibrationMap {
  CalibrationMap({
    required this.version,
    required this.method,
    required List<(double, double)> points,
    required this.middleBandLo,
    required this.middleBandHi,
  }) : points = List.unmodifiable(points) {
    if (version.isEmpty) {
      throw ArgumentError('calibration version must not be empty');
    }
    if (points.length < 2) {
      throw ArgumentError(
          'calibration needs at least 2 points, got ${points.length}');
    }
    for (var i = 0; i < points.length; i++) {
      final (x, y) = points[i];
      if (x.isNaN || y.isNaN || x < 0 || x > 1 || y < 0 || y > 1) {
        throw ArgumentError('calibration points must be in 0..1: ($x, $y)');
      }
      if (i > 0) {
        if (x <= points[i - 1].$1) {
          throw ArgumentError('calibration raw values must be strictly '
              'increasing: $points');
        }
        if (y < points[i - 1].$2) {
          throw ArgumentError('calibration values must be non-decreasing '
              '(monotone): $points');
        }
      }
    }
    if (!(middleBandLo >= 0) ||
        !(middleBandHi > middleBandLo) ||
        middleBandHi > 1) {
      throw ArgumentError('middle band must satisfy '
          '0 <= lo < hi <= 1, got [$middleBandLo, $middleBandHi]');
    }
  }

  /// Calibration artifact version, e.g. `0.3.0`.
  final String version;

  /// Fitting method, e.g. `isotonic_cross_fitted`.
  final String method;

  /// `(raw, calibrated)` breakpoints, raw strictly increasing,
  /// calibrated non-decreasing.
  final List<(double, double)> points;

  /// Lower edge (inclusive) of the "can't tell" middle band, in
  /// calibrated-probability space.
  final double middleBandLo;

  /// Upper edge (exclusive) of the middle band. Calibrated scores in
  /// `[middleBandLo, middleBandHi)` with no rule evidence are reported
  /// as "can't tell" (see `ScamEngine`).
  final double middleBandHi;

  /// Maps a raw engine score to a calibrated probability.
  ///
  /// Linear interpolation between breakpoints; scores below the first
  /// or above the last breakpoint clamp to that point's value. NaN
  /// throws — a NaN score is an engine bug, not a probability.
  double apply(double rawScore) {
    if (rawScore.isNaN) {
      throw ArgumentError('rawScore must not be NaN');
    }
    if (rawScore <= points.first.$1) return points.first.$2;
    if (rawScore >= points.last.$1) return points.last.$2;
    // Binary search for the segment containing rawScore.
    var lo = 0;
    var hi = points.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (points[mid].$1 <= rawScore) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final (x0, y0) = points[lo];
    final (x1, y1) = points[hi];
    final t = (rawScore - x0) / (x1 - x0);
    return y0 + t * (y1 - y0);
  }

  /// True when [calibratedScore] sits in the middle band where the
  /// engine should admit uncertainty rather than imply a verdict.
  bool isMiddleBand(double calibratedScore) =>
      calibratedScore >= middleBandLo && calibratedScore < middleBandHi;

  /// Builds a map from decoded `data/calibration.json`.
  ///
  /// Throws [ArgumentError] on any schema violation — a corrupt or
  /// non-monotone calibration file must fail loudly at load time (the
  /// app catches it and runs uncalibrated) rather than silently
  /// distort every score.
  factory CalibrationMap.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! String || version.isEmpty) {
      throw ArgumentError('calibration needs a "version" string');
    }
    final method = json['method'];
    if (method is! String || method.isEmpty) {
      throw ArgumentError('calibration needs a "method" string');
    }
    final rawPoints = json['points'];
    if (rawPoints is! List) {
      throw ArgumentError('calibration needs a "points" list');
    }
    final points = <(double, double)>[];
    for (final entry in rawPoints) {
      if (entry is! List ||
          entry.length != 2 ||
          entry[0] is! num ||
          entry[1] is! num) {
        throw ArgumentError(
            'each calibration point must be [raw, calibrated] numbers, '
            'got $entry');
      }
      points.add(((entry[0] as num).toDouble(), (entry[1] as num).toDouble()));
    }
    final band = json['middle_band'];
    if (band is! List ||
        band.length != 2 ||
        band[0] is! num ||
        band[1] is! num) {
      throw ArgumentError('calibration needs "middle_band": [lo, hi] numbers');
    }
    return CalibrationMap(
      version: version,
      method: method,
      points: points,
      middleBandLo: (band[0] as num).toDouble(),
      middleBandHi: (band[1] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'method': method,
        'points': [
          for (final (x, y) in points) [x, y],
        ],
        'middle_band': [middleBandLo, middleBandHi],
      };

  @override
  String toString() => 'CalibrationMap(v$version, $method, '
      '${points.length} points, middle band '
      '[$middleBandLo, $middleBandHi))';
}
