/// The safety data pack: published complaint and warning lists.
///
/// The pack can only add warnings. It cannot mark anything official or
/// safe, and it cannot change the rules, so a bad pack can cause a false
/// alarm but cannot hide a scam from the built-in checks.
library;

class ReportedPlatform {
  const ReportedPlatform({
    required this.name,
    required this.source,
    this.domains = const [],
  });

  final String name;

  /// Who published the complaint, e.g. `California DFPI crypto scam tracker`.
  final String source;
  final List<String> domains;
}

class SafetyPack {
  const SafetyPack({
    this.version = '0',
    this.generated,
    this.reportedNumbers = const {},
    this.platforms = const [],
  });

  static const empty = SafetyPack();
  static const maxNumbers = 200000;
  static const maxPlatforms = 20000;

  /// Sortable version, `YYYYMMDD` plus an optional counter.
  final String version;

  /// `YYYY-MM-DD` the pack was built.
  final String? generated;

  /// Ten-digit number -> complaints counted in the pack's window.
  final Map<String, int> reportedNumbers;
  final List<ReportedPlatform> platforms;

  bool get hasNumbers => reportedNumbers.isNotEmpty;

  /// True when [other] is newer. Used to refuse rollback to an old pack.
  bool isOlderThan(SafetyPack other) =>
      version.padRight(12, '0').compareTo(other.version.padRight(12, '0')) < 0;

  /// Parses a pack. Throws [FormatException] on anything unexpected:
  /// callers keep the pack they already have.
  factory SafetyPack.fromJson(Map<String, dynamic> json) {
    if (json['schema'] != 1) {
      throw const FormatException('unsupported pack schema');
    }
    final version = json['version'];
    if (version is! String || !RegExp(r'^\d{8,12}$').hasMatch(version)) {
      throw const FormatException('bad pack version');
    }
    final rawNumbers = json['numbers'] ?? const <String, dynamic>{};
    if (rawNumbers is! Map || rawNumbers.length > maxNumbers) {
      throw const FormatException('bad numbers');
    }
    final numbers = <String, int>{};
    rawNumbers.forEach((key, value) {
      if (key is! String ||
          !RegExp(r'^[2-9]\d{9}$').hasMatch(key) ||
          value is! int ||
          value < 1) {
        throw const FormatException('bad number entry');
      }
      numbers[key] = value;
    });
    final rawPlatforms = json['platforms'] ?? const <dynamic>[];
    if (rawPlatforms is! List || rawPlatforms.length > maxPlatforms) {
      throw const FormatException('bad platforms');
    }
    final platforms = <ReportedPlatform>[];
    for (final p in rawPlatforms) {
      if (p is! Map || p['name'] is! String || p['source'] is! String) {
        throw const FormatException('bad platform entry');
      }
      platforms.add(ReportedPlatform(
        name: p['name'] as String,
        source: p['source'] as String,
        domains: [
          for (final d in (p['domains'] as List? ?? const []))
            (d as String).toLowerCase(),
        ],
      ));
    }
    return SafetyPack(
      version: version,
      generated: json['generated'] as String?,
      reportedNumbers: numbers,
      platforms: platforms,
    );
  }

  /// Adds another pack's warnings to this one. The version and date are
  /// taken from [newer]; nothing in this pack is ever removed.
  SafetyPack mergedWith(SafetyPack newer) => SafetyPack(
        version: newer.version,
        generated: newer.generated,
        reportedNumbers: {...reportedNumbers, ...newer.reportedNumbers},
        platforms: [...platforms, ...newer.platforms],
      );

  /// The platform whose listed domain is [host] or a parent of it.
  ReportedPlatform? platformForHost(String host) {
    for (final p in platforms) {
      for (final d in p.domains) {
        if (host == d || host.endsWith('.$d')) return p;
      }
    }
    return null;
  }
}
