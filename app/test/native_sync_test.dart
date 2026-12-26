import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/device_service.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Lists that exist twice (Dart and Android) must stay the same.
void main() {
  const native = 'android/app/src/main/kotlin/com/wirebrake/app';

  test('call warnings and the number checker agree on area codes', () {
    final source = File('$native/CallRules.kt').readAsStringSync();
    final block = source.split('ONE_RING_AREAS = setOf(')[1].split(')')[0];
    final kotlin = {
      for (final m in RegExp(r'"(\d{3})"').allMatches(block)) m[1]!,
    };
    expect(kotlin, isNotEmpty);
    const checker = NumberChecker();
    for (var area = 200; area < 1000; area++) {
      expect(
        checker.check('$area-555-0123').has('one_ring'),
        kotlin.contains('$area'),
        reason: '$area',
      );
    }
  });

  test('every screen-control app is visible to the phone check', () {
    final source = File('$native/DeviceBridge.kt').readAsStringSync();
    final block = source.split('REMOTE_APPS = listOf(')[1].split(')')[0];
    final kotlin = {
      for (final m in RegExp('"([^"]+)"').allMatches(block)) m[1]!,
    };
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final queries = {
      for (final m in RegExp(
        '<package android:name="([^"]+)"',
      ).allMatches(manifest))
        m[1]!,
    };
    expect(kotlin, isNotEmpty);
    expect(queries, kotlin);
  });

  test('Android can only open screens the app accepts, and all of them', () {
    final entry = File('$native/HelpEntry.kt').readAsStringSync();
    final watch = File('$native/FamilyWatch.kt').readAsStringSync();
    final reminders = File('$native/Reminders.kt').readAsStringSync();
    final block = entry.split('ROUTES = setOf(')[1].split(')')[0];
    final kotlin = {
      '/help',
      RegExp('ROUTE = "([^"]+)"').firstMatch(watch)![1]!,
      RegExp('ROUTE = "([^"]+)"').firstMatch(reminders)![1]!,
      for (final m in RegExp('"([^"]+)"').allMatches(block)) m[1]!,
    };
    expect(kotlin, DeviceService.openableRoutes);
  });

  test('sensitive permissions are never requested', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final p in [
      'READ_SMS', 'RECEIVE_SMS', 'READ_CALL_LOG', 'READ_CONTACTS', 'CAMERA',
      'RECORD_AUDIO', 'QUERY_ALL_PACKAGES', 'READ_PHONE_STATE',
      'ACCESS_FINE_LOCATION', //
    ]) {
      expect(manifest, isNot(contains('permission.$p')), reason: p);
    }
  });

  test('the shipped safety lists parse and match data/', () {
    final shipped = File('assets/safety_pack.json').readAsStringSync();
    expect(shipped, File('../data/safety_pack.json').readAsStringSync());
    final pack = SafetyPack.fromJson(
      jsonDecode(shipped) as Map<String, dynamic>,
    );
    expect(pack.platforms, isNotEmpty);
    for (final p in pack.platforms) {
      expect(p.source, isNotEmpty);
      for (final d in p.domains) {
        expect(officialOrgForHost(d), isNull, reason: d);
      }
    }
  });
}
