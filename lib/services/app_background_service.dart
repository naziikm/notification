import 'dart:io';

import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:push_noti/services/background_service_handler.dart';
import 'package:push_noti/services/notification_service.dart';

class AppBackgroundService {
  static final FlutterBackgroundService _service = FlutterBackgroundService();

  static Future<void> initialize() async {
    await NotificationService.initialize();

    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onBackgroundServiceStart,
        autoStart: false,
        isForegroundMode: true,
        autoStartOnBoot: false,
        notificationChannelId: foregroundChannelId,
        initialNotificationTitle: 'ERPNext Notifications',
        initialNotificationContent: 'Listening for assigned issues',
        foregroundServiceNotificationId: foregroundNotificationId,
        foregroundServiceTypes: [AndroidForegroundType.dataSync],
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: onBackgroundServiceStart,
        onBackground: _onIosBackground,
      ),
    );
  }

  @pragma('vm:entry-point')
  static Future<bool> _onIosBackground(ServiceInstance service) async {
    return true;
  }

  static Future<bool> requestPermissions() async {
    if (!Platform.isAndroid) return true;

    final notification = await Permission.notification.request();
    await Permission.ignoreBatteryOptimizations.request();

    return notification.isGranted || notification.isLimited;
  }

  /// Start foreground service and subscribe to user/{employee_id}.
  static Future<void> start({required String employeeId}) async {
    final isRunning = await _service.isRunning();
    if (!isRunning) {
      // onStart reads employee from SessionStorage — avoid double connect.
      await _service.startService();
      await Future<void>.delayed(const Duration(milliseconds: 1000));
    } else {
      _service.invoke('set_employee', {'employee_id': employeeId});
    }
  }

  static Future<void> stop() async {
    _service.invoke('stop');
  }

  static void reconnectMqtt() {
    _service.invoke('connect_mqtt');
  }

  static Future<bool> isRunning() => _service.isRunning();

  static Stream<Map<String, dynamic>?> onMqttStatus() {
    return _service.on('mqtt_status').map((event) {
      if (event == null) return null;
      return Map<String, dynamic>.from(event);
    });
  }

  static Stream<Map<String, dynamic>?> onMqttTopic() {
    return _service.on('mqtt_topic').map((event) {
      if (event == null) return null;
      return Map<String, dynamic>.from(event);
    });
  }

  static Stream<Map<String, dynamic>?> onMqttMessage() {
    return _service.on('mqtt_message').map((event) {
      if (event == null) return null;
      return Map<String, dynamic>.from(event);
    });
  }
}