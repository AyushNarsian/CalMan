import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:health/health.dart';

/// Service for syncing nutrition data with Health Connect (Android)
/// and Apple HealthKit (iOS).
///
/// REQUIRED ANDROID SETUP:
/// 1. In android/app/build.gradle.kts, set: minSdk = 26
/// 2. In AndroidManifest.xml, add inside <manifest>:
///    <uses-permission android:name="android.permission.health.READ_NUTRITION"/>
///    <uses-permission android:name="android.permission.health.WRITE_NUTRITION"/>
///    <uses-permission android:name="android.permission.health.READ_HYDRATION"/>
///    <uses-permission android:name="android.permission.health.WRITE_HYDRATION"/>
/// 3. In AndroidManifest.xml <queries>, add:
///    <package android:name="com.google.android.apps.healthdata" />
///
/// REQUIRED iOS SETUP:
/// 1. Enable HealthKit capability in Xcode
/// 2. Add NSHealthShareUsageDescription and NSHealthUpdateUsageDescription
///    to Info.plist
class HealthService {
  static final Health _health = Health();
  static bool _isAuthorized = false;
  static bool _configured = false;

  static final List<HealthDataType> _types = [
    HealthDataType.DIETARY_ENERGY_CONSUMED,
    HealthDataType.WATER,
  ];

  static final List<HealthDataAccess> _permissions =
      _types.map((_) => HealthDataAccess.READ_WRITE).toList();

  /// Must be called before any other health method
  static Future<void> _ensureConfigured() async {
    if (!_configured) {
      await _health.configure();
      _configured = true;
    }
  }

  /// Check if we're on a supported platform
  static bool get isSupported {
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  /// Check if Health Connect SDK is available (Android only)
  static Future<bool> isAvailable() async {
    if (!isSupported) return false;
    try {
      await _ensureConfigured();
      if (Platform.isAndroid) {
        final status = await _health.getHealthConnectSdkStatus();
        return status == HealthConnectSdkStatus.sdkAvailable;
      }
      return Platform.isIOS;
    } catch (e) {
      debugPrint("Health availability check error: $e");
      return false;
    }
  }

  /// Verify permissions by attempting a small read.
  /// Health Connect does NOT support hasPermissions() — it always returns null.
  /// The only reliable way to check is to try an actual read.
  static Future<bool> _verifyByReading() async {
    try {
      final now = DateTime.now();
      // Attempt to read the last hour of data — if permissions are granted this
      // will return an empty list (or data); if denied it will throw.
      await _health.getHealthDataFromTypes(
        types: [HealthDataType.DIETARY_ENERGY_CONSUMED],
        startTime: now.subtract(const Duration(hours: 1)),
        endTime: now,
      );
      return true;
    } catch (e) {
      debugPrint("Health verify-by-read failed: $e");
      return false;
    }
  }

  /// Request permissions for reading/writing nutrition data
  static Future<bool> requestPermissions() async {
    if (!isSupported) return false;

    try {
      await _ensureConfigured();

      // If we already confirmed access, skip re-requesting
      if (_isAuthorized) return true;

      // Try a read first — if it works we already have permission
      if (await _verifyByReading()) {
        _isAuthorized = true;
        return true;
      }

      // Request authorization — this opens the Health Connect UI
      bool result = await _health.requestAuthorization(
        _types,
        permissions: _permissions,
      );
      debugPrint("requestAuthorization returned: $result");

      // Give Health Connect a moment to propagate
      await Future.delayed(const Duration(milliseconds: 500));

      // Verify with an actual read — this is the only reliable check
      bool verified = await _verifyByReading();
      debugPrint("verify-by-read returned: $verified");

      _isAuthorized = verified;
      return verified;
    } catch (e) {
      debugPrint("Health permission error: $e");
      return false;
    }
  }

  /// Write meal calorie data to Health Connect / HealthKit
  static Future<bool> writeMealData({
    required int calories,
    DateTime? dateTime,
  }) async {
    if (!isSupported) return false;
    if (!_isAuthorized) {
      bool ok = await requestPermissions();
      if (!ok) return false;
    }

    try {
      final now = dateTime ?? DateTime.now();
      final end = now.add(const Duration(minutes: 30));

      bool success = await _health.writeHealthData(
        value: calories.toDouble(),
        type: HealthDataType.DIETARY_ENERGY_CONSUMED,
        startTime: now,
        endTime: end,
        recordingMethod: RecordingMethod.manual,
      );

      return success;
    } catch (e) {
      debugPrint("Health write meal error: $e");
      return false;
    }
  }

  /// Write water intake to Health Connect / HealthKit
  static Future<bool> writeWaterIntake({
    required double liters,
    DateTime? dateTime,
  }) async {
    if (!isSupported) return false;
    if (!_isAuthorized) {
      bool ok = await requestPermissions();
      if (!ok) return false;
    }

    try {
      final now = dateTime ?? DateTime.now();
      bool success = await _health.writeHealthData(
        value: liters,
        type: HealthDataType.WATER,
        startTime: now,
        endTime: now.add(const Duration(minutes: 1)),
        unit: HealthDataUnit.LITER,
        recordingMethod: RecordingMethod.manual,
      );

      return success;
    } catch (e) {
      debugPrint("Health water write error: $e");
      return false;
    }
  }

  static bool get isAuthorized => _isAuthorized;
}
