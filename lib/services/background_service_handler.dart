import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:push_noti/config/mqtt_config.dart';
import 'package:push_noti/models/notification_payload.dart';
import 'package:push_noti/services/notification_service.dart';
import 'package:push_noti/services/session_storage.dart';

@pragma('vm:entry-point')
void onBackgroundServiceStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();

  await NotificationService.initialize();

  final mqtt = _MqttBackgroundClient(service);

  service.on('stop').listen((_) async {
    developer.log('Stop requested', name: 'BackgroundService');
    await mqtt.disconnect();
    service.stopSelf();
  });

  service.on('connect_mqtt').listen((_) async {
    developer.log('Connect MQTT requested', name: 'BackgroundService');
    await mqtt.connect(force: true);
  });

  service.on('set_employee').listen((event) async {
    if (event == null) return;
    final employeeId = event['employee_id']?.toString();
    if (employeeId == null || employeeId.isEmpty) return;
    developer.log('Employee set: $employeeId', name: 'BackgroundService');
    await mqtt.connect(employeeId: employeeId);
  });

  service.on('disconnect_mqtt').listen((_) async {
    await mqtt.disconnect();
  });

  // Single connect on cold start — reads employee saved before startService().
  final employeeId = await SessionStorage.getEmployeeId();
  if (employeeId != null && employeeId.isNotEmpty) {
    await mqtt.connect(employeeId: employeeId);
  } else {
    developer.log('No employee ID — waiting for login', name: 'BackgroundService');
    _broadcastTopic(service, null);
    service.invoke('mqtt_status', {'status': 'Waiting for employee login'});
  }
}

void _broadcastTopic(ServiceInstance service, String? topic) {
  service.invoke('mqtt_topic', {'topic': topic ?? ''});
}

class _MqttBackgroundClient {
  _MqttBackgroundClient(this._service);

  final ServiceInstance _service;
  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updatesSub;
  Timer? _reconnectTimer;
  bool _intentionalDisconnect = false;
  bool _connecting = false;
  String? _employeeId;
  String? _subscribedTopic;

  String? get _topic =>
      _employeeId != null ? MqttConfig.userTopic(_employeeId!) : null;

  bool get _isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  void _broadcastStatus(String status) {
    _service.invoke('mqtt_status', {'status': status});
  }

  void _broadcastMessage(NotificationPayload payload) {
    _service.invoke('mqtt_message', {
      'message': payload.toDisplayString(),
      'title': payload.title,
      'body': payload.message,
      'issue_id': payload.issueId ?? '',
      'raw': jsonEncode(payload.toJson()),
    });
  }

  Future<void> connect({String? employeeId, bool force = false}) async {
    if (employeeId != null) {
      _employeeId = employeeId;
    } else {
      _employeeId ??= await SessionStorage.getEmployeeId();
    }

    final topic = _topic;
    if (_employeeId == null || topic == null) {
      _broadcastStatus('No employee ID — login required');
      return;
    }

    _broadcastTopic(_service, topic);

    // Skip if already connected to the same topic (avoids reconnect churn).
    if (!force &&
        _isConnected &&
        _subscribedTopic == topic &&
        !_connecting) {
      developer.log('Already connected to $topic', name: 'MQTT');
      _broadcastStatus('Connected — subscribed to $topic');
      return;
    }

    if (_connecting) {
      developer.log('Connect already in progress', name: 'MQTT');
      return;
    }

    _connecting = true;
    _intentionalDisconnect = false;
    _reconnectTimer?.cancel();

    await _tearDownClient();

    final clientId =
        'push_noti_${_employeeId}_${DateTime.now().millisecondsSinceEpoch}';
    final client = MqttServerClient.withPort(
      MqttConfig.brokerHost,
      clientId,
      MqttConfig.brokerPort,
    )
      ..logging(on: false)
      ..keepAlivePeriod = 60
      ..connectTimeoutPeriod = 15000
      ..autoReconnect = false
      ..onConnected = _onConnected
      ..onDisconnected = _onDisconnected
      ..onSubscribed = _onSubscribed
      ..pongCallback = _pong;

    client.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean();

    _client = client;

    developer.log(
      'Connecting to ${MqttConfig.brokerHost}:${MqttConfig.brokerPort} topic=$topic',
      name: 'MQTT',
    );
    _broadcastStatus('Connecting to ${MqttConfig.brokerHost}...');

    try {
      await client.connect();
      // ignore: avoid_print
      print('MQTT CONNECTED');
      developer.log('MQTT CONNECTED', name: 'MQTT');
    } catch (e, st) {
      // ignore: avoid_print
      print('MQTT ERROR: $e');
      developer.log('MQTT connect failed: $e', name: 'MQTT', stackTrace: st);
      _broadcastStatus('Connection failed: $e');
      await _tearDownClient();
      _scheduleReconnect();
      _connecting = false;
      return;
    }

    if (!_isConnected) {
      final state = client.connectionStatus?.state;
      developer.log('MQTT not connected, state: $state', name: 'MQTT');
      _broadcastStatus('Connection failed: $state');
      await _tearDownClient();
      _scheduleReconnect();
      _connecting = false;
      return;
    }

    _listenForMessages();
    client.subscribe(topic, MqttQos.atLeastOnce);
    _subscribedTopic = topic;
    developer.log('Subscribed to $topic', name: 'MQTT');
    _broadcastStatus('Connected — subscribed to $topic');
    _connecting = false;
  }

