import 'package:flutter/foundation.dart';

/// Default anonymous-counters server, set at build time so users only
/// flip one switch instead of typing a server address:
///
///   flutter build appbundle --dart-define=WIREBRAKE_COUNTERS_URL=https://api.example.org
///
/// Empty (the default) means no server is configured and counters stay
/// local, exactly as before. A URL the user types in Settings still
/// overrides it.
const String defaultCountersUrl = String.fromEnvironment(
  'WIREBRAKE_COUNTERS_URL',
);

/// Hosts that may use plain http in debug builds only (an emulator's
/// view of the developer machine, or the device itself).
const _localDevHosts = {'localhost', '127.0.0.1', '10.0.2.2', '::1'};

/// Validates a user- or build-supplied server address and returns its
/// base URI (no trailing slash), or null when it must not be used.
///
/// Only https is accepted. Plain http is refused because the check
/// endpoint receives the text of a possibly sensitive message and the
/// counters endpoint would otherwise leak usage over the network in the
/// clear. The single exception is a local development host in a debug
/// build, so the backend can be tested from an emulator.
Uri? serverBaseUri(String raw, {bool allowLocalHttp = kDebugMode}) {
  final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null; // never send credentials in URLs
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http' &&
      allowLocalHttp &&
      _localDevHosts.contains(uri.host)) {
    return uri;
  }
  return null;
}

/// [base] joined with [path] ('/v1/check', '/v1/counters').
Uri endpointUri(Uri base, String path) =>
    base.replace(path: '${base.path}$path');
