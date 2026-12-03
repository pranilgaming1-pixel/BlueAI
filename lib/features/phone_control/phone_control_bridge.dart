import 'package:flutter/services.dart';

/// Android bridge for NOVA's screen-awareness foundation.
///
/// This bridge does not send screen contents to an AI provider. It only asks
/// the native service for a local summary after the user enables Accessibility.
class PhoneControlBridge {
  static const MethodChannel _channel = MethodChannel('nova/phone_control');

  Future<bool> isAccessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    await _channel.invokeMethod<bool>('openAccessibilitySettings');
  }

  Future<String> getScreenSummary() async {
    return await _channel.invokeMethod<String>('getScreenSummary') ??
        'No screen information is available.';
  }
}
