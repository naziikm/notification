import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:push_noti/config/mqtt_config.dart';

/// Publishes a test notification to another employee's topic.
class MqttPublisher {
  static Future<void> sendToEmployee({
    required String employeeId,
    required String title,
    required String message,
    String? issueId,
  }) async {
    final topic = MqttConfig.userTopic(employeeId);
    final clientId = 'push_noti_pub_${DateTime.now().millisecondsSinceEpoch}';
    final client = MqttServerClient.withPort(
      MqttConfig.brokerHost,
      clientId,
      MqttConfig.brokerPort,
    )
      ..logging(on: false)
      ..keepAlivePeriod = 20;

    client.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean();

    try {
      await client.connect();
      if (client.connectionStatus?.state != MqttConnectionState.connected) {
        throw Exception('Could not connect to MQTT broker');
      }

      final payload = jsonEncode({
        'title': title,
        'message': message,
        if (issueId case final id?) 'issue_id': id,
      });

      final builder = MqttClientPayloadBuilder()..addString(payload);
      client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } finally {
      client.disconnect();
    }
  }
}
