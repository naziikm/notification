import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Foreground service persistent notification channel.
const String foregroundChannelId = 'push_noti_foreground';

/// High-importance channel for MQTT issue alerts.
const String mqttAlertChannelId = 'push_noti_mqtt_alerts';

const int foregroundNotificationId = 888;
int _alertNotificationId = 1000;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static FlutterLocalNotificationsPlugin get plugin => _plugin;

  static Future<void> initialize() async {
    const androidSettings =
        AndroidInitializationSettings('ic_bg_service_small');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidSettings),
    );

    const foregroundChannel = AndroidNotificationChannel(
      foregroundChannelId,
      'Background Service',
      description: 'Keeps MQTT connection alive in the background',
      importance: Importance.low,
    );

    const alertChannel = AndroidNotificationChannel(
      mqttAlertChannelId,
      'Issue Alerts',
      description: 'Notifications for new issues from MQTT',
      importance: Importance.high,
    );

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(foregroundChannel);
    await android?.createNotificationChannel(alertChannel);
  }

  static Future<void> showMqttAlert({
    required String title,
    required String body,
  }) async {
    _alertNotificationId++;
    await _plugin.show(
      id: _alertNotificationId,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          mqttAlertChannelId,
          'Issue Alerts',
          channelDescription: 'Notifications for new issues from MQTT',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_bg_service_small',
        ),
      ),
    );
  }
}