  Future<void> _tearDownClient() async {
    _reconnectTimer?.cancel();
    await _updatesSub?.cancel();
    _updatesSub = null;

    final client = _client;
    _client = null;
    _subscribedTopic = null;

    if (client == null) return;

    try {
      client.autoReconnect = false;
      client.onConnected = null;
      client.onDisconnected = null;
      client.onSubscribed = null;
      client.pongCallback = null;
      client.disconnect();
    } catch (e) {
      developer.log('Client teardown error: $e', name: 'MQTT');
    }

    // Let socket fully close before opening a new connection.
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  void _listenForMessages() {
    _updatesSub?.cancel();
    final stream = _client?.updates;
    if (stream == null) return;

    _updatesSub = stream.listen((events) {
      for (final event in events) {
        final topic = event.topic;
        final message = event.payload as MqttPublishMessage;
        final payload = MqttPublishPayload.bytesToStringAsString(
          message.payload.message,
        );

        developer.log('Message on $topic: $payload', name: 'MQTT');
        _handleIncomingPayload(payload);
      }
    });
  }

  Future<void> _handleIncomingPayload(String raw) async {
    final notification = NotificationPayload.fromRawPayload(raw).copyWith(
      receivedAt: DateTime.now(),
    );

    await SessionStorage.saveLastNotification(notification.toJson());
    _broadcastMessage(notification);
    await _showNotification(notification);
  }

  Future<void> _showNotification(NotificationPayload notification) async {
    await NotificationService.showMqttAlert(
      title: notification.title,
      body: notification.message,
    );
    developer.log(
      'Local notification: ${notification.title} — ${notification.message}',
      name: 'MQTT',
    );
  }

  void _onConnected() {
    developer.log('MQTT onConnected callback', name: 'MQTT');
  }

  void _onDisconnected() {
    developer.log('MQTT disconnected', name: 'MQTT');
    if (_intentionalDisconnect) return;
    _broadcastStatus('Disconnected — reconnecting...');
    _scheduleReconnect();
  }

  void _onSubscribed(String topic) {
    developer.log('Subscribed: $topic', name: 'MQTT');
  }

  void _pong() {
    developer.log('MQTT pong', name: 'MQTT');
  }

  void _scheduleReconnect() {
    if (_intentionalDisconnect || _reconnectTimer?.isActive == true) return;
    _reconnectTimer = Timer(const Duration(seconds: 15), () async {
      if (_intentionalDisconnect) return;
      developer.log('Scheduled reconnect', name: 'MQTT');
      _broadcastStatus('Reconnecting...');
      await connect(force: true);
    });
  }

  Future<void> disconnect() async {
    _intentionalDisconnect = true;
    _reconnectTimer?.cancel();
    await _tearDownClient();
    _broadcastStatus('Disconnected (manual)');
  }
}
