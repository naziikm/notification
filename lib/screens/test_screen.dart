import 'dart:async';

import 'package:flutter/material.dart';
import 'package:push_noti/config/frappe_config.dart';
import 'package:push_noti/config/mqtt_config.dart';
import 'package:push_noti/models/notification_payload.dart';
import 'package:push_noti/models/user_session.dart';
import 'package:push_noti/services/app_background_service.dart';
import 'package:push_noti/services/mqtt_publisher.dart';
import 'package:push_noti/services/session_storage.dart';

class TestScreen extends StatefulWidget {
  const TestScreen({super.key, required this.session});

  final UserSession session;

  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  late UserSession _session;
  String _mqttStatus = 'Unknown';
  String _subscribedTopic = '—';
  String _lastNotification = '—';
  bool _serviceRunning = false;
  bool _sending = false;

  final _targetEmployeeController = TextEditingController(
    text: EmployeeIds.areeb,
  );
  final _titleController = TextEditingController(text: 'Issue Assigned');
  final _messageController = TextEditingController(
    text: 'New issue assigned to you',
  );
  final _issueIdController = TextEditingController(text: 'ISS-0001');

  StreamSubscription<Map<String, dynamic>?>? _statusSub;
  StreamSubscription<Map<String, dynamic>?>? _topicSub;
  StreamSubscription<Map<String, dynamic>?>? _messageSub;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _subscribedTopic = MqttConfig.userTopic(_session.employeeId);
    _loadLastNotification();
    _refreshServiceState();

    _statusSub = AppBackgroundService.onMqttStatus().listen((event) {
      if (event == null || !mounted) return;
      setState(() => _mqttStatus = event['status']?.toString() ?? 'Unknown');
    });
    _topicSub = AppBackgroundService.onMqttTopic().listen((event) {
      if (event == null || !mounted) return;
      final topic = event['topic']?.toString();
      if (topic != null && topic.isNotEmpty) {
        setState(() => _subscribedTopic = topic);
      }
    });
    _messageSub = AppBackgroundService.onMqttMessage().listen((event) {
      if (event == null || !mounted) return;
      setState(() => _lastNotification = event['message']?.toString() ?? '—');
    });
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _topicSub?.cancel();
    _messageSub?.cancel();
    _targetEmployeeController.dispose();
    _titleController.dispose();
    _messageController.dispose();
    _issueIdController.dispose();
    super.dispose();
  }

  Future<void> _loadLastNotification() async {
    final stored = await SessionStorage.getLastNotification();
    if (stored != null && mounted) {
      setState(() {
        _lastNotification =
            NotificationPayload.fromJson(stored).toDisplayString();
      });
    }
  }

  Future<void> _refreshServiceState() async {
    final running = await AppBackgroundService.isRunning();
    if (mounted) setState(() => _serviceRunning = running);
  }

  Future<void> _startService() async {
    await AppBackgroundService.requestPermissions();
    await AppBackgroundService.start(employeeId: _session.employeeId);
    await _refreshServiceState();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Background service started')),
      );
    }
  }

  Future<void> _stopService() async {
    await AppBackgroundService.stop();
    await _refreshServiceState();
    if (mounted) {
      setState(() => _mqttStatus = 'Stopped');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Background service stopped')),
      );
    }
  }

  Future<void> _sendToEmployee() async {
    final targetId = _targetEmployeeController.text.trim().toUpperCase();
    if (targetId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter target Employee ID')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      await MqttPublisher.sendToEmployee(
        employeeId: targetId,
        title: _titleController.text.trim(),
        message: _messageController.text.trim(),
        issueId: _issueIdController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sent to user/$targetId')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Send failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _logout() async {
    await AppBackgroundService.stop();
    await SessionStorage.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _session.employeeName.isNotEmpty
                          ? _session.employeeName
                          : _session.username,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Employee ID', value: _session.employeeId),
                    _InfoRow(
                      label: 'Broker',
                      value:
                          '${MqttConfig.brokerHost}:${MqttConfig.brokerPort}',
                    ),
                    _InfoRow(label: 'Subscribed topic', value: _subscribedTopic),
                    _InfoRow(
                      label: 'Service',
                      value: _serviceRunning ? 'Running' : 'Stopped',
                    ),
                    _InfoRow(label: 'MQTT status', value: _mqttStatus),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _startService,
              child: const Text('Start Service'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _stopService,
              child: const Text('Stop Service'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () {
                AppBackgroundService.reconnectMqtt();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('MQTT reconnect requested')),
                );
              },
              child: const Text('Reconnect MQTT'),
            ),
            const SizedBox(height: 8),
            Text(
              'Phone must be on same Wi‑Fi as MQTT broker (${MqttConfig.brokerHost})',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            Text(
              'Last Received Notification',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(_lastNotification),
            ),
            const SizedBox(height: 24),
            Text(
              'Send Test Notification to Another User',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Publishes to user/{employee_id} on the MQTT broker. '
              'Only the target employee\'s device receives it.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetEmployeeController,
              decoration: const InputDecoration(
                labelText: 'Target Employee ID',
                hintText: EmployeeIds.areeb,
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _issueIdController,
              decoration: const InputDecoration(
                labelText: 'Issue ID',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: _sending ? null : _sendToEmployee,
              child: _sending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Send Notification'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }
}
