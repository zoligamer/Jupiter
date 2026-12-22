import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeSystemBridge {
  static const MethodChannel _channel = MethodChannel('com.zoligamer.jupiter/system');

  static Future<bool> isBatteryOptimizationIgnored() async {
    if (!Platform.isAndroid) return true;
    try {
      final result = await _channel.invokeMethod<bool>('isBatteryOptimizationIgnored');
      return result ?? false;
    } catch (e) {
      debugPrint('NativeSystemBridge.isBatteryOptimizationIgnored error: $e');
      return false;
    }
  }

  static Future<bool> openBatteryOptimizationSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
      return result ?? false;
    } catch (e) {
      debugPrint('NativeSystemBridge.openBatteryOptimizationSettings error: $e');
      return false;
    }
  }

  static Future<void> forceRefreshNativeWidgets() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('forceRefreshNativeWidgets');
    } catch (e) {
      debugPrint('NativeSystemBridge.forceRefreshNativeWidgets error: $e');
    }
  }
}
